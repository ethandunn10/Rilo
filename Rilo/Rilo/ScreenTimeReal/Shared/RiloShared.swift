import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// What the app, the Screen Time extensions and the widget share through the
/// App Group. Foundation only, so the widget can use it too.
///
/// Writers:
///   app        rules, session, widget snapshot (FamilyControlsScreenTimeService)
///   ShieldAction       a shieldTapped event
///   DeviceActivityMonitor  sessionEnded events, clears the session, writes usage
/// Readers:
///   ShieldConfiguration    rules (what the shield says)
///   DeviceActivityMonitor  rules + session (what to shield again)
///   widget                 the widget snapshot
///   app                    events (FamilyControlsScreenTimeService.takeEvents)

/// One app's rule (ScreenTimeRules.App, without AppMode so the extensions
/// don't need the app's models).
nonisolated struct SharedApp: Codable, Equatable, Sendable {
    /// 'always' | 'blocked' | 'limited' | 'free'
    var mode: String
    var shielded: Bool
    var opensLeft: Double
    var minutesPerOpen: Int
    /// 'blocked' | 'noopens' | 'halfstranded' | 'bedtime' | 'school' | 'focus' | nil
    var lockKind: String?
    /// true → the user's Shortcuts automation does this app's check-in, so
    /// the shield only goes up when it's locked or its time just ran out
    /// (optional so rules saved before it existed still decode)
    var automated: Bool? = nil
    /// the day's opens, so the monitor can hand them back at midnight
    /// without the app (optional for the same reason)
    var opensPerDay: Double? = nil
    /// the lock under a bedtime / school / focus window (comes back when it
    /// ends). Optional so older rules still decode.
    var underKind: String? = nil
}

nonisolated struct SharedRules: Codable, Equatable, Sendable {
    var dateKey: String
    /// keyed by appKey (RiloTokens)
    var apps: [String: SharedApp]
    var strict: Bool
    var scheduleKind: String?
    var scheduleUntil: String?
    /// the plan's rule: 'opens' | 'daily' | 'blocktime' (nil = opens, from
    /// rules saved before it existed)
    var planRule: String? = nil
    /// open limit: today's unused habit bonus opens, ONE pool every app can
    /// spend (each app's opensLeft excludes it). nil = none / old rules.
    var bonusOpensLeft: Double? = nil

    /// an app's opens left counting the shared pool
    func opensLeftWithPool(_ key: String) -> Double {
        (apps[key]?.opensLeft ?? 0) + (bonusOpensLeft ?? 0)
    }

    static let empty = SharedRules(dateKey: "", apps: [:], strict: false, scheduleKind: nil, scheduleUntil: nil)
}

/// The one session running right now (its app is unshielded until it ends).
nonisolated struct SharedSession: Codable, Equatable, Sendable {
    var app: String
    /// 'open' | 'pass' | 'free' | 'always'
    var kind: String
    var minutes: Double
    /// ms since 1970
    var startedAt: Double
    /// set by the monitor when half the session's minutes have been used
    var halfReached: Bool = false
    /// true when the shield itself unlocked it (ShieldActionExtension), so
    /// Rilo opens on the relock screen next time it comes up
    var fromShield: Bool? = nil

    var endsAt: Date { Date(timeIntervalSince1970: (startedAt + minutes * 60_000) / 1000) }
}

/// Habits first, for the monitor: which habits there are today, which are
/// counted in an app (iOS finishes those, even with Rilo closed), and
/// which are done. The app keeps it in step (AppState.syncHabitWatch).
nonisolated struct HabitWatch: Codable, Equatable, Sendable {
    var date = ""
    var on = false
    var ids: [String] = []
    var appIds: [String] = []
    var done: [String] = []
}

/// one app-time habit for iOS to count: its id and the minutes to reach
nonisolated struct HabitAppWatch: Codable, Equatable, Sendable {
    var id: String
    var mins: Int
}

nonisolated struct SharedEvent: Codable, Equatable, Sendable {
    /// 'shieldTapped' | 'sessionEnded'
    var kind: String
    var app: String
    var minutes: Double = 0
    /// ms since 1970
    var at: Double
}

/// What the home-screen widget shows.
nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    var dateKey: String
    /// proud | curious | letdown | angry | sleepy | coach (Addons.moodForUsage)
    var mood: String
    /// Addons.moodNote, e.g. "under your goal. keep it there."
    var note: String
    /// chosenRilo, for the image name rilo-<skin>-<mood>
    var skin: String
    /// opens left today across the Limited apps
    var opensLeft: Double
    var limitedApps: Int
    var updatedAt: Double
    /// the small widget's word under Rilo, by the plan ("no opens left",
    /// "bedtime lock"); nil: the old mood mapping (the daily limit)
    var word: String? = nil

    /// the widget gallery's preview only (iOS shows it while choosing a widget)
    static let placeholder = WidgetSnapshot(dateKey: "", mood: "proud", note: "under your goal. keep it there.",
                                            skin: "original", opensLeft: 0, limitedApps: 0, updatedAt: 0)

    /// on the home screen before Rilo has written anything real
    static let notSetUp = WidgetSnapshot(dateKey: "", mood: "coach", note: "open rilo to set up.",
                                         skin: "original", opensLeft: 0, limitedApps: 0, updatedAt: 0)
}

/// Switches the shield extensions need too (FeatureFlags is app-only).
nonisolated enum RiloFlags {
    /// The shield's "open rilo" opens Rilo itself on that app's "unlock it?"
    /// (ShieldActionResponse.openParentalControlsApp, public since iOS
    /// 26.5). A "👆 tap here to unlock …" notification is queued a moment
    /// later as the backup; Rilo cancels it when it does open. false =
    /// notification only, right away.
    static let OPEN_RILO_DIRECT = true
}

nonisolated enum RiloShared {
    private static let RULES = "rilo.rules"
    private static let SESSION = "rilo.session"
    private static let EVENTS = "rilo.events"
    private static let WIDGET = "rilo.widget"
    private static let USAGE = "rilo.usage"

    /// a shield tap older than this is stale (they never tapped the notification)
    static let SHIELD_TAP_FRESH_MS: Double = 10 * 60 * 1000

    static var nowMs: Double { Date().timeIntervalSince1970 * 1000 }

    /// DeviceActivity windows must be at least 15 minutes long, so a
    /// session's window is the open's length + the 2-minute carry-on
    /// (Limits.CONTINUE_MS), never under 15.
    static func windowMinutes(for minutes: Double) -> Double { max(15, minutes + 2) }

    /// the same YYYY-MM-DD key the app uses (JS.isoDay: the phone's local day)
    static func todayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current   // the phone's day, same as JS.isoDay
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    // MARK: plumbing

    private static func read<T: Decodable>(_ key: String, as: T.Type) -> T? {
        guard let data = AppGroup.defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func write<T: Encodable>(_ key: String, _ value: T?) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            AppGroup.defaults.removeObject(forKey: key)
            return
        }
        AppGroup.defaults.set(data, forKey: key)
    }

    // MARK: rules + session

    static var rules: SharedRules {
        get { read(RULES, as: SharedRules.self) ?? .empty }
        set { write(RULES, newValue) }
    }

    static var session: SharedSession? {
        get { read(SESSION, as: SharedSession.self) }
        set { write(SESSION, newValue) }
    }

    // MARK: events (extension → app), each handed out once

    static func post(_ event: SharedEvent) {
        var list = read(EVENTS, as: [SharedEvent].self) ?? []
        list.append(event)
        write(EVENTS, Array(list.suffix(50)))
    }

    static func takeEvents() -> [SharedEvent] {
        let list = read(EVENTS, as: [SharedEvent].self) ?? []
        write(EVENTS, [SharedEvent]?.none)
        let now = nowMs
        return list.filter { $0.kind != "shieldTapped" || now - $0.at <= SHIELD_TAP_FRESH_MS }
    }

    // MARK: habits first (the app writes, the monitor finishes app-time habits)

    private static let HABIT_WATCH = "rilo.habitWatch"

    /// today's habits as the monitor sees them
    static var habitWatch: HabitWatch {
        get { read(HABIT_WATCH, as: HabitWatch.self) ?? HabitWatch() }
        set { write(HABIT_WATCH, newValue) }
    }

    /// iOS counted an app-time habit's minutes: it's done today. Returns
    /// true when that was the last one (the apps can unlock).
    static func noteHabitDoneByApp(_ id: String) -> Bool {
        var w = habitWatch
        let today = todayKey()
        if w.date != today { w.date = today; w.done = [] }
        guard w.ids.contains(id) else { return false }
        if !w.done.contains(id) { w.done.append(id) }
        habitWatch = w
        return w.on && Set(w.ids).isSubset(of: Set(w.done))
    }

    // MARK: kicked out (a session's time ran out)

    private static let KICKED = "rilo.kicked"

    /// Apps whose session time just ran out. Their shield goes up even if
    /// the automation normally does their check-in, because a shield is the
    /// only way iOS lets Rilo get someone out of an app. Cleared when they
    /// check in again (the app) and at midnight (the monitor).
    static var kicked: Set<String> {
        get { Set(read(KICKED, as: [String].self) ?? []) }
        set { write(KICKED, newValue.isEmpty ? nil : Array(newValue).sorted()) }
    }

    // MARK: usage the monitor saw (minutes per appKey, today)

    static func addUsage(app: String, minutes: Double) {
        let today = todayKey()
        var usage = read(USAGE, as: [String: [String: Double]].self) ?? [:]
        usage = usage.filter { $0.key == today }
        usage[today, default: [:]][app, default: 0] += minutes
        write(USAGE, usage)
        noteTotalSession(minutes)
    }

    static func usageToday() -> [String: Double] {
        (read(USAGE, as: [String: [String: Double]].self) ?? [:])[todayKey()] ?? [:]
    }

    // MARK: the daily-limit rule (the monitor writes, the app reads)

    /// What iOS has told the monitor about today's total on the picked
    /// apps: progress every 15 minutes, and the limit itself. `hitLimit` is
    /// the limit (in minutes) that was reached, so a hit at an old, lower
    /// limit never locks against a new one.
    nonisolated struct DailyUse: Codable, Equatable, Sendable {
        var date: String = ""
        var usedMins: Int = 0
        var hitLimit: Int? = nil
    }

    static var dailyUse: DailyUse {
        get {
            let u = read("rilo.dailyUse", as: DailyUse.self) ?? DailyUse()
            return u.date == todayKey() ? u : DailyUse(date: todayKey())
        }
        set {
            /* a new day's first write: keep the finished day, so Rilo can
               still score it with what iOS measured (endDay) */
            if let old = read("rilo.dailyUse", as: DailyUse.self), !old.date.isEmpty, old.date != newValue.date {
                write("rilo.dailyUse.prev", old)
            }
            write("rilo.dailyUse", newValue)
        }
    }

    /// what iOS measured on the picked apps on `date` (today or the day
    /// before it), 0 if nothing was saved for it
    static func usedMins(on date: String) -> Int {
        for key in ["rilo.dailyUse", "rilo.dailyUse.prev"] {
            if let u = read(key, as: DailyUse.self), u.date == date { return u.usedMins }
        }
        return 0
    }

    // MARK: the daily limit (the plan's BLOCKED apps together, the monitor writes)

    /// What iOS has told the monitor about today's time on the plan's
    /// BLOCKED apps together (never the whole phone: always-allowed apps
    /// don't count): a mark every 5 minutes, and the daily limit itself
    /// (`hitLimit`). `extraMins` is
    /// the Rilo sessions that ended since the last mark (the next mark
    /// already counts them, so it starts over at 0).
    nonisolated struct TotalUse: Codable, Equatable, Sendable {
        var date: String = ""
        var usedMins: Int = 0
        var extraMins: Double = 0
        var hitLimit: Int? = nil
    }

    static var totalUse: TotalUse {
        get {
            let u = read("rilo.totalUse", as: TotalUse.self) ?? TotalUse()
            return u.date == todayKey() ? u : TotalUse(date: todayKey())
        }
        set {
            /* a new day: keep yesterday's, so the day it closes is scored on
               the blocked apps' real minutes (AppState.dayScore) */
            if let old = read("rilo.totalUse", as: TotalUse.self), old.date != newValue.date, !old.date.isEmpty {
                write("rilo.totalUse.prev", old)
            }
            write("rilo.totalUse", newValue)
        }
    }

    /// the blocked apps' minutes together on `date` (today or yesterday), as
    /// iOS counted them; nil = not known
    static func blockedMins(on date: String) -> Double? {
        for key in ["rilo.totalUse", "rilo.totalUse.prev"] {
            if let u = read(key, as: TotalUse.self), u.date == date { return Double(u.usedMins) + u.extraMins }
        }
        return nil
    }

    /// the monitor heard "the blocked apps together: at least `mins` today"
    static func noteTotalUsed(_ mins: Int) {
        var u = totalUse
        if mins > u.usedMins {
            u.usedMins = mins
            u.extraMins = 0
        }
        totalUse = u
    }

    /// the monitor heard "the blocked apps together reached the daily limit"
    /// the daily limit's lock point right now, in minutes (0 = none). The
    /// app writes today's (habit bonus included); at midnight the monitor
    /// puts back the plan's base number, so yesterday's bonus never carries
    /// over on a day Rilo isn't opened (RILO_RULES §9).
    static var dailyLockAt: Int {
        get { AppGroup.defaults.integer(forKey: "rilo.dailyLockAt") }
        set { AppGroup.defaults.set(newValue, forKey: "rilo.dailyLockAt") }
    }
    /// the plan's daily limit with no bonus (what midnight resets to)
    static var dailyBaseLimit: Int {
        get { AppGroup.defaults.integer(forKey: "rilo.dailyBaseLimit") }
        set { AppGroup.defaults.set(newValue, forKey: "rilo.dailyBaseLimit") }
    }

    static func noteTotalLimitHit(_ limit: Int) {
        var u = totalUse
        u.usedMins = max(u.usedMins, limit)
        u.hitLimit = limit
        totalUse = u
    }

    /// a Rilo session just ended: its minutes count now, not at iOS's next mark
    static func noteTotalSession(_ minutes: Double) {
        guard minutes > 0 else { return }
        var u = totalUse
        u.extraMins = min(u.extraMins + minutes, 5)
        totalUse = u
    }

    /// the monitor heard "at least `mins` today"
    static func noteDailyUsed(_ mins: Int) {
        var u = dailyUse
        u.usedMins = max(u.usedMins, mins)
        dailyUse = u
    }

    /// the monitor heard "the limit (`limit` minutes) is reached"
    static func noteDailyLimitHit(_ limit: Int) {
        var u = dailyUse
        u.usedMins = max(u.usedMins, limit)
        u.hitLimit = limit
        dailyUse = u
    }

    /// The limit the daily events are registered for (0 = none). Saved, so
    /// Rilo opening again doesn't register them again: every new
    /// registration mid-day makes iOS count the day over from midnight,
    /// and that is when a stale "reached" could fire.
    /// which set of daily events is registered (RiloTokens.DAILY_EVENTS_VERSION)
    static var dailyArmedVersion: Int {
        get { AppGroup.defaults.integer(forKey: "rilo.dailyArmedVersion") }
        set { AppGroup.defaults.set(newValue, forKey: "rilo.dailyArmedVersion") }
    }

    static var dailyArmedLimit: Int {
        get { AppGroup.defaults.integer(forKey: "rilo.dailyArmedLimit") }
        set { AppGroup.defaults.set(newValue, forKey: "rilo.dailyArmedLimit") }
    }

    /// Whether an app's shield is up when nothing's locking it: on EVERY
    /// plan (open limit, daily limit, block time) every picked app is
    /// shielded and every open goes through Rilo; only always-allowed apps
    /// never are. (Same rule as ScreenTimeRules.shields in the app: it used
    /// to drop the shield at midnight / after school on daily + block time.)
    static func baseShielded(_ a: SharedApp, _ rules: SharedRules) -> Bool {
        a.mode != "always"
    }

    // MARK: the daily goal (the app writes, the RiloReport extension reads)

    static var goalMins: Double {
        get { AppGroup.defaults.double(forKey: "rilo.goalMins") }
        set { AppGroup.defaults.set(newValue, forKey: "rilo.goalMins") }
    }

    // MARK: the backup relock (the app writes, the monitor reads)

    private static let RELOCK = "rilo.pendingRelock"

    /// the app whose open the clock-based backup relock is waiting on
    static var pendingRelock: String? {
        get { AppGroup.defaults.string(forKey: RELOCK) }
        set { AppGroup.defaults.set(newValue, forKey: RELOCK) }
    }

    // MARK: notifications (the app writes, the shield reads)

    /// the shield's "👆 tap here to unlock …" notification (one at a time)
    static let UNLOCK_NOTE_ID = "rilo-unlock"

    private static let NOTIFY = "rilo.notificationsOn"

    /// whether Rilo may send notifications, so the shield can say "tap open
    /// rilo" (a notification follows) or "open rilo to unlock" (it won't)
    static var notificationsOn: Bool {
        get { AppGroup.defaults.bool(forKey: NOTIFY) }
        set { AppGroup.defaults.set(newValue, forKey: NOTIFY) }
    }

    // MARK: the shield opening Rilo (ShieldAction writes, the app reads)

    /// when the shield's "open rilo" last opened Rilo itself (ms since
    /// 1970). Rilo arriving within a few seconds of it came from the app,
    /// so iOS shows "◀ Instagram" in the corner.
    static var directOpenAt: Double {
        get { AppGroup.defaults.double(forKey: "rilo.directOpenAt") }
        set { AppGroup.defaults.set(newValue, forKey: "rilo.directOpenAt") }
    }

    // MARK: shield hits (both shield extensions write, the app reads)

    private static let HITS = "rilo.shieldHits"

    /// how many times each app's shield showed today, and the last one
    nonisolated struct ShieldHits: Codable, Equatable, Sendable {
        var dateKey: String = ""
        var counts: [String: Int] = [:]
        /// the last app whose shield showed, until Rilo opens on it
        var lastApp: String? = nil
        /// ms since 1970, the last time any shield counted
        var lastAt: Double = 0
        var lastAtByApp: [String: Double] = [:]
    }

    /// one look at the shield isn't counted twice: iOS can ask for the
    /// same shield more than once, and "ok" also records it
    static let SHIELD_HIT_SAME_MS: Double = 30 * 1000
    /// opening Rilo this soon after a shield goes straight to "unlock <app>?"
    static let SHIELD_HIT_FRESH_MS: Double = 10 * 60 * 1000

    static var shieldHits: ShieldHits {
        get {
            let h = read(HITS, as: ShieldHits.self) ?? ShieldHits()
            if h.dateKey == todayKey() { return h }
            /* a new day: counts start again (a hit just before midnight
               still opens the unlock screen) */
            return ShieldHits(dateKey: todayKey(), counts: [:], lastApp: h.lastApp, lastAt: h.lastAt)
        }
        set { write(HITS, newValue) }
    }

    /// The shield knows the app's real name (Apple shows it there, and only
    /// there). Save it as what that token is, the same "rilo.appMatches" list
    /// AppMatch reads, so after the breathing Rilo can open the app directly
    /// (instagram://) without the user naming it in You first. Never
    /// overwrites a name the user picked. Stays on the phone (App Group).
    static func learnAppName(_ name: String?, key: String?) {
        guard let key, let raw = name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !raw.isEmpty, raw != "this app" else { return }
        var m = (AppGroup.defaults.dictionary(forKey: "rilo.appMatches") as? [String: String]) ?? [:]
        guard m[key] == nil else { return }
        m[key] = raw
        AppGroup.defaults.set(m, forKey: "rilo.appMatches")
    }

    /// The shield for `key` is up: count it (once per look) and remember it
    /// so Rilo opens on it. Returns today's count for that app.
    @discardableResult
    static func recordShieldHit(_ key: String, now: Double = nowMs) -> Int {
        var h = shieldHits
        if now - (h.lastAtByApp[key] ?? 0) >= SHIELD_HIT_SAME_MS {
            h.counts[key, default: 0] += 1
        }
        h.counts[key] = max(1, h.counts[key] ?? 0)
        h.lastAtByApp[key] = now
        h.lastApp = key
        h.lastAt = now
        shieldHits = h
        return h.counts[key] ?? 1
    }

    /// The app whose shield showed in the last 10 minutes, handed out once
    /// (Rilo opening on it uses it up).
    static func takeRecentShieldHit(now: Double = nowMs) -> String? {
        var h = shieldHits
        guard let app = h.lastApp else { return nil }
        h.lastApp = nil
        shieldHits = h
        return now - h.lastAt <= SHIELD_HIT_FRESH_MS ? app : nil
    }

    // MARK: the shield's countdown (no longer used by the shield; kept so old saves decode)

    private static let WAITS = "rilo.shieldWaits"

    /// when "open <app> (5s)" was first tapped, per app key (ms since 1970).
    /// The shield can't tick by itself, so the countdown is: first tap starts
    /// it, the shield is redrawn with the seconds left, and a tap after the
    /// wait unlocks the app.
    static var shieldWaits: [String: Double] {
        get { read(WAITS, as: [String: Double].self) ?? [:] }
        set { write(WAITS, newValue.isEmpty ? nil : newValue) }
    }

    /// a started wait older than this is forgotten (they walked away)
    static let WAIT_FORGET_MS: Double = 2 * 60 * 1000

    /// The wait before an open, the same steps as the app's check-in
    /// (AppState.checkInWait): 5s, then 10, 15, 20 as today's opens of that
    /// app add up; strict mode adds 10.
    static func waitSeconds(_ rule: SharedApp?, strict: Bool) -> Int {
        let perDay = rule?.opensPerDay ?? 0
        let used = max(0, perDay - (rule?.opensLeft ?? perDay))
        let steps = [5, 10, 15, 20]
        return steps[min(steps.count - 1, Int(used.rounded(.down)))] + (strict ? 10 : 0)
    }

    /// seconds still to wait for this app, or nil if no wait is running
    static func waitLeft(_ key: String, _ rule: SharedApp?, strict: Bool, now: Double = nowMs) -> Int? {
        guard let started = shieldWaits[key], now - started < WAIT_FORGET_MS else { return nil }
        let left = Double(waitSeconds(rule, strict: strict)) - (now - started) / 1000
        return max(0, Int(left.rounded(.up)))
    }

    /// the name the user gave this app in Rilo (optional, You ▸ advanced).
    /// Apple never tells Rilo an app's name, so without one it's nil.
    static func userName(_ key: String) -> String? {
        /* a demo app's key IS its name ("youtube"); a real pick's is a code */
        let code = key.count == 12 && (key.hasPrefix("app-") || key.hasPrefix("cat-"))
        if !code { return key }
        return (AppGroup.defaults.dictionary(forKey: "rilo.appMatches") as? [String: String])?[key]
    }

    // MARK: Live Activity diagnostics

    private static let LA_LOG = "rilo.liveActivityLog"

    /// what happened the last time something tried to start the Live
    /// Activity ("shield: started" / "shield: <error>" / "app: started"),
    /// shown in You ▸ advanced so a phone test can tell which path works
    static var liveActivityLog: String? {
        get { AppGroup.defaults.string(forKey: LA_LOG) }
        set { AppGroup.defaults.set(newValue, forKey: LA_LOG) }
    }

    // MARK: the widget

    static var widget: WidgetSnapshot? {
        get { read(WIDGET, as: WidgetSnapshot.self) }
        set { write(WIDGET, newValue) }
    }
}

// MARK: - the Live Activity ("instagram · 9:42 left")

#if canImport(ActivityKit) && os(iOS)
/// One open's timer on the Lock Screen and in the Dynamic Island. Started by
/// Rilo while it's on screen (iOS won't let the shield start one), drawn by
/// the widget extension (RiloLiveActivity). Tapping it opens Rilo on the
/// relock screen.
nonisolated struct RiloSessionAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable, Sendable {
        var endsAt: Date
    }
    /// app key (RiloTokens)
    var app: String
    /// the name the user gave it in Rilo, if any (Apple never gives one)
    var name: String?
    /// chosenRilo, for rilo-<skin>-coach
    var skin: String
    /// opens left today (before this one is charged) and the day's total,
    /// for the circles (optional: activities started by older builds)
    var opensLeft: Double? = nil
    var opensPerDay: Double? = nil
    /// true: the daily limit's shared pool, so the countdown is what's
    /// left of TODAY ("1:32:00 left today"), not one open
    var dailyPool: Bool? = nil
    /// the session's kind ('open' | 'pass' | 'free' | 'daily'), so a pass
    /// and block time say what they are (optional: older builds' activities)
    var kind: String? = nil
    /// the session's length in minutes ("15 min, then it locks")
    var minutes: Double? = nil
    /// true: `opensLeft` still counts this open (it's charged when it
    /// ends), so it reads "1 open left, incl. this one" (optional: older builds)
    var inclThis: Bool? = nil

    /// single-app sessions are "this app"; only the daily pool is all of them
    var label: String { name ?? (dailyPool == true ? "your blocked apps" : "this app") }
}

nonisolated enum RiloLiveActivity {
    /// Start the timer for `session`. Returns nil on success, or why not.
    /// `opensLeft`: the app's opens left from before this open (the shield
    /// path has already taken this open off the shared rules, so the caller
    /// passes Rilo's own count); nil reads the shared rules (with the
    /// shared habit bonus pool). `opensTotal`: the day's real total (bonus
    /// and borrowed opens included); nil uses the plain setting. The circles
    /// are never fewer than the opens left.
    @discardableResult
    static func start(_ session: SharedSession, from who: String, opensLeft: Double? = nil,
                      opensTotal: Double? = nil) -> String? {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            RiloShared.liveActivityLog = "\(who): live activities are off for rilo"
            return "off"
        }
        /* one at a time: every other timer goes (any app, or this app's
           old one with a different end) */
        for a in Activity<RiloSessionAttributes>.activities
        where a.attributes.app != session.app || a.content.state.endsAt != session.endsAt {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
        if Activity<RiloSessionAttributes>.activities.contains(where: {
            $0.attributes.app == session.app && $0.content.state.endsAt == session.endsAt
        }) { return nil }
        let rules = RiloShared.rules
        let rule = rules.apps[session.app]
        /* circles only on an open (never the daily pool or a pass) */
        let circles = rule?.mode == "limited" && session.kind == "open"
        let left = opensLeft ?? rules.opensLeftWithPool(session.app)
        let total = max(opensTotal ?? rule?.opensPerDay ?? 0, left)
        let attrs = RiloSessionAttributes(app: session.app, name: RiloShared.userName(session.app),
                                          skin: RiloShared.widget?.skin ?? "original",
                                          opensLeft: circles ? left : nil,
                                          opensPerDay: circles ? total : nil,
                                          dailyPool: session.kind == "daily" ? true : nil,
                                          kind: session.kind,
                                          minutes: session.minutes,
                                          /* an open is charged when it ends */
                                          inclThis: circles ? true : nil)
        let state = RiloSessionAttributes.ContentState(endsAt: session.endsAt)
        do {
            _ = try Activity.request(attributes: attrs,
                                     content: ActivityContent(state: state, staleDate: session.endsAt),
                                     pushType: nil)
            RiloShared.liveActivityLog = "\(who): started"
            return nil
        } catch {
            RiloShared.liveActivityLog = "\(who): \(error)"
            return "\(error)"
        }
    }

    static var running: Bool { !Activity<RiloSessionAttributes>.activities.isEmpty }

    static func endAll() {
        for a in Activity<RiloSessionAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }

    /// For the extensions, which iOS can stop as soon as their callback
    /// returns: end the timers and wait (briefly) until they're gone.
    static func endAllAndWait(timeout: TimeInterval = 1.5) {
        let list = Activity<RiloSessionAttributes>.activities
        guard !list.isEmpty else { return }
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            for a in list { await a.end(nil, dismissalPolicy: .immediate) }
            done.signal()
        }
        _ = done.wait(timeout: .now() + timeout)
    }
}
#endif

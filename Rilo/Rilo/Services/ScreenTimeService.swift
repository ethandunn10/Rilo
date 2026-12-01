import Foundation

/// The ONE seam for everything blocking-related (Phase 8).
///
/// AppState owns the rules (Models/Limits*, AppState+Limits/+Sessions) and
/// tells this service what they mean right now. The service is the only
/// thing that touches the phone's real Screen Time:
///
/// - `DemoScreenTimeService` (below, DEBUG builds only): blocks nothing. Apps are
///   the names the models use, and Rilo draws his own fake shield screen.
///   The app behaves exactly like the web demo.
/// - `FamilyControlsScreenTimeService` (Rilo/ScreenTimeReal/, kept out of
///   the build until the paid Apple account + Family Controls entitlement):
///   real shields (ManagedSettings), Apple's app picker (FamilyActivityPicker,
///   opaque tokens), DeviceActivity schedules + per-open time limits.
///
/// Apps are always identified by an `appKey` String. In the demo it's the
/// app's label ("tiktok"). In the real app it's a stable key Rilo gives each
/// picked token (the token itself can't be read or named by the app).
///
/// Swap the two in `ScreenTime.make()` at the bottom of this file.
@MainActor
protocol ScreenTimeService: AnyObject {
    // MARK: permission

    /// Screen Time permission as iOS sees it
    var authorization: ScreenTimeAuth { get }
    /// the real system prompt (PermissionView's "allow"). Demo: always yes.
    func requestAuthorization() async -> ScreenTimeAuth

    // MARK: picking apps

    /// true → apps come from Apple's FamilyActivityPicker (AppPickerView
    /// replaces AppPicker/AppSheet). false → Rilo's own app list (demo).
    var usesSystemPicker: Bool { get }
    /// the picked apps' keys, when the service owns the selection (real).
    /// nil → the models' own `apps` (PickedApps) are the selection (demo).
    var pickedAppKeys: [String]? { get }

    // MARK: rules

    /// true → Rilo draws the shield himself (ShieldView + the fake banner).
    /// false → iOS shows the real shield; tapping its button posts Rilo's
    /// notification, and the app arrives on Intercept (`.shieldTapped`).
    var drawsShieldInApp: Bool { get }
    /// Put up / take down shields to match the current rules. Called after
    /// every save when the rules changed, on app launch/foreground, and on
    /// day roll-over. Strict mode rides along in `rules.strict`.
    func apply(_ rules: ScreenTimeRules)
    /// habits first: the app-time habits iOS should count (real only)
    func watchHabits(_ watch: [HabitAppWatch])

    // MARK: sessions

    /// They picked Quick ½ / Full 1 (or the pass, a free app, an
    /// always-allowed app): lift the shield on that app for `minutes`.
    func startSession(_ session: ScreenTimeSession)
    /// the session is over (closed early, or the time ran out): shield again
    func endSession(app: String, minutesUsed: Double)

    // MARK: the day

    /// midnight (or the app opening on a new day): fresh opens, the pass is
    /// back, every limited app shielded again
    func dayRolledOver(to dateKey: String)

    /// What happened while Rilo wasn't on screen (shield button tapped, a
    /// session's minutes ran out, usage seen). Each event is handed out once.
    /// Demo: always empty.
    func takeEvents() -> [ScreenTimeEvent]
}

// MARK: - the data that crosses the seam

nonisolated enum ScreenTimeAuth: String, Codable, Sendable {
    case notDetermined, approved, denied
}

/// Everything the service needs to know to shield the right apps, built by
/// AppState from lockOf / availOf / settingOf (AppState+ScreenTime).
nonisolated struct ScreenTimeRules: Equatable, Sendable {
    struct App: Equatable, Sendable {
        /// always / blocked / limited / free
        var mode: AppMode
        /// should the shield be up whenever no session is running?
        var shielded: Bool
        /// opens left today (limited apps), for the shield's text + widget
        var opensLeft: Double
        /// "Y minutes per open"
        var minutesPerOpen: Int
        /// why it's locked outright: 'blocked' | 'noopens' | 'halfstranded' |
        /// 'bedtime' | 'school' | 'focus' | nil (just asks "what for?")
        var lockKind: String?
        /// the user's Shortcuts automation does this app's check-in
        var automated: Bool = false
        /// a fresh day's opens (the monitor's midnight reset)
        var opensPerDay: Double = 0
        /// under a bedtime / school / focus lock: the lock that's still
        /// there when the window ends (habits, daily limit, no opens…), so
        /// the monitor can put it back with Rilo closed
        var underKind: String? = nil
    }

    var dateKey: String
    /// keyed by appKey
    var apps: [String: App]
    /// strict mode: no halves, nothing that loosens shields early
    var strict: Bool
    /// bedtime / school / focus right now ('bedtime' | 'school' | 'focus' | nil)
    var scheduleKind: String?
    /// "HH:MM" the schedule lock lifts
    var scheduleUntil: String?
    /// for the home-screen widget: Rilo's mood + line right now, and his skin
    var mood: String
    var note: String
    var skin: String
    /// the plan's rule: 'opens' | 'daily' | 'blocktime'
    var planRule: String = "opens"
    /// daily: the picked apps' total a day, in minutes
    var dailyMins: Int = 0
    /// blocktime: the windows iOS runs as schedules (shields up inside)
    var blocks: [BlockWindow] = []
    /// open limit: today's unused habit bonus opens, ONE pool for every app
    /// (each app's `opensLeft` doesn't include it)
    var bonusOpensLeft: Double = 0
    /// daily: the limit with no habit bonus (midnight resets to this)
    var dailyBaseMins: Int = 0

    /// One repeating lock window. `weekday` 1 = sunday … 7 = saturday, nil
    /// = every day. Never crosses midnight (bedtime is split in two).
    struct BlockWindow: Equatable, Sendable {
        var id: String
        /// 'bedtime' | 'school' | 'focus' (the lock's kind on the shield)
        var kind: String
        var from: Int
        var to: Int
        var weekday: Int? = nil
    }

    /// School + Bedtime (+ a running focus block) as windows (minutes since
    /// midnight). Each id ends in the lock's end time ("school.mon.1500") so the
    /// monitor can put "locked till 7:00am" on the shield with Rilo closed.
    /// A bedtime that crosses midnight is two windows: "bedtime.pm.<end>"
    /// (its end doesn't unlock: the morning part follows at 12:00am) and
    /// "bedtime.am.<end>". iOS won't run a window under 15 min, so a part
    /// that short is dropped (the app still locks it while it's open).
    static func blockWindows(bedtime: Bedtime, school: School, focus: FocusBlock? = nil,
                             now: Date = Date()) -> [BlockWindow] {
        let minLen = Addons.MIN_WINDOW_MINS
        func hhmm(_ mins: Int) -> String { String(format: "%02d%02d", (mins / 60) % 24, mins % 60) }
        var out: [BlockWindow] = []
        if bedtime.on {
            let from = Addons.toMins(bedtime.from), to = Addons.toMins(bedtime.to)
            let until = hhmm(to)
            if from < to {
                if to - from >= minLen {
                    out.append(BlockWindow(id: "bedtime.\(until)", kind: "bedtime", from: from, to: to))
                }
            } else if from > to {
                let pmLong = 24 * 60 - from >= minLen, amLong = to >= minLen
                if pmLong {
                    /* ".pm" only when a morning part follows it */
                    out.append(BlockWindow(id: amLong ? "bedtime.pm.\(until)" : "bedtime.\(until)", kind: "bedtime",
                                           from: from, to: 24 * 60 - 1))
                }
                if amLong { out.append(BlockWindow(id: "bedtime.am.\(until)", kind: "bedtime", from: 0, to: to)) }
            }
        }
        if school.on {
            let from = Addons.toMins(school.from), to = Addons.toMins(school.to)
            /* SCHOOL_DAYS are monday-first; Calendar weekdays are sunday = 1 */
            for (i, d) in Addons.SCHOOL_DAYS.enumerated() where school.days.contains(d) && to - from >= minLen {
                out.append(BlockWindow(id: "school.\(d).\(hhmm(to))", kind: "school", from: from, to: to,
                                       weekday: (i + 1) % 7 + 1))
            }
        }
        /* a focus block happens once: only its END matters to iOS (the app
           already locked it when it started), so a 15 min window that ends
           when it does, on that day only ("focus.<yyyyMMdd>.<end>"; the
           monitor ignores it on any other day) */
        if let focus, let endsAt = focus.endsAt, focus.active(nowMs: now.timeIntervalSince1970 * 1000) {
            let end = Date(timeIntervalSince1970: endsAt / 1000)
            let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: end)
            let endMins = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let from = max(0, endMins - minLen), to = max(from + minLen, endMins)
            let day = String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            out.append(BlockWindow(id: "focus.\(day).\(hhmm(to))", kind: "focus", from: from, to: to, weekday: c.weekday))
        }
        return out
    }

    static let empty = ScreenTimeRules(dateKey: "", apps: [:], strict: false, scheduleKind: nil, scheduleUntil: nil,
                                       mood: "proud", note: "", skin: "original")

    /// Which apps get a shield. Every app except an always-allowed one goes
    /// through Rilo's "what are you opening this for?" first, exactly like
    /// the demo's openApp (blocked, limited and free all show the shield).
    static func shields(_ mode: AppMode) -> Bool { mode != .always }
}

/// One unshielded stretch on one app (AppState's `Session`).
nonisolated struct ScreenTimeSession: Equatable, Sendable {
    var app: String
    /// how long the shield stays down
    var minutes: Double
    /// 'open' | 'pass' | 'free' | 'always'
    var kind: String
    /// ms since 1970 (JS.nowMs)
    var startedAt: Double
}

nonisolated enum ScreenTimeEvent: Equatable, Sendable {
    /// the shield's "talk to rilo" button → Rilo's notification → the app
    case shieldTapped(app: String)
    /// a session ended while Rilo wasn't on screen (its minutes ran out, or
    /// they left and the session's window closed). The shield is already
    /// back up; charge it as `minutes` used.
    case sessionEnded(app: String, minutes: Double)
    /// the shield's "never mind": they didn't open it (a win)
    case shieldNeverMind(app: String)
    /// an app whose check-in was the Shortcuts automation got used with no
    /// check-in: the automation is gone, so it's back on the shield
    case automationMissing(app: String)
    /// the shield's own "open <app>" after its countdown: the shield is
    /// already down and iOS's timer is running. Rilo records the session
    /// (`at` = when it started) and counts the open.
    case shieldUnlocked(app: String, minutes: Double, at: Double)
}

// MARK: - the demo (DEBUG only: never in TestFlight / App Store builds)

#if DEBUG
/// DEMO: what the app has always done. No real blocking; the shield is
/// Rilo's own ShieldView, the "notification" is BannerOverlay, the session
/// is AppOpenView's timer. It only remembers what it was told (handy for
/// DEBUG checks), and never produces events.
@MainActor
final class DemoScreenTimeService: ScreenTimeService {
    private(set) var authorization: ScreenTimeAuth = .notDetermined
    let usesSystemPicker = false
    let pickedAppKeys: [String]? = nil
    let drawsShieldInApp = true

    /// the last rules applied and the session running (nothing reads these
    /// but DEBUG checks)
    private(set) var rules: ScreenTimeRules = .empty
    private(set) var session: ScreenTimeSession? = nil

    func requestAuthorization() async -> ScreenTimeAuth {
        authorization = .approved
        return authorization
    }

    func apply(_ rules: ScreenTimeRules) { self.rules = rules }
    func startSession(_ session: ScreenTimeSession) { self.session = session }
    func endSession(app: String, minutesUsed: Double) {
        if session?.app == app { session = nil }
    }
    func dayRolledOver(to dateKey: String) { session = nil }
    func takeEvents() -> [ScreenTimeEvent] { [] }
}
#endif

// MARK: - THE switch

enum ScreenTime {
    /// Real Screen Time everywhere. The demo service only exists in DEBUG:
    /// the `-demoscreentime` launch argument (`FeatureFlags`; there is no
    /// button for it), and the screenshot seeds and checks. Release never
    /// builds it in as an option.
    @MainActor
    static func make() -> any ScreenTimeService {
        #if DEBUG
        /* the screenshot seeds and checks always run on the demo */
        if DemoSeed.screenArg != nil || DemoSeed.flag("-selfcheck") || DemoSeed.flag("-flowcheck") { return DemoScreenTimeService() }
        if !FeatureFlags.REAL_SCREEN_TIME { return DemoScreenTimeService() }
        #endif
        return FamilyControlsScreenTimeService()
    }

    /// true when Rilo is really blocking (the switch is on and it's not a
    /// DEBUG seed / check). Screens that differ between the two read this.
    @MainActor
    static func isReal(_ service: any ScreenTimeService) -> Bool { service.usesSystemPicker }
}

extension ScreenTimeService {
    /// demo: nothing for iOS to count (the habits use Rilo's timer)
    func watchHabits(_ watch: [HabitAppWatch]) {}
}

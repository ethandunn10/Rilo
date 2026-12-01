import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import WidgetKit

/// REAL Screen Time (target: Rilo app). Needs the Family Controls
/// entitlement (paid Apple Developer account) and the App Group.
///
/// How the demo's flow maps onto the phone:
///   demo ShieldView          → iOS's shield, drawn by ShieldConfigurationExtension
///   demo banner tap          → ShieldActionExtension posts Rilo's notification;
///                              opening the app hands over `.shieldTapped`
///   intercept → whyopen      → the same Rilo screens
///   Quick ½ / Full 1         → startSession: unshield that app, and watch it with
///                              a DeviceActivity window + "minutes used" thresholds
///   minutes run out          → DeviceActivityMonitorExtension shields it again
///                              and posts `.sessionEnded`, charged in halves
///   midnight                 → the daily schedule's intervalDidStart: fresh day
@MainActor
final class FamilyControlsScreenTimeService: ScreenTimeService {
    private let auth = AuthorizationCenter.shared
    private let store = ManagedSettingsStore(named: .rilo)
    private let activity = DeviceActivityCenter()
    private var lastWidget: WidgetSnapshot?

    init() {
        if allowed { startDailySchedule() }
    }

    /// Screen Time is allowed. Until it is, Rilo doesn't touch iOS's Screen
    /// Time services at all (shields, schedules): every call would fail,
    /// and they queued up ahead of Apple's permission pop-up, which made
    /// "allow" slow.
    private var allowed: Bool { auth.authorizationStatus == .approved }

    // MARK: permission

    var authorization: ScreenTimeAuth {
        switch auth.authorizationStatus {
        case .approved: return .approved
        case .denied: return .denied
        default: return .notDetermined
        }
    }

    func requestAuthorization() async -> ScreenTimeAuth {
        do {
            /* .individual: the teen authorizes their own phone with Face ID /
               passcode (no parent needed; 13+ is the app's age) */
            try await auth.requestAuthorization(for: .individual)
        } catch {
            /* cancelled, or Screen Time is off / restricted */
            track("screentime", "ios said no: \(error.localizedDescription)")
        }
        /* a fresh install's launch-time schedule failed (no permission yet):
           start the midnight reset now that it's allowed */
        if authorization == .approved {
            /* now it's allowed: everything held back goes on now */
            startDailySchedule(force: true)
            shieldNow()
        }
        return authorization
    }

    // MARK: picking apps

    let usesSystemPicker = true
    let drawsShieldInApp = false

    var pickedAppKeys: [String]? { RiloTokens.keys() }

    /// AppPickerView hands the new selection here. New picks are shielded
    /// on the next `apply` (AppState re-syncs after the save).
    var selection: FamilyActivitySelection {
        get { RiloTokens.selection }
        set {
            RiloTokens.selection = newValue
            shieldNow()
        }
    }

    // MARK: rules

    /// the last set iOS was told to count (so it only restarts on a change)
    private var habitWatchSent: [HabitAppWatch]? = nil

    func watchHabits(_ watch: [HabitAppWatch]) {
        guard allowed, watch != habitWatchSent else { return }
        habitWatchSent = watch
        RiloTokens.startHabitMonitoring(watch)
    }

    func apply(_ rules: ScreenTimeRules) {
        RiloShared.rules = SharedRules(
            dateKey: rules.dateKey,
            apps: rules.apps.mapValues { a in
                SharedApp(mode: a.mode.rawValue, shielded: a.shielded, opensLeft: a.opensLeft,
                          minutesPerOpen: a.minutesPerOpen, lockKind: a.lockKind, automated: a.automated,
                          opensPerDay: a.opensPerDay, underKind: a.underKind)
            },
            strict: rules.strict, scheduleKind: rules.scheduleKind, scheduleUntil: rules.scheduleUntil,
            planRule: rules.planRule,
            bonusOpensLeft: rules.bonusOpensLeft > 0 ? rules.bonusOpensLeft : nil)
        updateWidget(rules)
        /* no Screen Time yet: nothing to set on the phone (see `allowed`) */
        guard allowed else { return }
        shieldNow()
        /* the daily-limit rule: the total to watch for (0 = none) */
        let limit = rules.planRule == "daily" ? rules.dailyMins : 0
        RiloShared.dailyLockAt = limit
        RiloShared.dailyBaseLimit = rules.planRule == "daily" ? rules.dailyBaseMins : 0
        /* (or the apps it counts changed: an app made always-allowed stops counting) */
        let planKeysChanged = limit > 0
            && Self.dailyPlanTokens().signature != (UserDefaults.standard.string(forKey: Self.DAILY_PLAN_KEYS) ?? "")
        if limit != dailyLimit || planKeysChanged || RiloShared.dailyArmedVersion != RiloTokens.DAILY_EVENTS_VERSION {
            dailyLimit = limit
            startDailySchedule(force: true)
        }
        /* the block-time rule: its windows, run by iOS */
        if rules.blocks != blocks {
            blocks = rules.blocks
            startBlockSchedules()
        }
    }

    /// the daily limit being watched, in minutes (0 = none). Starts from
    /// the saved one, so opening Rilo doesn't register it all over again.
    private var dailyLimit: Int = RiloShared.dailyArmedLimit
    /// the block windows registered with iOS
    private var blocks: [ScreenTimeRules.BlockWindow]? = nil

    /// Each block window as its own repeating DeviceActivity schedule
    /// ("rilo.block.<kind>.<id>"): the monitor shields the picked apps when
    /// one starts and lifts them when it ends, with Rilo closed.
    private func startBlockSchedules() {
        let old = activity.activities.filter { $0.rawValue.hasPrefix("rilo.block.") }
        if !old.isEmpty { activity.stopMonitoring(old) }
        for w in blocks ?? [] {
            var start = DateComponents(hour: w.from / 60, minute: w.from % 60)
            var end = DateComponents(hour: w.to / 60, minute: w.to % 60, second: w.to == 24 * 60 - 1 ? 59 : 0)
            start.weekday = w.weekday
            end.weekday = w.weekday
            let schedule = DeviceActivitySchedule(intervalStart: start, intervalEnd: end, repeats: true)
            do { try activity.startMonitoring(.riloBlock(kind: w.kind, id: w.id), during: schedule) }
            catch { track("screentime", "block \(w.id) failed: \(error.localizedDescription)") }
        }
        /* already inside a window: shield now (the monitor only hears starts) */
        shieldNow()
    }

    private func shieldNow() {
        guard allowed else { return }
        RiloTokens.applyShields(rules: RiloShared.rules, session: liveSession, store: store)
    }

    /// the saved session, unless its window has long passed (the monitor
    /// normally clears it; this is the backstop if it never ran)
    private var liveSession: SharedSession? {
        guard let s = RiloShared.session else { return nil }
        let window = RiloShared.windowMinutes(for: s.minutes)
        if RiloShared.nowMs - s.startedAt > window * 60_000 { RiloShared.session = nil; return nil }
        return s
    }

    // MARK: sessions

    func startSession(_ session: ScreenTimeSession) {
        let shared = SharedSession(app: session.app, kind: session.kind, minutes: session.minutes,
                                   startedAt: session.startedAt)
        RiloShared.session = shared
        shieldNow()
        if session.kind == "always" { activity.stopMonitoring([.riloSession, .riloRelock]); return }
        do {
            try RiloTokens.startSessionMonitoring(shared, center: activity)
            /* Rilo is on screen, so iOS lets it start the Live Activity */
            RiloLiveActivity.start(shared, from: "app")
        } catch {
            /* can't watch it: shield it again straight away rather than leave it open */
            track("screentime", "session monitor failed: \(error.localizedDescription)")
            RiloShared.session = nil
            shieldNow()
        }
    }

    func endSession(app: String, minutesUsed: Double) {
        if RiloShared.pendingRelock == app { RiloShared.pendingRelock = nil }
        let current = RiloShared.session
        if current?.app == app {
            RiloShared.session = nil
            /* the monitor's safety net reads this: a Rilo session ran today */
            if minutesUsed > 0 { RiloShared.addUsage(app: app, minutes: minutesUsed) }
        }
        /* the shield may have started a NEW session on another app while
           this one ran: its monitors and timer are that session's, so leave them */
        if current == nil || current?.app == app {
            activity.stopMonitoring([.riloSession, .riloRelock])
            RiloLiveActivity.endAll()
        }
        shieldNow()
    }

    // MARK: the day

    /// midnight to midnight, repeating: the monitor's intervalDidStart is
    /// the daily reset even when Rilo isn't running
    /// the picked apps the daily limit counts (not always-allowed), and a
    /// signature of them so a change re-registers the events
    static let DAILY_PLAN_KEYS = "rilo.dailyArmedPlanKeys"
    static func dailyPlanTokens(_ sel: FamilyActivitySelection = RiloTokens.selection)
        -> (apps: Set<ApplicationToken>, cats: Set<ActivityCategoryToken>, signature: String) {
        let rules = RiloShared.rules.apps
        let apps = sel.applicationTokens.filter { rules[RiloTokens.key(for: $0)]?.mode != "always" }
        let cats = sel.categoryTokens.filter { rules[RiloTokens.key(for: $0)]?.mode != "always" }
        let keys = apps.map { RiloTokens.key(for: $0) }.sorted() + cats.map { RiloTokens.key(for: $0) }.sorted()
        return (apps, cats, keys.joined(separator: ","))
    }

    private func startDailySchedule(force: Bool = false) {
        guard allowed else { return }
        guard force || !activity.activities.contains(.riloDaily) else { return }
        let schedule = DeviceActivitySchedule(intervalStart: DateComponents(hour: 0, minute: 0),
                                              intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
                                              repeats: true)
        let sel = RiloTokens.selection
        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        /* the daily-limit rule: all the picked apps together, counted by iOS
           from midnight (today's use so far counts too) */
        if !sel.applicationTokens.isEmpty || !sel.categoryTokens.isEmpty {
            func event(_ mins: Int) -> DeviceActivityEvent {
                DeviceActivityEvent(applications: sel.applicationTokens, categories: sel.categoryTokens,
                                    webDomains: [], threshold: DateComponents(hour: mins / 60, minute: mins % 60),
                                    includesPastActivity: true)
            }
            /* the real time on the picked apps today, every 15 minutes, with
               any rule (Rilo can't read usage; iOS tells the monitor as each
               mark passes). Home, Rilo's mood, streaks and "left" use it. */
            for m in RiloTokens.dailyProgressMarks(RiloTokens.PROGRESS_UP_TO + 1) { events[.riloDailyUsed(m)] = event(m) }
        }
        /* the daily limit (THE FINAL RULE): the BLOCKED apps together, a
           mark every 5 minutes. At the number every blocked app locks, even
           with Rilo closed; already over = iOS fires it straight away
           (past activity counts). */
        /* only the plan's apps: an always-allowed app never counts toward
           the limit (an app with no rule yet still counts) */
        let plan = Self.dailyPlanTokens(sel)
        let appsChanged = plan.signature != (UserDefaults.standard.string(forKey: Self.DAILY_PLAN_KEYS) ?? "")
        UserDefaults.standard.set(plan.signature, forKey: Self.DAILY_PLAN_KEYS)
        if dailyLimit > 0 && (!plan.apps.isEmpty || !plan.cats.isEmpty) {
            func total(_ mins: Int) -> DeviceActivityEvent {
                DeviceActivityEvent(applications: plan.apps, categories: plan.cats,
                                    webDomains: sel.webDomainTokens,
                                    threshold: DateComponents(hour: mins / 60, minute: mins % 60),
                                    includesPastActivity: true)
            }
            for m in RiloTokens.totalMarks() { events[.riloTotalUsed(m)] = total(m) }
            events[.riloTotalLimit(dailyLimit)] = total(dailyLimit)
        }
        /* a new limit starts a clean count: iOS re-sends everything from
           midnight for the new events */
        if RiloShared.dailyArmedLimit != max(0, dailyLimit) || RiloShared.dailyArmedVersion != RiloTokens.DAILY_EVENTS_VERSION {
            RiloShared.dailyUse = RiloShared.DailyUse(date: RiloShared.todayKey())
            RiloShared.totalUse = RiloShared.TotalUse(date: RiloShared.todayKey())
        } else if appsChanged && dailyLimit > 0 {
            /* different apps counted: their total starts clean (iOS re-sends it from midnight) */
            RiloShared.totalUse = RiloShared.TotalUse(date: RiloShared.todayKey())
        }
        RiloShared.dailyArmedLimit = max(0, dailyLimit)
        RiloShared.dailyArmedVersion = RiloTokens.DAILY_EVENTS_VERSION
        do { try activity.startMonitoring(.riloDaily, during: schedule, events: events) }
        catch { track("screentime", "daily schedule failed: \(error.localizedDescription)") }
    }


    func dayRolledOver(to dateKey: String) {
        RiloShared.session = nil
        activity.stopMonitoring([.riloSession, .riloRelock])
        var rules = RiloShared.rules
        rules.dateKey = dateKey
        RiloShared.rules = rules
        startDailySchedule()
        shieldNow()
    }

    // MARK: events from the extensions

    func takeEvents() -> [ScreenTimeEvent] {
        RiloShared.takeEvents().compactMap { e in
            switch e.kind {
            case "shieldTapped": return .shieldTapped(app: e.app)
            case "sessionEnded": return .sessionEnded(app: e.app, minutes: e.minutes)
            case "shieldNeverMind": return .shieldNeverMind(app: e.app)
            case "automationMissing": return .automationMissing(app: e.app)
            case "shieldUnlocked": return .shieldUnlocked(app: e.app, minutes: e.minutes, at: e.at)
            default: return nil
            }
        }
    }

    // MARK: the widget

    private func updateWidget(_ rules: ScreenTimeRules) {
        /* opens only exist on the open limit plan */
        let limited = rules.planRule == "opens" ? rules.apps.values.filter { $0.mode == .limited } : []
        let face = Self.widgetMood(rules, limited: limited)
        let snap = WidgetSnapshot(dateKey: rules.dateKey, mood: face.mood, note: face.note, skin: rules.skin,
                                  /* the habit bonus pool counts once, not per app */
                                  opensLeft: limited.reduce(0) { $0 + $1.opensLeft } + (limited.isEmpty ? 0 : rules.bonusOpensLeft),
                                  limitedApps: limited.count,
                                  updatedAt: RiloShared.nowMs, word: face.word)
        var same = lastWidget
        same?.updatedAt = snap.updatedAt
        if same == snap { return }
        lastWidget = snap
        RiloShared.widget = snap
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Rilo's face + line for the widget, by the plan: the daily limit
    /// counts minutes (rules.mood / note), opens count opens left, block
    /// time says whether a lock is on. Never the minutes goal on the others.
    /// `word`: the small widget's word under Rilo for this plan (nil: the
    /// widget's own mood words, which only fit the daily limit)
    static func widgetMood(_ rules: ScreenTimeRules, limited: [ScreenTimeRules.App]) -> (mood: String, note: String, word: String?) {
        /* a bedtime / school / focus lock is on: that's the news, on every plan */
        switch rules.scheduleKind {
        case "bedtime": return ("sleepy", "bedtime lock is on. get some sleep.", "bedtime lock")
        case "school": return ("coach", "school lock is on. focus up.", "school lock")
        case "focus": return ("coach", "focus lock is on. you got this.", "focus lock")
        default: break
        }
        switch rules.planRule {
        case "opens":
            if rules.mood == "sleepy" { return (rules.mood, rules.note, nil) }
            guard !limited.isEmpty else { return ("coach", "open rilo to set your opens.", nil) }
            let left = limited.reduce(0) { $0 + $1.opensLeft } + rules.bonusOpensLeft
            let perDay = limited.reduce(0) { $0 + $1.opensPerDay }
            if left <= 0 { return ("letdown", "no opens left today. go do something real.", "no opens left") }
            if left <= 1 || (perDay > 0 && left <= perDay / 4) {
                return ("curious", "almost out of opens. make them count.", "almost out of opens")
            }
            return ("proud", "you've still got opens left. nice.", "opens left. nice")
        case "blocktime":
            switch rules.scheduleKind {
            case "bedtime": return ("sleepy", "bedtime lock is on. get some sleep.", "bedtime lock")
            case "school": return ("coach", "school lock is on. focus up.", "school lock")
            case "focus": return ("coach", "focus lock is on. you got this.", "focus lock")
            default: return ("proud", "no lock right now. use it well.", "no lock now")
            }
        default:
            return (rules.mood, rules.note, nil)
        }
    }
}

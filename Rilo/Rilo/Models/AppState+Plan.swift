import Foundation

/// The plan screen's one blocking rule (PlanRule), and what it does:
///
///   opens      the picked apps are Limited: X opens a day, Y min each.
///              The shield is up all the time; every open is a check-in.
///   daily      THE FINAL RULE: their number is ONE combined daily limit
///              for the BLOCKED apps together (never the whole phone).
///              Left = number minus today's real time on the blocked apps
///              (blockedUsedToday). The shield is always up; each unlock
///              is a "daily" session that runs till it's 0. iOS counts the
///              blocked apps (DeviceActivity events, even with Rilo
///              closed); at the number they all lock until midnight
///              ("dailylimit"), emergency pass only.
///   blocktime  locked during school hours and bedtime (School + Bedtime,
///              iOS schedules), emergency pass only. Outside the windows
///              the shield is STILL up: each unlock is 15 min, any number.
/// Every plan: the picked apps are always shielded, every open goes
/// through Rilo.
extension AppState {
    static let PLAN_KINDS = ["daily", "opens", "blocktime"]
    /// the block time plan turned bedtime + school on itself (so leaving
    /// it turns them off again)
    static let BLOCK_PRESETS_BY_PLAN = "rilo.blockPresetsByPlan"
    /// the school hours the block time plan turned on ("08:00-15:00"),
    /// "" / missing when it didn't turn school on
    static let BLOCK_PRESETS_SCHOOL = "rilo.blockPresetsSchool"

    /// Rilo's pick on the plan cards: open limit, for everyone (the user
    /// can switch any time, here or in You ▸ your plan)
    var recommendedRule: String { "opens" }

    /// THE PLAN RULES' numbers, from their goal and picked apps (StartPlan)
    var startPlan: StartPlan {
        StartPlan.make(goalHours: time.goal, apps: max(1, planApps.count))
    }

    /// the picked apps a plan locks (not always-allowed or fully blocked)
    var planApps: [String] {
        tracked.filter { settingOf($0).mode != .always && settingOf($0).mode != .blocked }
    }

    /// the daily limit: the picked apps' pool (their number, min 30m)
    var suggestedDailyMins: Int { startPlan.dailyMins }

    /// the open limit per app: pool / 15 / apps, 15 min each
    var suggestedOpens: AppSetting {
        let p = startPlan
        return AppSetting(mode: .limited, opens: p.opens, minutes: p.minutesEach)
    }

    /// school hours from the calendar: a weekday event titled "school" (or
    /// "school day"), never "after school practice"; nil = not known
    var calendarSchoolHours: (from: String, to: String)? {
        guard let e = calendarWeek.first(where: {
            ["school", "school day"].contains($0.title.lowercased().trimmingCharacters(in: .whitespaces)) && $0.end != nil
                && !["sat", "sun"].contains(String($0.day.lowercased().prefix(3)))
        }), let end = e.end else { return nil }
        return (e.at, end)
    }

    /// Turn a rule on. Switching away from opens keeps the per-app opens,
    /// so switching back gives them back.
    func applyPlanRule(_ kind: String) {
        guard Self.PLAN_KINDS.contains(kind) else { return }
        /* strict mode: "24 hours to loosen anything", so no switching the
           plan around it (they turn strict off first) */
        if strictLocksPlan && kind != planRule.kind {
            track("plan", "switch refused: strict")
            return
        }
        var rule = planRule
        let switching = rule.chosen && rule.kind != kind
        /* a full switch: nothing from the old plan carries on (its running
           session ends now and is charged as it was; no carry-on open) */
        if switching {
            if let s = runningSession(), let app = s.app {
                finishSession(app, minutesUsed: max(0, (JS.nowMs - s.startedAt) / 60_000), goHome: false)
            }
            day.lastSession = nil
            savedNote = nil
            /* leaving block time: the bedtime / school windows IT turned on
               go off with it. Ones they set up themselves stay, and so does
               a preset they've since edited (its hours aren't ours any more:
               it's theirs now) */
            if rule.kind == "blocktime" && UserDefaults.standard.bool(forKey: Self.BLOCK_PRESETS_BY_PLAN) {
                if bedtime.from == "22:00" && bedtime.to == "07:00" { bedtime.on = false }
                let planSchool = UserDefaults.standard.string(forKey: Self.BLOCK_PRESETS_SCHOOL) ?? ""
                if !planSchool.isEmpty && planSchool == "\(school.from)-\(school.to)" { school.on = false }
            }
            UserDefaults.standard.set(false, forKey: Self.BLOCK_PRESETS_BY_PLAN)
            UserDefaults.standard.removeObject(forKey: Self.BLOCK_PRESETS_SCHOOL)
        }
        let apps = tracked.filter { settingOf($0).mode != .always && settingOf($0).mode != .blocked }
        if !rule.chosen {
            /* the first time: Rilo's start (StartPlan), not the 3 × 15 default */
            for a in apps { rule.opensSettings[a] = suggestedOpens }
        } else if rule.kind == "opens" {
            for a in apps where settingOf(a).mode == .limited { rule.opensSettings[a] = settingOf(a) }
        }
        if !rule.chosen { rule.dailyMins = suggestedDailyMins }
        rule.kind = kind
        rule.chosen = true
        planRule = rule
        for a in apps {
            if kind == "opens" {
                applySetting(a, rule.opensSettings[a] ?? suggestedOpens)
            } else {
                /* no opens to count: the pool (daily) or 15 min an unlock
                   (block time); the shield stays up either way */
                var s = settingOf(a)
                s.mode = .free
                s.minutes = StartPlan.SESSION_MINS
                applySetting(a, s)
            }
        }
        /* habits first: today's bonus follows the plan (opens ↔ minutes) */
        applyHabitBonus()
        /* block time: the two presets, on (editable on the plan screen) */
        if kind == "blocktime" && !bedtime.on && !school.on {
            UserDefaults.standard.set(true, forKey: Self.BLOCK_PRESETS_BY_PLAN)
            var b = bedtime
            b.on = true
            b.from = "22:00"
            b.to = "07:00"
            bedtime = b
            /* school only from a real school event on their calendar, with
               its real hours. "do better in school" in about you says
               nothing about WHEN school is, so it stays off and they add
               the hours themselves (RILO_RULES §1: never make it up) */
            if let cal = calendarSchoolHours {
                var sc = school
                sc.on = true
                sc.from = cal.from
                sc.to = cal.to
                school = sc
                UserDefaults.standard.set("\(cal.from)-\(cal.to)", forKey: Self.BLOCK_PRESETS_SCHOOL)
            }
        }
        track("plan", "rule: \(kind)")
        syncScreenTime(force: true)
    }

    /// The goal moved (You's stepper, or back in onboarding): the plan's
    /// numbers follow it (THE PLAN RULES). A tighter plan lands now; in
    /// strict mode a looser one doesn't (loosening waits, like any other).
    func setGoal(_ t: TimeGoal) {
        /* strict: a bigger goal would loosen the plan, and the plan can't
           follow it, so the goal stays too (never a number that lies) */
        if strictLocksPlan && Plan.hoursToMins(t.goal) > Plan.hoursToMins(time.goal)
            && StartPlan.make(goalHours: t.goal, apps: max(1, planApps.count)).dailyMins > planRule.dailyMins {
            track("plan", "goal up refused: strict")
            return
        }
        time = t
        RiloShared.goalMins = t.goal * 60
        refitPlanToGoal()
    }

    /// `dailyMins`: the exact number they set on the daily limit (the plan
    /// card's 15-min steps); otherwise the goal's pool. A limit that
    /// already matches the goal is kept as it is (a 15m limit isn't
    /// bumped to the 30m pool minimum behind their back).
    func refitPlanToGoal(dailyMins custom: Int? = nil) {
        guard planRule.chosen else { return }
        let p = startPlan
        var rule = planRule
        let target = custom ?? (rule.dailyMins == goalMins ? rule.dailyMins : p.dailyMins)
        let looser = target > rule.dailyMins
        if custom == nil && strict.on && looser { track("plan", "goal up: plan stays (strict)"); return }
        rule.dailyMins = target
        let next = suggestedOpens
        for a in planApps {
            /* strict: an app they'd already tightened past Rilo's number
               keeps its tighter opens (loosening waits) */
            let prev = rule.kind == "opens" ? settingOf(a) : (rule.opensSettings[a] ?? next)
            rule.opensSettings[a] = strict.on && Limits.isLoosening(prev, next) ? prev : next
        }
        planRule = rule
        if rule.kind == "opens" { for a in planApps { applySetting(a, rule.opensSettings[a] ?? next) } }
        track("plan", "refit to the goal: \(target)m")
        syncScreenTime(force: true)
    }

    /// strict mode is on (and onboarding is done): the plan can't change
    var strictLocksPlan: Bool { strict.on && onboarded && planRule.chosen }

    func setDailyLimit(_ mins: Int) {
        /* strict: a bigger limit is loosening; it waits until strict is off */
        if strictLocksPlan && mins > planRule.dailyMins { track("plan", "raise refused: strict"); return }
        let m = min(8 * 60, max(15, mins))
        /* ONE number: the daily limit IS the You tab's goal (both controls
           write here, so they never disagree) */
        time.goal = Double(m) / 60
        RiloShared.goalMins = time.goal * 60
        guard planRule.chosen else {
            var rule = planRule
            rule.dailyMins = m
            planRule = rule
            syncScreenTime(force: true)
            return
        }
        refitPlanToGoal(dailyMins: m)
    }

    /// The daily limit ran out today: iOS said the blocked apps together
    /// reached the number (the monitor saves the day it
    /// happened), or Rilo's own count did.
    var dailyLimitHit: Bool {
        guard planRule.kind == "daily", planRule.dailyMins > 0 else { return false }
        let u = RiloShared.totalUse
        /* only a hit at THIS number, today: raising it unlocks */
        if u.date == dateKey && u.hitLimit == dailyLimitToday { return true }
        return dailyLimitLeft <= 0
    }

    /// THE FINAL RULE (Nov 29 late): today's REAL time on the BLOCKED apps
    /// together. iOS tells the monitor every 5 minutes ("at least 35m on
    /// them"), so the minutes of Rilo sessions that ended since iOS's last
    /// mark go on top (`extraMins`), or a 2-minute unlock would vanish until
    /// the next mark. Never less than what Rilo timed itself on them. Demo
    /// Screen Time: what Rilo timed.
    var blockedUsedToday: Double {
        let timed = usedTotalToday
        /* (demo: nothing writes totalUse, so it's what Rilo timed) */
        let u = RiloShared.totalUse
        let ios = u.date == dateKey ? Double(u.usedMins) + u.extraMins : 0
        return max(ios, timed)
    }

    /// minutes left today on the daily limit: the number minus today's real
    /// time on the blocked apps. Every screen shows THIS.
    var dailyLimitLeft: Int {
        let left = max(0, dailyLimitToday - Int(blockedUsedToday.rounded()))
        /* a session running: its end date is when the time runs out (the
           session bar, Home and the Live Activity all count to it) */
        if let end = dailySessionEnd {
            return min(left, max(0, Int(((end - JS.nowMs) / 60_000).rounded(.up))))
        }
        return left
    }

    /// "3h 30m left today" ("about" on a real phone: iOS counts in 5-minute
    /// steps). The ONE line every screen uses.
    var dailyLeftText: String {
        "\(realScreenTime ? "about " : "")\(Plan.fmtMins(Double(dailyLimitLeft))) left today"
    }

    /// ms the running daily-pool session ends, if one is running
    var dailySessionEnd: Double? {
        guard let s = runningSession(), s.kind == "daily" else { return nil }
        return s.startedAt + s.cap * 60_000
    }

    /// one unlock's length on a Free (plan) app: what's left of the pool
    /// on the daily limit, 15 min on block time
    func planOpenMinutes(_ app: String) -> Double {
        let s = settingOf(app)
        if onPool(app) { return Double(dailyLimitLeft) }
        if planRule.kind == "blocktime" && s.mode != .blocked && s.mode != .always { return Double(StartPlan.SESSION_MINS) }
        return Double(s.minutes)
    }

    /// on the daily limit, this app runs on the shared pool. Decided by the
    /// PLAN, not the app's own setting (an app left "limited" from an
    /// older plan used to get a 15-min open instead of the pool)
    func onPool(_ app: String) -> Bool {
        let m = settingOf(app).mode
        return planRule.kind == "daily" && m != .always && m != .blocked
    }

    /// Rilo just (re)built per-app opens (onboarding's answers, the goal
    /// stepper): on daily limit / block time they're kept for a switch
    /// back to open limit, never run (the picked plan is the plan)
    /// The open limit is always 15 min an open (THE 3 PLANS #2), so
    /// Rilo's opens keep his count per app but every open is 15 min.
    func keepPlanAfterRiloLimits() {
        for a in planApps where settingOf(a).mode == .limited && settingOf(a).minutes != StartPlan.SESSION_MINS {
            var s = settingOf(a)
            s.minutes = StartPlan.SESSION_MINS
            applySetting(a, s)
        }
        guard planRule.chosen, planRule.kind != "opens" else { return }
        var rule = planRule
        for a in planApps where settingOf(a).mode == .limited { rule.opensSettings[a] = settingOf(a) }
        planRule = rule
        normalizePlanApps()
    }

    /// daily limit / block time: no app keeps per-open limits (they'd fight
    /// the plan). Runs on launch and whenever Rilo comes back.
    func normalizePlanApps() {
        /* strict mode's waiting bedtime / school changes land once their
           24 hours are up (this runs every time Rilo opens) */
        landScheduleWait()
        guard planRule.chosen, planRule.kind != "opens" else { return }
        for a in tracked where settingOf(a).mode == .limited {
            var s = settingOf(a)
            s.mode = .free
            s.minutes = StartPlan.SESSION_MINS
            applySetting(a, s)
        }
    }

    /// Home's one line under an app: what's left, or until when it's locked
    func homeStatus(_ app: String) -> String {
        let setting = settingOf(app)
        let lock = lockOf(app)
        if setting.mode == .blocked { return "blocked" }
        if setting.mode == .always { return "always allowed" }
        if lock.locked {
            switch lock.kind {
            case "dailylimit": return "locked till midnight"
            case "habits": return "locked till your habits are done"
            case "bedtime", "school", "focus": return "locked till \(Addons.fmtClock(lock.until))"
            default: return "no opens left today"
            }
        }
        switch planRule.kind {
        case "daily":
            return "\(dailyLeftText) · all blocked apps"
        case "blocktime":
            if let next = nextBlockStart { return "open · locks at \(Addons.fmtClock(next))" }
            return "open · \(StartPlan.SESSION_MINS) min an unlock"
        default:
            if setting.mode != .limited { return "free right now" }
            let left = availOf(app)
            return "\(Limits.fmtOpens(left)) \(left > 0 && left <= 1 ? "open" : "opens") left · \(setting.minutes) min each"
        }
    }

    /// "HH:MM" the next school / bedtime lock starts today, if one does
    var nextBlockStart: String? {
        var starts: [Int] = []
        /* (a window that never locks, like 10pm to 10pm, has no start) */
        let bedOK = bedtime.on && Addons.windowLength(bedtime.from, bedtime.to) > 0
        if bedOK { starts.append(Addons.toMins(bedtime.from)) }
        if school.on && Addons.toMins(school.from) < Addons.toMins(school.to) {
            let key = Addons.SCHOOL_DAYS[Addons.dayIndexOf(Date())]
            if school.days.contains(key) { starts.append(Addons.toMins(school.from)) }
        }
        /* bedtime repeats every night: at 11:25pm a 1:25am bedtime is still
           the next lock (it used to vanish after 10pm) */
        var next = starts.filter({ $0 > nowMins }).min()
        if next == nil, bedOK { next = Addons.toMins(bedtime.from) }
        guard let next else { return nil }
        return String(format: "%02d:%02d", next / 60, next % 60)
    }

    // MARK: bedtime / school edits (strict: loosening waits 24 hours)

    /// a bedtime / school change strict mode is holding back, and when it lands
    nonisolated struct ScheduleWait: Codable, Equatable, Sendable {
        var bedtime: Bedtime? = nil
        var bedtimeAt: Double = 0
        var school: School? = nil
        var schoolAt: Double = 0
        var isEmpty: Bool { bedtime == nil && school == nil }
    }

    static let SCHEDULE_WAIT = "rilo.scheduleWait"
    static let SCHEDULE_WAIT_MS: Double = 24 * 60 * 60 * 1000

    var scheduleWait: ScheduleWait {
        get {
            guard let data = UserDefaults.standard.data(forKey: Self.SCHEDULE_WAIT),
                  let w = try? JSONDecoder().decode(ScheduleWait.self, from: data) else { return ScheduleWait() }
            return w
        }
        set {
            if newValue.isEmpty { UserDefaults.standard.removeObject(forKey: Self.SCHEDULE_WAIT) }
            else if let data = try? JSONEncoder().encode(newValue) { UserDefaults.standard.set(data, forKey: Self.SCHEDULE_WAIT) }
        }
    }

    /// strict mode is on (after onboarding): bedtime / school can't loosen now
    var strictLocksSchedule: Bool { strict.on && onboarded }

    /// Every bedtime change goes through here. Tighter (on, longer) is
    /// instant. In strict mode, off / shorter waits 24 hours (RILO_RULES
    /// §7). Returns false when it's waiting.
    @discardableResult
    func setBedtime(_ next: Bedtime) -> Bool {
        landScheduleWait()
        var w = scheduleWait
        /* strict, or a looser change already waiting (turning strict off
           doesn't skip the wait: Ethan, Dec 1). The newest pick waits out
           the time that's left. */
        let waiting = w.bedtime != nil && w.bedtimeAt > 0
        if (strictLocksSchedule || waiting) && Addons.loosens(bedtime: bedtime, next) {
            w.bedtime = next
            if strictLocksSchedule || !waiting { w.bedtimeAt = JS.nowMs + Self.SCHEDULE_WAIT_MS }
            scheduleWait = w
            track("schedule", "bedtime change waits 24h (strict)")
            return false
        }
        /* their newest pick wins: an older change still waiting is dropped */
        if w.bedtime != nil { w.bedtime = nil; w.bedtimeAt = 0; scheduleWait = w }
        if next != bedtime {
            bedtime = next
            track("schedule", next.on ? "bedtime \(next.from)-\(next.to)" : "bedtime off")
        }
        return true
    }

    /// Every school mode change goes through here (same rules as bedtime).
    @discardableResult
    func setSchool(_ next: School) -> Bool {
        landScheduleWait()
        var w = scheduleWait
        /* strict, or a looser change already waiting (turning strict off
           doesn't skip the wait: Ethan, Dec 1). The newest pick waits out
           the time that's left. */
        let waiting = w.school != nil && w.schoolAt > 0
        if (strictLocksSchedule || waiting) && Addons.loosens(school: school, next) {
            w.school = next
            if strictLocksSchedule || !waiting { w.schoolAt = JS.nowMs + Self.SCHEDULE_WAIT_MS }
            scheduleWait = w
            track("schedule", "school change waits 24h (strict)")
            return false
        }
        if w.school != nil { w.school = nil; w.schoolAt = 0; scheduleWait = w }
        if next != school {
            school = next
            track("schedule", next.on ? "school \(next.days.joined(separator: ",")) \(next.from)-\(next.to)" : "school off")
        }
        return true
    }

    /// "never mind": the waiting change is dropped, nothing changes
    func cancelScheduleWait(_ which: String) {
        var w = scheduleWait
        if which == "bedtime" { w.bedtime = nil; w.bedtimeAt = 0 } else { w.school = nil; w.schoolAt = 0 }
        scheduleWait = w
        track("schedule", "\(which) change cancelled")
    }

    /// The waiting changes whose 24 hours are up land. Turning strict off
    /// doesn't skip the wait (Ethan, Dec 1). Runs whenever Rilo opens (normalizePlanApps)
    /// and on every bedtime / school edit. Returns true if one landed.
    @discardableResult
    func landScheduleWait(now: Double = JS.nowMs) -> Bool {
        var w = scheduleWait
        guard !w.isEmpty else { return false }
        var landed = false
        if let b = w.bedtime, w.bedtimeAt <= now {
            bedtime = b; w.bedtime = nil; w.bedtimeAt = 0; landed = true
            track("schedule", "bedtime change landed")
        }
        if let s = w.school, w.schoolAt <= now {
            school = s; w.school = nil; w.schoolAt = 0; landed = true
            track("schedule", "school change landed")
        }
        if landed { scheduleWait = w }
        return landed
    }

    /// one line for each rule's card: what it does, with the real numbers
    func planLine(_ kind: String) -> String {
        switch kind {
        case "daily":
            return "\(Plan.fmtMins(Double(planRule.dailyMins))) a day on your blocked apps, all together. then they lock till tomorrow."
        case "blocktime":
            var parts: [String] = []
            if bedtime.on { parts.append("\(Addons.fmtClock(bedtime.from))-\(Addons.fmtClock(bedtime.to))") }
            if school.on { parts.append("school \(Addons.fmtClock(school.from))-\(Addons.fmtClock(school.to))") }
            return parts.isEmpty ? "pick the hours your apps stay locked."
                : "locked \(parts.joined(separator: " and "))."
        default:
            let list = planOpensEach
            let mins = list.first?.minutes ?? StartPlan.SESSION_MINS
            if planOpensVary {
                /* apps with different opens: one app's number would be wrong
                   for the others, so the total and "each has its own" */
                let total = list.reduce(0.0) { $0 + $1.opens }
                return "\(Self.opensWords(total)) a day across your \(list.count) apps (each has its own), \(mins) min each."
            }
            let o = list.first?.opens ?? suggestedOpens.opens
            return "\(Self.opensWords(o)) a day per app, \(mins) min each."
        }
    }

    /// each plan app's opens a day on the open limit: the live setting
    /// while it's the plan, the kept one otherwise (Rilo's start if none)
    var planOpensEach: [AppSetting] {
        let list = planApps.compactMap { a -> AppSetting? in
            let live = settingOf(a).mode == .limited ? settingOf(a) : nil
            return planRule.kind == "opens" ? live : (planRule.opensSettings[a] ?? live)
        }
        return list.isEmpty ? [suggestedOpens] : list
    }

    /// the apps don't all have the same opens a day
    var planOpensVary: Bool { Set(planOpensEach.map(\.opens)).count > 1 }

    /// "6 opens", "1 open", "½ open"
    static func opensWords(_ n: Double) -> String {
        "\(Limits.fmtOpens(n)) \(n > 0 && n <= 1 ? "open" : "opens")"
    }

    /// the plan cards' big number: "3h a day", "6 opens a day",
    /// "10:00pm-7:00am"
    func planNumber(_ kind: String) -> String {
        switch kind {
        case "daily": return "\(Plan.fmtMins(Double(planRule.dailyMins))) a day"
        case "blocktime":
            if bedtime.on { return "\(Addons.fmtClock(bedtime.from))-\(Addons.fmtClock(bedtime.to))" }
            if school.on { return "\(Addons.fmtClock(school.from))-\(Addons.fmtClock(school.to))" }
            return "pick your hours"
        default:
            /* apps that differ: their total (planShort says "all together") */
            let list = planOpensEach
            let n = planOpensVary ? list.reduce(0.0) { $0 + $1.opens } : (list.first?.opens ?? suggestedOpens.opens)
            return "\(Self.opensWords(n)) a day"
        }
    }

    /// the plan cards' one short line under the number
    func planShort(_ kind: String) -> String {
        switch kind {
        case "daily": return "your blocked apps, all together. then they lock till tomorrow."
        case "blocktime":
            /* the 10pm-7am bedtime is our default, not theirs: say so */
            let bed = bedtime.on && bedtime.from == "22:00" && bedtime.to == "07:00" ? "bedtime (change it anytime). " : ""
            let sc = bedtime.on && school.on ? "+ school \(Addons.fmtClock(school.from))-\(Addons.fmtClock(school.to)). " : ""
            return "\(bed)\(sc)other times: \(StartPlan.SESSION_MINS)\u{00A0}min unlocks."
        default:
            return planOpensVary ? "all your apps together (each has its own), \(StartPlan.SESSION_MINS) min each."
                : "per app, \(StartPlan.SESSION_MINS) min each."
        }
    }

    /// the why under each card, one line
    func planWhy(_ kind: String) -> String {
        switch kind {
        case "daily": return startPlan.why
        case "opens": return startPlan.opensWhy
        default: return "any other time, every unlock is \(StartPlan.SESSION_MINS) min, as many times as you need."
        }
    }
}

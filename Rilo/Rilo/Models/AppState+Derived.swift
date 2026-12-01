import Foundation

/// The values App.jsx works out on every render, as computed properties.
extension AppState {
    /// The Rilo who walks you through onboarding: always the original.
    static let OG_SKIN = "original"

    // MARK: today's numbers

    var dateKey: String { Storage.today() }
    /// the baseline (hours on now, 5h if they never said), in minutes
    var startMins: Int { Plan.hoursToMins(time.now != 0 ? time.now : 5) }
    /// the goal is one number they set: TOTAL screen time
    var goalMins: Int { Plan.hoursToMins(time.goal) }
    /// what the PICKED apps get of it (THE 3 PLANS: their number itself,
    /// at least 30m; on the daily limit, the pool they set). Everything that
    /// measures the picked apps (Rilo's mood, the day's score, XP, the
    /// week bars) compares against THIS, never the whole goal.
    var appsGoalMins: Int {
        planRule.kind == "daily" && planRule.chosen && planRule.dailyMins > 0 ? planRule.dailyMins : startPlan.dailyMins
    }

    var inOnboarding: Bool { Screen.onboarding.contains(screen) }

    /// the apps they picked (capped at 5 on free). Nothing else.
    var watched: [String] { Plan.watchedFor(screenTimeService.pickedAppKeys ?? Apps.pickedApps(apps), hasPro) }
    var tracked: [String] { watched }

    private func breakdownApp(_ app: String) -> BreakdownApp? {
        breakdown?.apps.first { $0.app == app }
    }
    /// what they typically spend on an app, from the baseline
    func typicalFor(_ app: String) -> Double { JS.round(breakdownApp(app)?.mins ?? 0) }
    func pctFor(_ app: String) -> Int? { breakdownApp(app)?.pct }
    func shareFor(_ app: String) -> Double { breakdownApp(app)?.share ?? 0 }

    /// The open that's running right now, if one is: started, not yet
    /// finished, time left. Drives the session bar on every tab.
    func runningSession(now: Double = JS.nowMs) -> Session? {
        let s = session
        guard s.app != nil, s.kind != "always", s.startedAt > 0, finishedSessionAt != s.startedAt else { return nil }
        return now < s.startedAt + s.cap * 60_000 ? s : nil
    }

    /// days in the last 7 that came in under their goal (measured use)
    var daysUnderGoalThisWeek: Int { history.suffix(7).filter(\.hit).count }
    /// every day so far that came in under their goal
    var daysUnderGoalTotal: Int { history.filter(\.hit).count }

    /// Today's time on the picked apps (everything but always-allowed).
    /// Two real sources: the opens Rilo timed itself, and what iOS measured
    /// across the picked apps (DeviceActivity, every 15 minutes, written by
    /// the monitor into RiloShared.dailyUse), so time spent in an app with
    /// no shield (daily limit / block time) counts too. The bigger one.
    var usedTotalToday: Double { usedOn(dateKey) }

    /// the same for the day Rilo is holding (`day`), dated `date`: at
    /// midnight endDay scores YESTERDAY with what iOS measured yesterday,
    /// never today's first minutes
    func usedOn(_ date: String) -> Double {
        let timed = day.date == date
            ? day.used.reduce(0) { n, kv in Limits.countsTowardDay(appSettings, kv.key) ? n + kv.value : n } : 0
        guard realScreenTime else { return timed }
        return max(timed, Double(RiloShared.usedMins(on: date)))
    }

    // MARK: the clock, the windows, the mood

    /// DEMO ONLY: demoClock stands in for the phone's real clock
    var nowMins: Int {
        #if DEBUG
        if let demoClock, !demoClock.isEmpty { return Addons.toMins(demoClock) }
        #endif
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// bedtime / school / focus window (App.jsx `schedule`)
    var schedule: ScheduleLock {
        Addons.lockReason(bedtime: bedtime, school: school, focus: focus, nowMins: nowMins,
                          dayIndex: Addons.dayIndexOf(Date()))
    }
    var asleep: Bool { schedule.kind == "bedtime" }

    var minsSinceBlocked: Double {
        /* no session yet today: no evidence the phone's been down */
        guard let at = day.lastBlockedAt, at != 0 else { return 0 }
        return JS.round((JS.nowMs - at) / 60000)
    }

    /// what Rilo's mood measures, in the plan's own terms: daily limit =
    /// minutes on the blocked apps against the limit; open limit = opens
    /// used against opens today; block time = nothing to measure (neutral)
    private var moodMeasure: (used: Double, goal: Double) {
        switch planRule.kind {
        case "daily": return (blockedUsedToday, Double(dailyLimitToday))
        case "blocktime": return (0, 0)
        default:
            let apps = tracked.filter { settingOf($0).mode == .limited }
            /* (the shared habit bonus pool counts once, not once per app) */
            let pool = bonusOpensLeft * Double(max(0, apps.count - 1))
            return (apps.reduce(0) { $0 + opensUsedFor($1) }, apps.reduce(0) { $0 + totalOpensFor($1) } - pool)
        }
    }

    var riloMood: String {
        let m = moodMeasure
        return Addons.moodForUsage(used: m.used, goal: m.goal, sinceBlockedMins: minsSinceBlocked, asleep: asleep)
    }
    var riloNote: String {
        let m = moodMeasure
        let note = Addons.moodNote(used: m.used, goal: m.goal, sinceBlockedMins: minsSinceBlocked, asleep: asleep,
                                   opens: planRule.kind != "daily" && planRule.kind != "blocktime")
        switch planRule.kind {
        /* the daily limit is a limit (it locks), not a goal */
        case "daily": return note.replacingOccurrences(of: "your goal", with: "your limit")
        /* block time has no minutes to measure: its lock windows instead */
        case "blocktime": return note.isEmpty ? blockTimeNote : note
        default: return note
        }
    }

    /// "school lock till 3:00pm." / "bedtime lock at 10:00pm." / "no lock right now."
    private var blockTimeNote: String {
        let s = schedule
        if s.locked, let until = s.until { return "\(s.kind ?? "your") lock till \(Addons.fmtClock(until))." }
        guard let next = nextBlockStart else { return "no lock right now." }
        let which = bedtime.on && Addons.toMins(bedtime.from) == Addons.toMins(next) ? "bedtime" : "school"
        return "\(which) lock at \(Addons.fmtClock(next))."
    }

    /// time you got back: the picked apps' share of what they said they
    /// spent (their own estimate), minus
    /// what they really used. No estimate → no baseline, nothing made up.
    var back: TimeBack {
        guard time.now > 0 else { return Addons.timeBack(history: [], baselineMins: 0, savedMinutes: stats.savedMinutes) }
        let base = max(0, Double(startMins))
        return Addons.timeBack(history: history, baselineMins: base, savedMinutes: stats.savedMinutes)
    }
    var backSays: String { MockAI.comparisonFor(back.week, spin: history.count) }

    /// what Rilo knows about them: 'hobby' or 'goal'
    func profileList(_ kind: String) -> [String] {
        /* round 8: tiles + details + why */
        return kind == "hobby" ? AboutModel.hobbies(about) : AboutModel.goals(about)
    }

    private func oldProfileList(_ kind: String) -> [String] {
        let list = kind == "hobby" ? Profile.HOBBIES : Profile.GOALS
        let on = list.filter { about.on[$0] == true }
        return on + (kind == "hobby" ? about.extra.hobby : about.extra.goal)
    }

    /// one pass a day, no earning extras
    /// strict: 1 a day, and none once they've borrowed; normal: unlimited
    var passesLeft: Int {
        strict.on ? (day.borrowed != nil ? 0 : max(0, Limits.PASSES_PER_DAY - day.passes)) : Limits.PASSES_UNLIMITED
    }
    /// passes used today (Home shows it)
    var passesUsedToday: Int { day.passes }
    /// a pass for this app: half its per-open minutes
    func passMinutes(_ app: String) -> Double { Limits.passMinutes(settingOf(app).minutes) }

    // MARK: the nightly check-in (Pro)

    var canCheckIn: Bool { hasPro }
    var checkedInToday: Bool { night.date == dateKey }
    var checkInDue: Bool {
        canCheckIn && !checkedInToday && nowMins >= Addons.toMins(night.at.isEmpty ? "21:00" : night.at)
    }

    /// what the calendar means for the week ahead
    var weekAhead: [CalendarPlanItem] {
        calendar.on ? MockAI.calendarPlan(calendarWeek, apps: watched) : []
    }

    // MARK: the first week of questions

    func slotAsk(_ slot: String) -> Ask? {
        /* never ask what onboarding / a check-in already answered (the
           hobbies, scroll-time and goal asks used to repeat those) */
        var known = drip.done
        if !about.tiles.isEmpty || about.on.values.contains(true) { known.append("hobbies") }
        if !(about.scrollWhen ?? []).isEmpty { known.append("scroll") }
        if about.why != nil || about.answeredQs.contains(where: { $0.hasPrefix("g-") }) { known.append("goal") }
        return FirstWeek.askFor(day: drip.day, done: known, askedOn: drip.askedOn, slot: slot,
                         morning: FirstWeek.isMorning(nowMins))
    }
    var planAsk: Ask? { hasPro ? slotAsk("plan") : nil }
    var checkinAsk: Ask? { hasPro ? slotAsk("checkin") : nil }
    var homeAsk: Ask? { slotAsk("home") ?? (hasPro ? nil : slotAsk("plan") ?? slotAsk("checkin")) }

    // MARK: the plan check + per-app state

    var check: PlanCheck {
        /* real Screen Time: only real caps count (an app with no limit isn't
           given a guessed number of minutes) */
        Limits.planCheck(appSettings: appSettings, tracked: tracked,
                         typicalFor: realScreenTime ? { _ in 0 } : typicalFor, goalMins: goalMins)
    }

    func settingOf(_ app: String) -> AppSetting { Limits.settingFor(appSettings, app) }

    func totalOpensFor(_ app: String) -> Double {
        Limits.opensTotalFor(setting: settingOf(app), app: app, day: dayForOpens(app), borrow: borrow, dateKey: dateKey)
    }

    /// Habit bonus opens are ONE shared pool for all blocked apps (a claimed
    /// "+1 open" is 15 min total, not 15 min on every app: RILO_RULES §9).
    /// Each app sees the bonus it already used plus what's left in the pool.
    func dayForOpens(_ app: String) -> DayState {
        guard day.bonusOpens > 0 else { return day }
        var mine = day
        mine.bonusOpens = min(day.bonusOpens, (day.bonusUsed[app] ?? 0) + bonusOpensLeft)
        return mine
    }

    /// bonus opens nobody has used yet today (shared by every blocked app)
    var bonusOpensLeft: Double {
        max(0, day.bonusOpens - day.bonusUsed.values.reduce(0, +))
    }

    /// this app's own opens left, WITHOUT the shared pool (so totals across
    /// apps add the pool once: sum of these + bonusOpensLeft)
    func ownAvailOf(_ app: String) -> Double {
        var own = day
        own.bonusOpens = day.bonusUsed[app] ?? 0
        return Limits.opensAvailFor(setting: settingOf(app), app: app, day: own, borrow: borrow, dateKey: dateKey)
    }

    /// opens left on all these apps together, the pool counted once
    func opensLeftTogether(_ apps: [String]) -> Double {
        let limited = apps.filter { settingOf($0).mode == .limited }
        guard !limited.isEmpty else { return 0 }
        return limited.reduce(0.0) { $0 + ownAvailOf($1) } + bonusOpensLeft
    }

    func opensUsedFor(_ app: String) -> Double { Limits.opensUsedFor(app, day) }

    func lockOf(_ app: String) -> LockInfo {
        let lock = Limits.lockFor(app: app, appSettings: appSettings, day: dayForOpens(app), borrow: borrow, dateKey: dateKey,
                                  strictOn: strict.on, schedule: schedule)
        /* HABITS FIRST: every blocked app waits for today's habits. Normal
           mode: a pass skips them (15s breathing, a short session). Strict:
           no skipping, the habits are the only way in. */
        if !lock.locked && habitsLocked && lock.setting.mode != .always && lock.setting.mode != .blocked {
            return LockInfo(locked: true, kind: "habits", setting: lock.setting, passable: !strict.on)
        }
        /* the daily-limit rule: the picked apps' total ran out today */
        if !lock.locked && dailyLimitHit && lock.setting.mode != .always {
            return LockInfo(locked: true, kind: "dailylimit", setting: lock.setting, passable: true)
        }
        return lock
    }

    func availOf(_ app: String) -> Double {
        Limits.opensAvailFor(setting: settingOf(app), app: app, day: dayForOpens(app), borrow: borrow, dateKey: dateKey)
    }

    func borrowableFor(_ app: String) -> Bool {
        Limits.canBorrow(setting: settingOf(app), app: app, day: dayForOpens(app), borrow: borrow, dateKey: dateKey,
                         strictOn: strict.on, passesLeft: passesLeft)
    }

    // MARK: the weekly step-down

    var stepApp: String? {
        if !step.app.isEmpty && tracked.contains(step.app) { return step.app }
        /* real Screen Time: the app they really open most, not a guessed share */
        return Limits.stepDownTargetFor(appSettings: appSettings, tracked: tracked,
                                        shareFor: realScreenTime ? { Double(self.opensTakenToday($0)) } : shareFor)
    }
    var stepProposal: StepDown? { stepApp.flatMap { Limits.stepDownFor(settingOf($0)) } }
    var stepFinished: Bool { step.done || Limits.stepDownDone(check: check, history: history) }

    /// a day ahead of the new week, a preview; at the turn, the offer
    var stepPhase: String? {
        if !FeatureFlags.STEP_DOWN || stepFinished || stepProposal == nil { return nil }
        if step.status == "offered" && step.week == program.week { return "offered" }
        return program.daysDone >= 6 ? "preview" : nil
    }

    var stepSwappable: [String] {
        Array(tracked.filter { $0 != stepApp }.filter {
            let m = settingOf($0).mode
            return m == .limited || m == .free
        }.prefix(6))
    }

    /// Home's strict-mode suggestion
    var suggestStrict: Bool {
        !strict.on && strict.suggestedOn != dateKey && Plan.shouldSuggestStrict(history, leanDays: leanDays)
    }

    // MARK: sessions

    /// never default to an app they aren't tracking
    var currentApp: String {
        if let a = session.app, tracked.contains(a) { return a }
        return tracked.first ?? "the feed"
    }

    /// "4th time today"
    var openCount: Int { opens.date == dateKey ? (opens.counts[currentApp] ?? 0) : 0 }

    /// a recent session on this app that a reopen would carry on
    /// Every unlock is a NEW session (the final opens rules): never carry
    /// on an earlier one's leftover minutes or what it already cost. A
    /// relock at or before half the per-open time costs ½, after half 1,
    /// and one session never costs more than 1.
    func continuationFor(_ app: String) -> LastSession? { nil }

    /// WhyOpen's opensLeft: carrying on a recent session gets back what it cost
    var whyOpenOpensLeft: Double { availOf(currentApp) + (continuationFor(currentApp)?.charged ?? 0) }

    /// Intercept's goalLeft
    var goalLeft: Double { max(0, JS.round(Double(appsGoalMins) - usedTotalToday)) }

    /// Creator Mode stats for today
    var creatorTodayMinutes: Double { creator.date == dateKey ? creator.todayMinutes : 0 }

    // MARK: which overlays show (App.jsx's render, after the screens)

    /// Rilo knocking only makes sense while the shield is up
    var showBanner: Bool { banner && screen == .shield }
    var showTour: Bool { !introTourDone && !handoff && Screen.tourScreens.contains(screen) }
    /// the web renders Results on its own, with no demo panel
    /// paywall vs upgrade: where "next" goes
    var paywallNext: Screen { screen == .paywall ? .home : (cameFrom ?? .home) }
}

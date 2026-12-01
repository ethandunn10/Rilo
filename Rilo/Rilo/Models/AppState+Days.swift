import Foundation

/// Ending a day or a week, the demo's time travel, the first week of
/// questions, and starting over (App.jsx).
extension AppState {
    // MARK: ending a day — the only place day XP is handed out

    /// How the day being closed (`day`) went, in its plan's own terms
    /// (RILO_RULES §7). `used` is always the real minutes on the blocked
    /// apps (time back and the share card read it); `goal` is that plan's
    /// day in minutes; `hit` is judged the plan's way:
    ///   daily      minutes on the blocked apps vs the limit (+ the habit
    ///              bonus earned THAT day)
    ///   opens      opens used vs the opens they had (the habit bonus is
    ///              one shared pool, counted once)
    ///   blocktime  nothing to go over: Rilo doesn't record which unlocks
    ///              fell inside a locked window, so a block time day is
    ///              always a good day
    func dayScore(forceOver: Bool = false) -> (used: Double, goal: Double, hit: Bool, under: Double) {
        let used = usedOn(day.date)
        switch planRule.kind {
        case "daily":
            /* the limit counts the BLOCKED apps only (never always-allowed
               ones): what Rilo timed on them, or iOS's count of them */
            let timedBlocked = day.used.reduce(0.0) { n, kv in onPool(kv.key) ? n + kv.value : n }
            let used = max(timedBlocked, realScreenTime ? (RiloShared.blockedMins(on: day.date) ?? 0) : 0)
            let bonus = habits.day.date == day.date ? habits.day.bonusMins : 0
            let goal = Double(planRule.dailyMins + bonus)
            if forceOver { return (goal + 45, goal, false, 0) }
            return (used, goal, used <= goal, max(0, goal - used))
        case "blocktime":
            /* a pass past a lock isn't a kept day */
            return (used, Double(appsGoalMins), !forceOver && day.passes == 0, 0)
        default:
            let apps = tracked.filter { settingOf($0).mode == .limited }
            var noBonus = day
            noBonus.bonusOpens = 0
            /* as of the day being closed (its borrow IOU, not today's) */
            let own = apps.reduce(0.0) {
                $0 + Limits.opensTotalFor(setting: settingOf($1), app: $1, day: noBonus, borrow: borrow, dateKey: day.date)
            }
            let total = own + max(0, day.bonusOpens)
            let opensUsed = apps.reduce(0.0) { $0 + opensUsedFor($1) }
            let goal = total * Double(StartPlan.SESSION_MINS)
            let hit = !forceOver && opensUsed <= total
            return (used, goal, hit, hit ? max(0, total - opensUsed) * Double(StartPlan.SESSION_MINS) : 0)
        }
    }

    func endDay(forceOver: Bool = false) {
        let score = dayScore(forceOver: forceOver)
        let goal = score.goal
        let used = score.used
        let res = Plan.dayXp(hit: score.hit, underMins: score.under, streak: streak)
        let finished = stepFinished

        var gained = res.xp
        let over = !res.hit

        /* did they lean on the ways out today? that's the strict-mode signal */
        let leaned = day.passes > 0 || day.borrowed != nil
        if leaned { leanDays += 1 }

        /* a week is 7 days; more than 2 bad days and it runs again */
        let daysDone = program.daysDone + 1
        let daysOver = program.daysOver + (over ? 1 : 0)
        var nextProgram = program
        nextProgram.daysDone = daysDone
        nextProgram.daysOver = daysOver
        var repeated = false

        if daysDone >= 7 {
            if daysOver > 2 {
                repeated = true
                nextProgram = program
                nextProgram.daysDone = 0
                nextProgram.daysOver = 0
                track("week", "repeated")
            } else {
                gained += Plan.WEEK_BONUS
                nextProgram = program
                nextProgram.week = program.week + 1
                nextProgram.daysDone = 0
                nextProgram.daysOver = 0
                track("week", "cleared")
            }
            /* either way a new week means a new step-down */
            offerStepDown(nextProgram.week, finished: finished)
            leanDays = 0
            /* once the plan fits and they're living in it, stop tightening */
            /* (only with the step-down, and only the once: it used to pay
               500 every week once step.done was saved) */
            if finished && FeatureFlags.STEP_DOWN && !step.done && !repeated {
                gained += Plan.PLAN_BONUS
                step.done = true
                step.status = "idle"
            }
        }

        track("day", res.hit ? "goal hit" : "went over")

        streak = res.streak
        program = nextProgram
        history = (history + [HistoryDay(date: day.date, used: used, goal: goal, hit: res.hit)]).suffixJS(30)
        awardXp(gained)

        /* fresh day: opens and the pass reset, unused opens don't carry */
        startFreshDay()
        /* a day going by moves the first week's questions along */
        drip = FirstWeek.dripToDay(drip, drip.day + 1)

        dayResult = DayResult(used: used, goal: goal, hit: res.hit, xp: gained, streak: res.streak,
                              under: score.under, repeated: repeated)
        goToSoon(.daysummary)
    }

    // MARK: this week (Progress ▸ "this week", the share card)

    /// This calendar week, sunday → saturday, by real dates: today sits on
    /// its own weekday. Each day is looked up in `history` by its date
    /// (never "the last N entries"), so a skipped day or a day before they
    /// started Rilo has no entry and stays blank.
    static func weekSlots(history: [HistoryDay], today: Date = Date()) -> [WeekSlot] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let start = cal.startOfDay(for: today)
        /* weekday 1 = sunday */
        let back = cal.component(.weekday, from: start) - 1
        let sunday = cal.date(byAdding: .day, value: -back, to: start) ?? start
        let todayKey = JS.isoDay(start)
        let firstKey = history.map(\.date).min()
        return (0..<7).map { i -> WeekSlot in
            let date = cal.date(byAdding: .day, value: i, to: sunday) ?? sunday
            let key = JS.isoDay(date)
            let isToday = key == todayKey
            /* "YYYY-MM-DD" keys sort like dates */
            let future = key > todayKey
            let log: HistoryDay? = isToday || future ? nil : history.last(where: { $0.date == key })
            let beforeStart = !isToday && !future && (firstKey.map { key < $0 } ?? true)
            return WeekSlot(index: i, key: key, log: log, isToday: isToday, future: future, beforeStart: beforeStart)
        }
    }

    var thisWeek: [WeekSlot] { Self.weekSlots(history: history) }

    /// finished days this calendar week that kept the plan
    var weekDaysHit: Int { thisWeek.filter { $0.log?.hit == true }.count }
    /// finished days this week (so "2 of 3", never "2 of 7" on a tuesday)
    var weekDaysDone: Int { thisWeek.filter { $0.log != nil }.count }

    /// Seven clean days in one tap, so a tester can see a week clear.
    func runWeek() {
        let goal = Double(appsGoalMins)
        let finished = stepFinished
        var st = streak
        var gained = 0
        var days: [HistoryDay] = []
        let under = max(0, goal - 20)

        for i in 0..<7 {
            let res = Plan.dayXp(used: under, goal: goal, streak: st)
            st = res.streak
            gained += res.xp
            /* the 7 days before today, each on its own real date (the week
               card looks days up by date) */
            let date = Calendar.current.date(byAdding: .day, value: i - 7, to: Date()) ?? Date()
            days.append(HistoryDay(date: JS.isoDay(date), used: under, goal: goal, hit: true))
        }
        gained += Plan.WEEK_BONUS
        let nextWeek = program.week + 1

        track("week", "cleared")
        streak = st
        history = (history + days).suffixJS(30)
        var p = program
        p.week = nextWeek; p.daysDone = 0; p.daysOver = 0
        program = p
        leanDays = 0
        awardXp(gained)
        startFreshDay()
        /* a cleared week puts them past the first week of questions */
        drip = FirstWeek.dripToDay(drip, drip.day + 7)
        offerStepDown(nextWeek, finished: finished)

        dayResult = DayResult(used: under, goal: goal, hit: true, xp: gained, streak: st, under: 20, repeated: false)
        goToSoon(.daysummary)
    }

    // MARK: time travel (demo)

    /// Fresh day: opens and the pass reset, the borrow IOU comes due, and
    /// every shield goes back up.
    func startFreshDay() {
        day = Storage.freshDay(dateKey)
        /* yesterday's toasts don't follow them into today */
        savedNote = nil
        overNote = ""
        if opens.date != dateKey { opens = OpenCounts(date: dateKey) }
        collectBorrow()
        screenTimeService.dayRolledOver(to: dateKey)
    }

    /// The borrow IOU is the only thing that crosses midnight.
    func collectBorrow() {
        if borrow.app.isEmpty { return }
        if borrow.date == dateKey { borrow = BorrowIOU() } else { borrow.date = dateKey }
    }

    func skipToMidnight() {
        startFreshDay()
        track("demo", "skipped to midnight")
    }

    /// Land everything that was waiting out its 24 hours.
    func skip24h() {
        pending.forEach(applyPending)
        pending = []
        if strict.on && strict.endingAt != nil {
            strict.on = false
            strict.endingAt = nil
        }
        if step.skipAt != nil {
            step.skipAt = nil
            step.status = "skipped"
        }
        track("demo", "skipped 24 hours")
    }

    // MARK: the first week of questions

    /// Waved off. Marked asked so he drops it for good.
    func skipAsk(_ id: String) {
        drip = FirstWeek.markAsked(drip, id)
        track("firstweek", "\(id) · not now")
    }

    /// Answered. Each one writes to wherever that setting already lived.
    func answerAsk(_ id: String, _ values: [String] = []) {
        if id == "school" {
            /* through setSchool, so strict mode's rules apply here too */
            let w = FirstWeek.windowOf(values.first)
            var next = school
            next.on = true
            next.from = w.from
            next.to = w.to
            _ = setSchool(next)
        }
        if id == "scroll" { about.scrollWhen = values }
        /* into what rilo knows (shown, editable, used for ideas) */
        if id == "hobbies" { for v in values { addAbout(v, goal: false) } }
        if id == "goal" { for v in values { addAbout(v, goal: true) } }
        drip = FirstWeek.markAsked(drip, id)
        track("firstweek", "\(id) · \(values.isEmpty ? "answered" : values.joined(separator: ", "))")
    }

    /// The calendar question is the only one with somewhere to go.
    func ctaAsk(_ id: String) {
        drip = FirstWeek.markAsked(drip, id)
        track("firstweek", "\(id) · opened")
        if id == "calendar" { go(.calendar) }
    }

    /// DEMO ONLY: jump to one day of the first week and land where it shows.
    /// Does nothing outside DEBUG (DemoSeed's `-askday`, which only reads
    /// launch arguments in DEBUG, is the one caller).
    func demoAskDay(_ n: Int) {
        #if DEBUG
        let row = FirstWeek.ASKS.first { $0.day == n }
        drip = Drip(day: n, done: drip.done.filter { $0 != row?.id }, askedOn: 0)
        guard let row else { return }
        track("demo", "first week · day \(n)")
        if row.morningOnly { demoClock = "08:00" }
        if row.slot == "checkin" { go(.nightcheckin) } else { go(.plan) }
        #endif
    }

    // MARK: delete account

    /// You ▸ account ▸ delete account (App Store rule 5.1.1(v)). Rilo has no
    /// server account: everything lives on this phone, in UserDefaults. So
    /// this wipes the app's whole UserDefaults (saved state, what he
    /// remembers, check-ins, the tester counts, the mic flag, any key added
    /// later), then startOver() resets what's in memory, cancels his
    /// reminders and goes back to Welcome. An Apple subscription isn't
    /// touched: Apple bills it, so only the user can cancel it.
    func deleteAccount() {
        if let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
        /* and the App Group Rilo shares with its extensions: the picked
           apps (Screen Time selection), learned app names, today's usage */
        AppGroup.defaults.removePersistentDomain(forName: AppGroup.id)
        startOver()
        /* no plan any more: every shield comes down */
        syncScreenTime(force: true)
    }

    // MARK: start over

    /// Everything back to a brand-new account: every saved field, the
    /// onboarding answers, the tour, and Rilo's reminders.
    func startOver() {
        Storage.clearState()
        Diary.clear()
        UserDefaults.standard.removeObject(forKey: Self.SCHEDULE_WAIT)
        RiloNotifications.shared.cancelAll()
        restore(Storage.DEFAULT_STATE)
        opens = OpenCounts(date: dateKey)
        day = Storage.freshDay(dateKey)
        /* the in-memory bits too */
        pendingSkin = nil
        riloWhy = [:]
        riloLead = []
        introTourDone = false
        rather = []
        numberBeat = 0
        planRule = PlanRule()
        planItems = []
        habits = Habits()
        habitOpen = nil
        habitsJustUnlocked = false
        remindersToday = []
        UserDefaults.standard.removeObject(forKey: AppState.REMINDERS_ON)
        /* what Rilo learned about them goes too */
        SuggestFeedback.clearAll()
        UserDefaults.standard.removeObject(forKey: "rilo.dailyQ")
        loosenAsk = nil
        handoff = false
        promise = nil
        overNote = ""
        session = Session()
        cameFrom = nil
        banner = false
        savedNote = nil
        dayResult = nil
        /* straight back to Welcome, no slide — it's a new tester */
        /* (what gets saved next is just the default state, on Welcome) */
        jump(to: .welcome)
    }
}

/// One day of this calendar week (AppState.weekSlots), sunday = index 0.
nonisolated struct WeekSlot: Equatable, Sendable {
    /// 0 = sunday ... 6 = saturday
    var index: Int
    /// "YYYY-MM-DD"
    var key: String
    /// that day's result, once it ended (nil: today, a day to come, a
    /// skipped day, or a day before they started)
    var log: HistoryDay?
    var isToday: Bool
    var future: Bool
    /// before their first day with Rilo ("not there yet")
    var beforeStart: Bool

    static let LABELS = ["s", "m", "t", "w", "t", "f", "s"]
    static let NAMES = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
}

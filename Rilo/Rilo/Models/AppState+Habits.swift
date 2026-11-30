import Foundation

/// Habits First (Models/Habits.swift): the daily lock, the timers, and
/// what finishing one earns.
extension AppState {
    // MARK: today

    /// today's progress (a new day starts empty: everything locks again)
    var habitDay: HabitDay { habits.day.date == dateKey ? habits.day : HabitDay(date: dateKey) }

    /// the switch is on and there's at least one habit
    var habitsActive: Bool { habits.on && !habits.list.isEmpty }

    func habitDone(_ id: String) -> Bool { habitDay.done.contains(id) }

    var habitsDoneCount: Int { habits.list.filter { habitDone($0.id) }.count }

    /// today's habits not done yet, in their order
    var habitsLeft: [Habit] { habits.list.filter { !habitDone($0.id) } }

    /// every blocked app stays locked until these are done
    var habitsLocked: Bool { habitsActive && !habitsLeft.isEmpty }

    /// "1 of 2 done"
    var habitsProgressText: String { "\(habitsDoneCount) of \(habits.list.count) done" }

    /// minutes earned today on the total time plan (gone at midnight)
    var habitBonusToday: Int { habitDay.bonusMins }

    /// the daily limit today: their number plus today's earned minutes
    var dailyLimitToday: Int {
        planRule.dailyMins + (planRule.kind == "daily" ? habitBonusToday : 0)
    }

    /// the card's reward line on THIS plan ("earns +1 open", "" on block time)
    func habitRewardLine(_ h: Habit) -> String { Habits.rewardLine(h, plan: planRule.kind) }

    /// "read my bible, 20 min, then you're in" (the shield / check-in line)
    var habitsLeftLine: String {
        let left = habitsLeft
        guard let first = left.first else { return "" }
        if left.count == 1 { return "\(Habits.label(first)), then you're in." }
        return left.map(Habits.label).joined(separator: " + ") + ", then you're in."
    }

    // MARK: the timer

    func habit(_ id: String?) -> Habit? { habits.list.first { $0.id == id } }

    func habitRunning(_ id: String) -> Bool { habitDay.startedAt[id] != nil }

    /// seconds done so far (keeps counting while Rilo is closed)
    func habitElapsed(_ id: String, now: Double = JS.nowMs) -> Double {
        let d = habitDay
        let running = d.startedAt[id].map { max(0, (now - $0) / 1000) } ?? 0
        return (d.banked[id] ?? 0) + running
    }

    /// seconds left on its timer
    func habitRemaining(_ id: String, now: Double = JS.nowMs) -> Double {
        guard let h = habit(id) else { return 0 }
        return max(0, Double(h.mins * 60) - habitElapsed(id, now: now))
    }

    /// the timer ran out: "i'm done" turns on
    func habitReady(_ id: String, now: Double = JS.nowMs) -> Bool {
        habit(id) != nil && habitRemaining(id, now: now) <= 0
    }

    private func editHabitDay(_ change: (inout HabitDay) -> Void) {
        var d = habitDay
        change(&d)
        habits.day = d
    }

    /// Home's habit card / the shield's "start": the timer screen
    func openHabit(_ id: String) {
        guard habit(id) != nil else { return }
        habitOpen = id
        go(.habittimer)
    }

    func startHabit(_ id: String, now: Double = JS.nowMs) {
        guard habit(id) != nil, !habitDone(id), !habitRunning(id) else { return }
        editHabitDay { $0.startedAt[id] = now }
        track("habits", "start \(habit(id)?.name ?? "")")
    }

    func pauseHabit(_ id: String, now: Double = JS.nowMs) {
        guard habitRunning(id) else { return }
        let total = habitElapsed(id, now: now)
        editHabitDay {
            $0.banked[id] = total
            $0.startedAt[id] = nil
        }
    }

    /// "i'm done": only when the timer has run out. Marks it done, gives xp
    /// and its reward; when it's the last one the apps unlock.
    /// Returns what it earned in the plan's unit (minutes, opens, or 0 on
    /// block time), nil if it couldn't finish.
    @discardableResult
    func finishHabit(_ id: String, now: Double = JS.nowMs) -> Double? {
        guard let h = habit(id), !habitDone(id), habitReady(id, now: now) else { return nil }
        return completeHabit(h)
    }

    /// done, however it was counted (Rilo's timer, or iOS counting the
    /// minutes in its app): the reward in the plan's own unit, capped
    @discardableResult
    func completeHabit(_ h: Habit) -> Double {
        guard !habitDone(h.id) else { return 0 }
        var earned: Double = 0
        switch planRule.kind {
        case "opens":
            earned = min(max(0, Habits.CAP_OPENS - habitDay.bonusOpens), h.rewardOpens)
        case "daily":
            earned = Double(min(max(0, Habits.CAP_MINS - habitDay.bonusMins), Habits.rewardMins(h)))
        default:
            earned = 0
        }
        let kind = planRule.kind
        editHabitDay {
            $0.done.append(h.id)
            $0.startedAt[h.id] = nil
            $0.banked[h.id] = Double(h.mins * 60)
            if kind == "opens" { $0.bonusOpens += earned }
            if kind == "daily" { $0.bonusMins += Int(earned) }
        }
        applyHabitBonus()
        awardXp(Habits.XP)
        track("habits", "done \(h.name) (+\(earned) \(kind))")
        if habitsLeft.isEmpty {
            habitsJustUnlocked = true
            track("habits", "all done: apps unlocked")
        }
        syncHabitWatch()
        syncScreenTime(force: true)
        return earned
    }

    /// Today's earned opens go on each blocked app (open limit only; total
    /// time adds its minutes through dailyLimitToday; block time: nothing).
    func applyHabitBonus() {
        var d = day
        d.bonusOpens = planRule.kind == "opens" ? habitDay.bonusOpens : 0
        if d != day { day = d }
    }

    /// what today's habits earned, in words ("+10 min of scrolling today")
    var habitBonusLine: String {
        switch planRule.kind {
        case "daily":
            let b = habitBonusToday
            return b > 0 ? "+\(b) min of scrolling today" : ""
        case "opens":
            let o = habitDay.bonusOpens
            return o > 0 ? "+\(Habits.half(o)) open\(o > 1 ? "s" : "") on each app today" : ""
        default: return ""
        }
    }

    // MARK: app time (iOS counts the minutes in the habit's app)

    /// counted by iOS: tracked by app time, the app picked, real Screen Time
    func habitCountedByApp(_ h: Habit) -> Bool {
        h.track == "app" && realScreenTime && RiloTokens.hasHabitApp(h.id)
    }

    /// What the monitor needs to finish habits with Rilo closed: today's
    /// habit ids, which are counted in an app, and what's done. iOS is told
    /// the apps + minutes to watch (only when that changes).
    func syncHabitWatch() {
        var w = RiloShared.habitWatch
        let sameDay = w.date == dateKey
        w.done = Array(Set(habitDay.done + (sameDay ? w.done : [])).filter { id in habits.list.contains { $0.id == id } })
        w.date = dateKey
        w.on = habitsActive
        w.ids = habits.list.map(\.id)
        let counted = habits.list.filter(habitCountedByApp)
        w.appIds = counted.map(\.id)
        if w != RiloShared.habitWatch { RiloShared.habitWatch = w }
        let watch = habitsActive ? counted.map { HabitAppWatch(id: $0.id, mins: $0.mins) } : []
        screenTimeService.watchHabits(watch)
    }

    /// Back in Rilo: habits iOS finished while it was closed get their
    /// reward and xp here (the monitor already unlocked the apps).
    func pullHabitsDoneByApp() {
        let w = RiloShared.habitWatch
        guard w.date == dateKey else { return }
        for id in w.done where !habitDone(id) {
            if let h = habit(id), h.track == "app" { completeHabit(h) }
        }
    }

    /// they picked the habit's app (Apple's picker): iOS starts counting
    func habitAppPicked(_ id: String) {
        track("habits", "app picked")
        syncHabitWatch()
    }

    // MARK: setting it up

    /// onboarding's habits step: their habits (habits first on), or nil
    /// for "not now"; then on as before (paywall / home)
    func habitsOnboardingDone(_ list: [Habit]?) {
        if let list {
            setHabits(list)
            if !habits.list.isEmpty { setHabitsOn(true) }
        }
        if FeatureFlags.PAYMENTS { go(.paywall) } else { finishOnboardingFree() }
    }

    /// the switch. Turning it on is tightening (always fine); turning it
    /// off is loosening, so strict mode says no.
    @discardableResult
    func setHabitsOn(_ on: Bool) -> Bool {
        if !on && strict.on && habits.on { track("habits", "off refused: strict"); return false }
        habits.on = on
        track("habits", on ? "on" : "off")
        syncHabitWatch()
        syncScreenTime(force: true)
        return true
    }

    /// their 1-3 habits (blank names dropped, lengths kept to the choices)
    func setHabits(_ list: [Habit]) {
        let clean = list.compactMap { h -> Habit? in
            let name = h.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !name.isEmpty else { return nil }
            let mins = Habits.LENGTHS.min { abs($0 - h.mins) < abs($1 - h.mins) } ?? 20
            var out = h
            out.name = String(name.prefix(40))
            out.mins = mins
            if !Habits.TRACKS.contains(out.track) { out.track = Habits.guessTrack(out.name) }
            /* not picked by them: Rilo's suggestion for the (snapped) minutes */
            if !out.rewardSet {
                out.rewardOpens = Habits.suggestedOpens(mins)
                out.rewardMins = Habits.suggestedMins(mins)
            }
            if !Habits.REWARD_OPENS.contains(out.rewardOpens) { out.rewardOpens = Habits.suggestedOpens(mins) }
            if !Habits.REWARD_MINS.contains(out.rewardMins) { out.rewardMins = Habits.suggestedMins(mins) }
            /* the minutes reward is never more than the habit itself */
            out.rewardMins = Habits.rewardMins(out)
            return out
        }
        habits.list = Array(clean.prefix(Habits.MAX))
        syncHabitWatch()
        syncScreenTime(force: true)
    }

    /// Rilo's ideas, specific (an action + a thing, and the minutes): from
    /// their tiles, details and why first ("shoot 100 shots · 20 min"),
    /// then a few simple ones ("read 1 chapter of your bible · 15 min")
    var habitSuggestions: [Habit] {
        var mine: [Habit] = []
        let a = about
        func d(_ tile: String) -> [String] { a.tiles.contains(tile) ? (a.details[tile] ?? []) : [] }
        let sports: [String: (String, Int)] = [
            "basketball": ("shoot 100 shots", 20), "soccer": ("do 100 touches and 30 wall passes", 20),
            "football": ("throw and catch 50 balls", 15), "baseball": ("take 100 dry swings", 15),
            "tennis": ("hit 100 balls against a wall", 15), "golf": ("putt 50 balls into a cup", 15),
        ]
        for s in d("sports") { if let x = sports[s] { mine.append(Habit(name: x.0, mins: x.1)) } }
        let music: [String: (String, Int)] = [
            "guitar": ("learn 8 bars of a song on guitar", 20), "piano": ("play scales and one song on piano", 20),
            "singing": ("sing scales and 2 songs", 15), "making beats": ("make one 8-bar loop", 30),
        ]
        for s in d("music") { if let x = music[s] { mine.append(Habit(name: x.0, mins: x.1)) } }
        let work: [String: (String, Int)] = [
            "gym": ("do 3 sets of 15 pushups and squats", 15), "running": ("run 1 mile", 15),
            "home workouts": ("do 50 pushups and 50 squats", 15),
        ]
        for s in d("workout") { if let x = work[s] { mine.append(Habit(name: x.0, mins: x.1)) } }
        if a.tiles.contains("reading") { mine.append(Habit(name: "read 20 pages of your book", mins: 20)) }
        if d("art").contains("drawing") || (a.tiles.contains("art") && d("art").isEmpty) {
            mine.append(Habit(name: "fill one sketchbook page", mins: 20))
        }
        if d("building").contains("coding") { mine.append(Habit(name: "code one small feature of your app", mins: 30)) }
        if a.whys.contains("better grades") { mine.append(Habit(name: "do the homework due soonest", mins: 30)) }
        let basics = [Habit(name: "read 1 chapter of your bible", mins: 15),
                      Habit(name: "read 20 pages of your book", mins: 20),
                      Habit(name: "do one duolingo lesson", mins: 10),
                      Habit(name: "walk around your neighborhood", mins: 20),
                      Habit(name: "stretch your legs and back", mins: 10)]
        var seen = Set<String>()
        return (mine + basics)
            .filter { seen.insert($0.name).inserted }
            .filter { s in !habits.list.contains { $0.name == s.name } }
            .prefix(5).map { $0 }
    }

    /// the general ones they can pick instead ("read · 20 min"), minus any
    /// they already have
    var habitGeneral: [Habit] {
        Habits.GENERAL.map { Habit(name: $0.0, mins: $0.1) }
            .filter { g in !habits.list.contains { $0.name == g.name } }
    }

    // MARK: the proof photo (stays on the phone)

    func saveHabitPhoto(_ id: String, data: Data) {
        guard let dir = Habits.photoDir else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "\(dateKey)-\(id).jpg"
        do {
            try data.write(to: dir.appendingPathComponent(name), options: .completeFileProtection)
            editHabitDay { $0.photos[id] = name }
        } catch {
            track("habits", "photo not saved")
        }
    }

    func habitHasPhoto(_ id: String) -> Bool { habitDay.photos[id] != nil }
}

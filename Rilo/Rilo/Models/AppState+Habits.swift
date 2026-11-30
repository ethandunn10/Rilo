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

    /// bonus minutes earned today (gone at midnight)
    var habitBonusToday: Int { habitDay.bonusMins }

    /// the daily limit today: their number plus today's bonus
    var dailyLimitToday: Int {
        planRule.dailyMins + (planRule.kind == "daily" ? habitBonusToday : 0)
    }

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
    /// and the bonus minutes; when it's the last one the apps unlock.
    /// Returns the bonus minutes it earned (nil if it couldn't finish).
    @discardableResult
    func finishHabit(_ id: String, now: Double = JS.nowMs) -> Int? {
        guard let h = habit(id), !habitDone(id), habitReady(id, now: now) else { return nil }
        let room = max(0, Habits.BONUS_CAP - habitDay.bonusMins)
        let bonus = min(room, Habits.bonusFor(h.mins))
        editHabitDay {
            $0.done.append(id)
            $0.startedAt[id] = nil
            $0.banked[id] = Double(h.mins * 60)
            $0.bonusMins += bonus
        }
        applyHabitBonus()
        awardXp(Habits.XP)
        track("habits", "done \(h.name) (+\(bonus) min)")
        if habitsLeft.isEmpty {
            habitsJustUnlocked = true
            track("habits", "all done: apps unlocked")
        }
        syncScreenTime(force: true)
        return bonus
    }

    /// The bonus on today's plan: daily limit → more minutes (dailyLimitToday);
    /// open limit → opens (15 min = 1, on each blocked app); block time →
    /// nothing (outside the windows unlocks are already unlimited).
    func applyHabitBonus() {
        var d = day
        d.bonusOpens = planRule.kind == "opens" ? Habits.opensFor(bonusMins: habitBonusToday) : 0
        if d != day { day = d }
    }

    /// what today's bonus did, in words ("+10 min on your daily limit")
    var habitBonusLine: String {
        let b = habitBonusToday
        guard b > 0 else { return "" }
        switch planRule.kind {
        case "daily": return "+\(b) min on your daily limit today"
        case "opens":
            let o = Habits.opensFor(bonusMins: b)
            let n = o == o.rounded() ? String(Int(o)) : (o < 1 ? "½" : "\(Int(o))½")
            return o > 0 ? "+\(n) open\(o > 1 ? "s" : "") on each app today" : "+\(b) min earned (15 min = 1 open)"
        default: return "+\(b) min earned (block time doesn't need it)"
        }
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
        syncScreenTime(force: true)
        return true
    }

    /// their 1-3 habits (blank names dropped, lengths kept to the choices)
    func setHabits(_ list: [Habit]) {
        let clean = list.compactMap { h -> Habit? in
            let name = h.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !name.isEmpty else { return nil }
            let mins = Habits.LENGTHS.min { abs($0 - h.mins) < abs($1 - h.mins) } ?? 20
            return Habit(id: h.id, name: String(name.prefix(40)), mins: mins)
        }
        habits.list = Array(clean.prefix(Habits.MAX))
        syncScreenTime(force: true)
    }

    /// Rilo's ideas: from what rilo knows about them first, then simple ones
    var habitSuggestions: [Habit] {
        let mine = AboutModel.hobbies(about).prefix(3).map { Habit(name: $0, mins: 20) }
        let basics = [Habit(name: "read", mins: 20), Habit(name: "go for a walk", mins: 20),
                      Habit(name: "homework", mins: 30), Habit(name: "stretch", mins: 10)]
        /* "read" next to "reading" is the same idea: keep the first */
        var seen: [String] = []
        return (mine + basics).filter { h in
            let n = h.name.lowercased()
            if seen.contains(where: { $0.hasPrefix(n) || n.hasPrefix($0) }) { return false }
            seen.append(n)
            return true
        }
            .filter { s in !habits.list.contains { $0.name == s.name } }
            .prefix(5).map { $0 }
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

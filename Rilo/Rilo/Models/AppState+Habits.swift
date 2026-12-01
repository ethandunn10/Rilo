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
    func habitRewardLine(_ h: Habit) -> String {
        /* strict mode on the opens plan: only whole opens can be used, so
           only 15+ min habits earn (+1 open); a ½ would be stuck */
        if strict.on && planRule.kind == "opens" { return strictOpens(h) > 0 ? "earns +1 open" : "" }
        return Habits.rewardLine(h, plan: planRule.kind)
    }

    /// strict mode's opens reward: +1 open for a 15+ min habit, else none
    func strictOpens(_ h: Habit) -> Double { h.mins >= 15 ? 1 : 0 }

    // MARK: claiming (finish → reward screen → "claim +10 min")

    /// finished, reward not claimed yet
    func habitToClaim(_ id: String) -> Bool { habitDay.toClaim.contains(id) && habitClaimValue(id) > 0 }

    /// what claiming it gives right now, in the plan's unit, after today's
    /// 45 min (3 opens) cap; 0 on block time or when the cap is used up
    func habitClaimValue(_ id: String) -> Double {
        guard let h = habit(id) else { return 0 }
        switch planRule.kind {
        case "opens":
            let r = strict.on ? strictOpens(h) : Habits.rewardOpens(h)
            /* (strict: whole opens only, so a ½ left under the cap is no use) */
            let room = Habits.CAP_OPENS - habitDay.bonusOpens
            return max(0, strict.on ? (room >= 1 ? min(1, r) : 0) : min(room, r))
        case "daily": return Double(max(0, min(Habits.CAP_MINS - habitDay.bonusMins, Habits.rewardMins(h))))
        default: return 0
        }
    }

    /// "+10 min", "+½ open" (what the claim button gives)
    func habitClaimText(_ id: String) -> String {
        let v = habitClaimValue(id)
        guard v > 0 else { return "" }
        return planRule.kind == "opens" ? Habits.opensText(v) : "+\(Int(v)) min"
    }

    /// the reward line in words: "+10 min of scrolling", "+1 bonus open, for any blocked app"
    func habitClaimWords(_ id: String) -> String {
        let t = habitClaimText(id)
        guard !t.isEmpty else { return "" }
        return planRule.kind == "opens" ? t.replacingOccurrences(of: " open", with: " bonus open") + ", for any blocked app" : t + " of scrolling"
    }

    /// "claim +10 min": today's limit (or each app's opens) goes up now.
    /// Returns what it added (0 if nothing to claim).
    @discardableResult
    func claimHabitReward(_ id: String) -> Double {
        guard habitDay.toClaim.contains(id) else { return 0 }
        let v = habitClaimValue(id)
        let kind = planRule.kind
        editHabitDay {
            $0.toClaim.removeAll { $0 == id }
            if kind == "opens" { $0.bonusOpens += v }
            if kind == "daily" { $0.bonusMins += Int(v) }
        }
        applyHabitBonus()
        track("habits", "claimed +\(v) \(kind)")
        syncScreenTime(force: true)
        return v
    }

    // MARK: leaving to scroll resets the timer

    /// A blocked app just opened (a normal unlock or an emergency pass):
    /// any timer habit that's going starts over, and Rilo says so.
    func resetHabitTimersForUnlock() {
        guard habitsActive else { return }
        let going = habits.list.filter { h in
            !habitDone(h.id) && !habitCountedByApp(h) && !habitReady(h.id)
                && (habitRunning(h.id) || habitElapsed(h.id) > 0)
        }
        guard !going.isEmpty else { return }
        editHabitDay { d in
            for h in going {
                d.startedAt[h.id] = nil
                d.banked[h.id] = nil
                if !d.resetIds.contains(h.id) { d.resetIds.append(h.id) }
            }
        }
        track("habits", "timer reset: left to scroll")
    }

    /// Habits done: are the blocked apps REALLY open now? Something else
    /// (bedtime, school, the daily limit, no opens left) may still lock
    /// them. nil = open; else why ("bedtime till 7:00am").
    var stillLockedAfterHabits: String? {
        guard let app = planApps.first(where: { settingOf($0).mode != .always }) else { return nil }
        let lock = lockOf(app)
        guard lock.locked, lock.kind != "habits" else { return nil }
        return homeStatus(app)
    }

    /// "you left to scroll, so practice piano starts over." (nil: nothing reset)
    var habitResetLine: String? {
        let names = habits.list.filter { habitDay.resetIds.contains($0.id) && !habitDone($0.id) }.map(\.name)
        guard !names.isEmpty else { return nil }
        return "you left to scroll, so \(names.joined(separator: " and ")) start\(names.count == 1 ? "s" : "") over."
    }

    func habitWasReset(_ id: String) -> Bool { habitDay.resetIds.contains(id) && !habitDone(id) }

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

    /// Home's row / the lock screen: open its timer and start it (one
    /// counted in its app just opens)
    func startHabitNow(_ id: String) {
        guard let h = habit(id), !habitDone(id) else { return }
        openHabit(id)
        /* the first time, Rilo asks to count it for them (the timer screen
           shows the question); then it's their pick */
        if habitNeedsConnectAsk(h) { return }
        if !habitCountedByApp(h) { startHabit(id) }
    }

    // MARK: "want rilo to count it?" (once per habit)

    private static func connectKey(_ id: String) -> String { "rilo.habitConnectAsked.\(id)" }

    /// The first start of a habit Rilo could check itself: an app habit
    /// (pick the app → iOS counts the real minutes) with real Screen Time,
    /// or a workout habit when Apple Health hasn't been asked yet (habits
    /// set up in onboarding: no ask there).
    func habitNeedsConnectAsk(_ h: Habit) -> Bool {
        guard !UserDefaults.standard.bool(forKey: Self.connectKey(h.id)), habitElapsed(h.id) == 0 else { return false }
        if h.track == "app" { return realScreenTime && !habitCountedByApp(h) }
        return h.track == "health" && !healthAsked && healthService.available
    }

    /// they answered (picked the app, or "use the timer")
    func habitConnectAnswered(_ id: String) {
        UserDefaults.standard.set(true, forKey: Self.connectKey(id))
        track("habits", "connect asked")
    }

    func startHabit(_ id: String, now: Double = JS.nowMs) {
        guard let h = habit(id), !habitDone(id), !habitRunning(id) else { return }
        habitRelockNote = nil
        /* real Screen Time: the shield may have started an open Rilo hasn't
           heard about yet; pick it up first so it's relocked too */
        showRunningShieldSession()
        /* one habit timer at a time: any other one pauses (keeps its time) */
        for other in habits.list where other.id != id && habitRunning(other.id) { pauseHabit(other.id, now: now) }
        /* a blocked app open right now (an open or an emergency pass) locks
           again: no doing a habit with tiktok still unlocked, and no time
           given back (RILO_RULES §9) */
        if let s = runningSession(now: now), let app = s.app {
            let used = max(0, min(s.cap, (now - s.startedAt) / 60_000))
            holdSessionScreen = true
            finishSession(app, minutesUsed: used, goHome: false, byRilo: true)
            holdSessionScreen = false
            habitRelockNote = "\(Apps.name(app)) is locked again while you \(h.name)."
            track("habits", "start relocked \(app)")
        }
        editHabitDay {
            $0.startedAt[id] = now
            $0.resetIds.removeAll { $0 == id }
        }
        track("habits", "start \(h.name)")
    }

    /// "start" or "continue": a habit that's already going (running or
    /// paused with time on it) always says continue (RILO_RULES §9)
    func habitStartWord(_ id: String) -> String {
        habitRunning(id) || habitElapsed(id) > 0 ? "continue" : "start"
    }

    func pauseHabit(_ id: String, now: Double = JS.nowMs) {
        guard habitRunning(id) else { return }
        habitRelockNote = nil
        let total = habitElapsed(id, now: now)
        editHabitDay {
            $0.banked[id] = total
            $0.startedAt[id] = nil
        }
    }

    /// "i'm done": only when the timer has run out. Marks it done, gives xp,
    /// and its reward waits to be claimed; when it's the last one the apps
    /// unlock. Returns what it can claim in the plan's unit (minutes, opens,
    /// or 0 on block time), nil if it couldn't finish.
    @discardableResult
    func finishHabit(_ id: String, now: Double = JS.nowMs) -> Double? {
        guard let h = habit(id), !habitDone(id), habitReady(id, now: now) else { return nil }
        return completeHabit(h)
    }

    /// done, however it was counted (Rilo's timer, or iOS counting the
    /// minutes in its app). The reward (plan's unit, capped) waits for
    /// "claim" (claimHabitReward); block time has none.
    @discardableResult
    func completeHabit(_ h: Habit) -> Double {
        guard !habitDone(h.id) else { return 0 }
        habitRelockNote = nil
        let kind = planRule.kind
        editHabitDay {
            $0.done.append(h.id)
            $0.startedAt[h.id] = nil
            $0.banked[h.id] = Double(h.mins * 60)
            $0.resetIds.removeAll { $0 == h.id }
            if kind == "opens" || kind == "daily" { $0.toClaim.append(h.id) }
        }
        let earned = habitClaimValue(h.id)
        awardXp(Habits.XP)
        track("habits", "done \(h.name) (+\(earned) \(kind) to claim)")
        if habitsLeft.isEmpty {
            habitsJustUnlocked = true
            track("habits", "all done: apps unlocked")
        }
        syncHabitWatch()
        syncScreenTime(force: true)
        logHabitDay()
        return earned
    }

    /// Today's earned opens: ONE pool every blocked app can use (open limit
    /// only, AppState.dayForOpens; total time adds its minutes through
    /// dailyLimitToday; block time: nothing).
    func applyHabitBonus() {
        var d = day
        d.bonusOpens = planRule.kind == "opens" ? habitDay.bonusOpens : 0
        if d != day { day = d }
    }

    /// what today's claimed rewards add, in words ("+10 min bonus today")
    var habitBonusLine: String {
        switch planRule.kind {
        case "daily":
            let b = habitBonusToday
            return b > 0 ? "+\(b) min bonus today" : ""
        case "opens":
            let o = habitDay.bonusOpens
            return o > 0 ? Habits.opensText(o).replacingOccurrences(of: " open", with: " bonus open") + " today, for any blocked app" : ""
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
            /* only a habit iOS really counts (an app picked, real Screen
               Time): never "done" from app time otherwise */
            if let h = habit(id), habitCountedByApp(h) { completeHabit(h) }
        }
    }

    /// they picked the habit's app (Apple's picker): iOS starts counting
    func habitAppPicked(_ id: String) {
        track("habits", "app picked")
        habitConnectAnswered(id)
        /* same ids + minutes as before, so force iOS to restart counting
           with the NEW app (watchHabits skips an unchanged list) */
        screenTimeService.watchHabits([])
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

    /// their 1-3 habits (blank names dropped, minutes kept to 5-180)
    /// Strict mode can only tighten: no habit can be deleted or made
    /// shorter, and the list can't be emptied. Adding habits or making them
    /// longer is fine.
    func habitsChangeAllowed(_ list: [Habit]) -> Bool {
        guard strict.on && habitsActive else { return true }
        /* every habit (done today or not) stays, never shorter; done ones
           count too, or they'd all be gone by tomorrow */
        return !list.isEmpty && habits.list.allSatisfy { old in
            /* same name and same tracking too: swapping real app time for
               the honor-system timer, or renaming it to something easy, is
               loosening */
            list.contains { $0.id == old.id && $0.mins >= old.mins && $0.track == old.track
                && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == old.name }
        }
    }

    @discardableResult
    func setHabits(_ list: [Habit]) -> Bool {
        guard habitsChangeAllowed(list) else {
            track("habits", "change refused: strict")
            return false
        }
        let clean = list.compactMap { h -> Habit? in
            let name = h.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !name.isEmpty else { return nil }
            let mins = min(Habits.MAX_MINS, max(Habits.MIN_MINS, h.mins))
            var out = h
            out.name = String(Habits.specific(name).prefix(40))
            out.mins = mins
            if !Habits.TRACKS.contains(out.track) { out.track = Habits.guessTrack(out.name) }
            /* not picked by them: Rilo's suggestion for the (snapped) minutes */
            if !out.rewardSet {
                out.rewardOpens = Habits.suggestedOpens(mins)
                out.rewardMins = Habits.suggestedMins(mins)
            }
            if !Habits.REWARD_OPENS.contains(out.rewardOpens) { out.rewardOpens = Habits.suggestedOpens(mins) }
            if !Habits.REWARD_MINS.contains(out.rewardMins) { out.rewardMins = Habits.suggestedMins(mins) }
            /* the reward is never more than the habit itself */
            out.rewardMins = Habits.rewardMins(out)
            out.rewardOpens = Habits.rewardOpens(out)
            return out
        }
        let oldWorkouts = Set(habits.list.filter { $0.track == "health" }.map(\.id))
        habits.list = Array(clean.prefix(Habits.MAX))
        syncHabitWatch()
        syncScreenTime(force: true)
        /* the first workout habit added after onboarding: ask Apple Health
           once (never in onboarding; "no" keeps the timer) */
        let added = habits.list.contains { $0.track == "health" && !oldWorkouts.contains($0.id) }
        if onboarded && added && !healthAsked {
            Task { await askHealth() }
        }
        return true
    }

    /// Up to 4 habit tiles, ONLY from the hobbies and goals they picked in
    /// onboarding ("basketball", "read", "homework"); a hobby they typed
    /// themselves is used as is (if it's 1-3 words). Nothing picked →
    /// none (just "+ add your own"). Never one they already have.
    var habitSuggestions: [Habit] { habitSuggestions(excluding: habits.list) }

    func habitSuggestions(excluding have: [Habit]) -> [Habit] {
        var out: [Habit] = []
        for w in AboutModel.hobbies(about) {
            if let x = Habits.FROM_HOBBY[w] { out.append(Habit(name: x.0, mins: x.1)) }
            else if !AboutModel.TILES.contains(where: { $0.id == w }) && OptionTiles.emoji(w) == nil,
                    (1...3).contains(w.split(separator: " ").count), w.count <= 24 {
                out.append(Habit(name: w.lowercased(), mins: 20))
            }
        }
        for g in AboutModel.goals(about) {
            if let x = Habits.FROM_GOAL[g] { out.append(Habit(name: x.0, mins: x.1)) }
        }
        /* a one-word hobby they typed gets made specific ("piano" → "practice piano") */
        out = out.map { h in var h = h; h.name = Habits.specific(h.name); return h }
        var seen = Set<String>()
        return out
            .filter { seen.insert($0.name).inserted }
            .filter { s in !have.contains { $0.name == s.name } }
            .prefix(4).map { $0 }
    }

    /// Normal mode, habits not done: they skipped them with a pass. Logged
    /// so the night check-in can bring it up.
    func logHabitSkip() {
        editHabitDay { $0.skips += 1 }
        track("habits", "skipped with a pass")
    }

    /// how many times they skipped today (the night check-in)
    var habitSkipsToday: Int { habitsActive ? habitDay.skips : 0 }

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

    // MARK: Apple Health (workout habits, read only, Ethan Dec 1)

    private static let HEALTH_ASKED = "rilo.healthAsked"

    /// the Apple Health sheet has been shown once (iOS never says if they
    /// said yes: a "no" just means no workouts come back, and the timer
    /// still works)
    var healthAsked: Bool { UserDefaults.standard.bool(forKey: Self.HEALTH_ASKED) }

    func habitVerified(_ id: String) -> Bool { habitDay.verified.contains(id) }

    /// the card's "how it's tracked" line: never claims more than is true
    func habitTrackLine(_ h: Habit) -> String {
        Habits.trackLine(h.track, counted: h.track == "health" ? healthAsked && healthService.available : habitCountedByApp(h))
    }

    /// once: the first workout habit added after onboarding, or "connect
    /// apple health" on a workout habit from onboarding
    func askHealth() async {
        guard !healthAsked, healthService.available else { return }
        track("habits", "apple health asked")
        /* "asked" only once iOS really showed it (else the button stays) */
        guard await healthService.requestWorkouts() else { return }
        UserDefaults.standard.set(true, forKey: Self.HEALTH_ASKED)
        await checkHealthHabits()
    }

    /// Workout habits not done yet: a workout today (not typed in by hand)
    /// at least as long as the habit checks it off, "verified ✓". One
    /// workout checks off one habit: every run matches today's workouts
    /// from scratch, the ones already verified first, so a workout used
    /// on an earlier open can't check off a second habit.
    func checkHealthHabits(now: Date = Date()) async {
        guard healthAsked, !healthChecking else { return }
        let all = habits.list.filter { $0.track == "health" }
        guard all.contains(where: { !habitDone($0.id) }) else { return }
        healthChecking = true
        defer { healthChecking = false }
        let from = Calendar.current.startOfDay(for: now)
        var left = await healthService.workoutMins(from: from, to: now).sorted()
        /* the shortest workout that's long enough for each habit, so a
           longer one is left for a longer habit */
        func take(_ h: Habit) -> Bool {
            guard let i = left.firstIndex(where: { $0 >= Double(h.mins) }) else { return false }
            left.remove(at: i)
            return true
        }
        for h in all.filter({ habitVerified($0.id) }).sorted(by: { $0.mins > $1.mins }) { _ = take(h) }
        for h in all.filter({ !habitDone($0.id) }).sorted(by: { $0.mins > $1.mins }) where take(h) {
            guard !habitDone(h.id) else { continue }
            editHabitDay { $0.verified.append(h.id) }
            completeHabit(h)
            track("habits", "verified by apple health")
        }
    }
}

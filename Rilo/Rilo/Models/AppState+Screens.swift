import Foundation

/// The small callbacks App.jsx writes inline where it renders each screen
/// and overlay, as named methods so the screens can call them.
extension AppState {
    // MARK: permission (Screen Time)

    func permissionAllow() {
        screenTime = true
        track("screentime", "allowed")
        go(.notifyask)
        /* Phase 8: the real Screen Time prompt (the demo just says yes) */
        requestScreenTimeAuth()
        /* notifications are asked on the next screen (NotifyAskView), with
           Rilo's reason, and only there */
    }

    /// Real Screen Time: permission comes BEFORE picking apps (Apple's picker
    /// only works once Screen Time is allowed). "allow" shows Apple's real
    /// prompt (AuthorizationCenter, `.individual`); a yes goes on to Apple's
    /// app picker. Returns false when iOS said no, so the screen can say so.
    func permissionAllowReal() async -> Bool {
        let answer = await screenTimeService.requestAuthorization()
        guard answer == .approved else {
            screenTime = false
            track("screentime", "denied by ios")
            return false
        }
        screenTime = true
        track("screentime", "allowed")
        /* next: notifications, with Rilo's reason (NotifyAskView) */
        go(.notifyask)
        return true
    }

    /// Real Screen Time: PickApps' button, once the apps are picked (the
    /// permission is already done, and notifications were asked right after
    /// it, NotifyAskView), then the hours question. No Shortcuts and no app
    /// matching in onboarding: those are optional, in You ▸ advanced.
    func pickAppsDoneReal() {
        /* back here mid-onboarding with different apps: the plan refits */
        if planRule.chosen { refitPlanToGoal() }
        go(.hours)
    }

    /// "about how many hours a day are you on your phone?" → the baseline
    /// for your number, your plan, the starting goal and the per-app split
    /// Real Screen Time: the goal THEY picked on GoalPickView (their real
    /// average is shown there by the RiloReport extension; Rilo can't read
    /// it, so nothing here is worked out from a guess). The "your number"
    /// and reality-check screens were built from the old hours guess; their
    /// real versions are on GoalPickView, so it goes on to "rather".
    func goalPicked(_ hours: Double) {
        setGoal(TimeGoal(now: time.now, goal: hours))
        track("goal", "picked \(GoalStepper.fmtHours(hours))")
        go(.connect)
    }

    /// "about how much screen time a day?": their own estimate (the top of
    /// the goal slider; Rilo suggests about half of it)
    func estimatePicked(_ hours: Double) {
        time = TimeGoal(now: hours, goal: time.goal)
        track("estimate", GoalStepper.fmtHours(hours))
        go(.lifemath)
    }

    /// "what your screen time adds up to" → the limit question
    func lifeMathDone() {
        go(.goalpick)
    }

    /// about you is done (tiles → follow-ups → why): the plan
    func aboutDone() {
        track("about", "\(Profile.pickedHobbies(about).count) hobbies, \(Profile.pickedGoals(about).count) goals")
        go(.yourplan)
    }

    func hoursAnswered(_ hours: Double) {
        time = TimeGoal(now: hours, goal: time.goal)
        track("hours", GoalStepper.fmtHours(hours))
        go(.crunching)
    }

    func permissionDeny() {
        screenTime = false
        track("screentime", "denied")
    }

    func permissionTriedAgain() {
        triedAgain = true
        track("screentime", "tried again")
    }

    func permissionSkip() {
        go(.hours)
    }

    func crunchingDone() {
        startFromApps(true)
        numberBeat = 0
        go(.yournumber)
    }

    // MARK: rather → your number → your plan

    /// "what would you rather spend it on?" continue: fold the picks into
    /// `about`, build the plan, then the plan (your number comes before it)
    func ratherContinue(_ next: Screen = .yourplan, extras: [String] = []) {
        about = Rather.applyRather(about, rather, extras)
        buildPlanFor(rather)
        track("rather", rather.isEmpty ? "nothing picked" : rather.joined(separator: ", "))
        go(next)
    }

    /// YourPlan's goal stepper: changing the goal refits the limits to it
    func yourPlanSetTime(_ next: TimeGoal) {
        time = next
        makeRiloPlan(goalOverride: Plan.hoursToMins(next.goal))
    }

    /// YourPlan's swaps ("tonight 7–8pm: gym instead of tiktok")
    var insteadSwaps: [InsteadSwap] { MockAI.insteadPlan(picks: rather, apps: watched) }

    // MARK: paywall / upgrade

    func paywallChoose(_ which: String) {
        let trial = which == "start free trial"
        track("paywall", which)
        planChoice = trial ? "trial" : "free"
        /* the trial button (after StoreKit says yes) is what makes someone
           Pro; "free" never takes away a subscription they already have */
        isPro = trial || ProStore.shared.entitled == true
    }

    /// back from onboarding's paywall goes to the habits step before it; from a locked
    /// feature it goes back where it came from
    func paywallBack() {
        if screen == .paywall { goTo(.habitsonboard, dir: .back) } else { goTo(cameFrom ?? .home, dir: .back) }
    }

    /// leaving the paywall forward: true = it's onboarding's paywall, so
    /// the next step is "ready to get your time back?" (Rilo's run-up and
    /// the tour come after its "let's go")
    func paywallLeaving() -> Bool { screen == .paywall }

    /// Paywall.jsx's button tap in one: onChoose(which), onNext, go(nextFor())
    func paywallDone(_ which: String) {
        paywallChoose(which)
        go(paywallLeaving() ? .ready : paywallNext)
    }

    // MARK: home

    func strictSuggestYes() {
        strict.suggestedOn = dateKey
        strictOn(days: 7, when: "all")
    }

    func strictSuggestNo() {
        strict.suggestedOn = dateKey
        strict.declined += 1
        track("strict", "not now")
    }

    func daySummaryDone() {
        dayResult = nil
        /* the summary is blank without its result, so the move home must
           not be dropped by a slide still running (a quick tap) */
        goToSoon(.home, dir: .back)
    }

    // MARK: whyopen / intercept / shield / reason screens

    func whyOpenFeeling(_ id: String) {
        track("checkin", id)
        go(id == "bored" ? .suggestion : .tired)
    }

    /// they took the alternative — that banks the time and the xp
    func whyOpenInstead(_ option: PushBackOption) {
        track("instead", "\(option.id): \(option.label)")
        saidNo()
        winXp(option.id == "break" ? 5 : 10)
        /* "just put it down": no task, so nothing more to show (the break
           screen offered to unlock): straight home */
        if option.id == "break" { go(.home, dir: .back) } else { go(.progress) }
    }

    func whyOpenNevermind() {
        track("checkin", "never mind")
        saidNo()
        go(.home, dir: .back)
    }

    func shieldTalk() { banner = true }

    func shieldClose() {
        banner = false
        go(.home, dir: .back)
    }

    func bannerTap() {
        banner = false
        goTo(.intercept)
    }

    func interceptReason(_ reason: String) {
        track("reason", reason)
        if reason == "never mind" { saidNo() }
    }

    func interceptLimitIt() {
        track("limits", "suggested a limit on \(currentApp)")
        go(.limits)
    }

    /// Suggestion: did a hobby instead
    func suggestionSaidNo() {
        saidNo()
        winXp(10)
        go(.progress)
    }

    /// Tired: put the phone down
    func tiredSaidNo() {
        saidNo()
        winXp(5)
        go(.progress)
    }

    // MARK: night check-in, calendar, creator

    func nightTimeSet(_ n: NightCheck) {
        night = n
        track("night", "check-in set for \(n.at)")
    }

    /// the You tab's version of the same setter
    func youSetNight(_ n: NightCheck) {
        night = n
        track("night", "check-in moved to \(n.at)")
    }

    func nightAskAnswer(_ text: String) {
        if let ask = checkinAsk { answerAsk(ask.id, [text]) }
    }

    func nightAskSkip() {
        if let ask = checkinAsk { skipAsk(ask.id) }
    }

    func nightCheckInDone(said: NightSaid, tasks: [NightTask]) {
        /* keep the time they chose — only the day's answers change */
        night.date = dateKey
        night.said = said
        night.tasks = tasks
        /* tomorrow's tasks go onto the Plan tab, dated tomorrow (no time:
           a to-do for the day, so they show up there tomorrow) */
        for t in tasks where !t.title.isEmpty {
            addPlanItem(PlanItem(title: t.title, start: "", date: Storage.tomorrow()))
        }
        track("night", "\(tasks.count) task(s) for tomorrow")
        go(.plan)
    }

    func nightCheckInSkip() {
        track("night", "not tonight")
        go(.home, dir: .back)
    }

    func calendarSet(_ next: CalendarLink) {
        calendar = next
        if !next.on { calendarEvents = [] }
        track("calendar", next.on ? "connected \(next.which)" : "disconnected")
    }

    func creatorUseNormalLimit(task: String, minutes: Double) {
        finishCreatorSession(task: task, minutes: minutes)
        openApp("instagram")
    }

    // MARK: you, pick rilo, level up

    func replayIntroTour() {
        introTourDone = false
        go(.home)
    }

    /// can this theme be picked now? its level reached (Themes: bamboo 10,
    /// sakura 25, sunset 50, snow 100), and Pro when payments are on.
    /// UNLOCK_ALL (DEBUG tester switch) opens everything.
    func themeOpen(_ id: String) -> Bool {
        let t = Themes.info(id)
        return Themes.levelOpen(id, level: level) && (t.tier == "free" || hasPro)
    }

    /// picks the theme only if it's open (a locked one never sticks)
    func setThemeTracked(_ id: String) {
        guard themeOpen(id) else { lockedTheme(id); return }
        theme = id
        track("theme", id)
    }

    /// a locked theme: below its level it just stays locked (the picker
    /// already says "level 10"); only a Pro lock goes to the paywall
    func lockedTheme(_ id: String) {
        track("locked", "theme \(id)")
        if Themes.levelOpen(id, level: level) && !hasPro { go(.upgrade) }
    }

    func demoXp(_ amount: Int = 500) {
        if awardXp(amount) { go(.levelup) }
    }

    func pickRiloPreview(_ look: String) { track("rilo", look) }
    func pickRiloLocked(_ look: String) { track("locked", look) }

    func levelUpWear() {
        if let s = pendingSkin { chosenRilo = s }
        pendingSkin = nil
        goTo(.home, dir: .back)
    }

    func levelUpLater() {
        pendingSkin = nil
        goTo(.home, dir: .back)
    }

    // MARK: overlays

    func loosenCancel() { loosenAsk = nil }

    func loosenConfirm(_ reason: String) {
        guard let ask = loosenAsk else { return }
        loosenAsk = nil
        applySetting(ask.app, ask.next)
        track("limit", "loosened \(ask.app) · \(reason)")
    }

    func handoffDone() { handoff = false }

    /// The old tour's "do you post?" question (the tour no longer asks it;
    /// FlowCheck still calls this). Creator Mode stays off unless they turn
    /// it on themselves in You: the safe default.
    /// It used to turn Creator Mode on. It never grants Pro:
    /// Pro only comes from a purchase (PurchaseService), so Creator Mode stays
    /// locked behind the paywall for free users.
    func tourCreatorAnswer(_ postsFrequently: Bool) {
        if postsFrequently {
            creatorModeOn = true
        } else if !hasPro {
            creatorModeOn = false
        }
    }

    func tourDone() { introTourDone = true }
}

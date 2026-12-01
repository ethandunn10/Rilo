import SwiftUI

/// The state + actions that live in app/src/App.jsx, one-to-one.
///
/// Every `useState` there is a property here (same name; `schedulePlan` is
/// the plan-tab schedule, saved as `schedule` like the web). Every action is
/// a method with the same logic, split across:
///   AppState+Derived   the values App.jsx works out on each render
///   AppState+Limits    changing limits, pending changes, step-down, strict, Rilo's plan
///   AppState+Sessions  opening apps, sessions, the pass, borrowing, xp, Creator Mode
///   AppState+Days      ending a day/week, time travel, the first-week asks, start over
///   AppState+Screens   the little callbacks App.jsx wires inline per screen + DemoPanel
///
/// Screens read and write it with `@Environment(AppState.self) var state`.
/// Saved to UserDefaults (Storage) whenever a saved field changes: everything
/// the web saves, plus where they are and the onboarding answers the web
/// kept in memory (Phase 7). Restored on launch (AppState+Saving).
@Observable @MainActor
final class AppState {
    // MARK: navigation (App.jsx `nav`)
    /// the screen showing (the web's last nav entry)
    private(set) var screen: Screen = .welcome { didSet { scheduleSave() } }
    /// how the last change of screen should animate
    private(set) var navDirection: NavDirection = .forward
    /// true while a slide is running; navigation is ignored then (like the web)
    private(set) var isSliding = false
    /// the same direction, readable by the screen transition at animation
    /// time (see RootView ScreenTransition)
    @ObservationIgnored let navBox = NavBox()

    // MARK: saved state (lib/storage DEFAULT_STATE)
    var name: String { didSet { scheduleSave() } }
    var about: About { didSet { scheduleSave() } }
    var apps: PickedApps { didSet { scheduleSave(); breakdownDepsChanged() } }
    var time: TimeGoal { didSet { scheduleSave(); breakdownDepsChanged() } }
    /// which price is selected on the paywall: 'year' | 'month'
    var plan: String { didSet { scheduleSave() } }
    var planChoice: String? { didSet { scheduleSave() } }
    var xp: Int { didSet { scheduleSave() } }
    /// high-water level — XP can drop, a level never does
    var level: Int { didSet { scheduleSave() } }
    var isPro: Bool {
        didSet {
            scheduleSave(); breakdownDepsChanged()
            if isPro && !oldValue && loaded { Haptics.success() }
        }
    }
    var chosenRilo: String { didSet { scheduleSave() } }
    var theme: String { didSet { scheduleSave() } }
    /// the theme on screen: theirs if their level has reached it, else
    /// grass (a theme picked before themes unlocked by level stays saved,
    /// and comes back when they reach its level; DEBUG -theme seeds win)
    var shownTheme: String {
        Themes.levelOpen(theme, level: level) || DemoSeed.arg("-theme") != nil ? theme : Themes.defaultId
    }
    var opens: OpenCounts { didSet { scheduleSave() } }
    var stats: Stats { didSet { scheduleSave() } }

    var appSettings: [String: AppSetting] { didSet { scheduleSave(); checkAutoPlan() } }
    /// 'rilo' | 'own'
    var limitMode: String { didSet { scheduleSave() } }
    var borrow: BorrowIOU { didSet { scheduleSave() } }
    var pending: [PendingChange] { didSet { scheduleSave() } }
    var step: StepState { didSet { scheduleSave() } }
    var focus: FocusBlock { didSet { scheduleSave() } }

    var screenTime: Bool? { didSet { scheduleSave(); breakdownDepsChanged() } }
    var triedAgain: Bool { didSet { scheduleSave() } }
    var breakdown: Breakdown? { didSet { scheduleSave(); checkAutoPlan() } }
    var program: Program { didSet { scheduleSave() } }
    var day: DayState { didSet { scheduleSave() } }
    var history: [HistoryDay] { didSet { scheduleSave() } }
    var streak: Int { didSet { scheduleSave() } }
    var leanDays: Int { didSet { scheduleSave() } }
    var strict: StrictState { didSet { scheduleSave() } }

    var checkins: [Checkin] { didSet { scheduleSave() } }
    var bedtime: Bedtime { didSet { scheduleSave() } }
    var school: School { didSet { scheduleSave() } }
    var buddies: Buddies { didSet { scheduleSave() } }
    /// today's schedule on the plan tab (saved as `schedule`)
    var schedulePlan: SchedulePlan { didSet { scheduleSave() } }
    var creator: CreatorStats { didSet { scheduleSave() } }
    var creatorModeOn: Bool { didSet { scheduleSave() } }
    var calendar: CalendarLink { didSet { scheduleSave() } }
    var night: NightCheck { didSet { scheduleSave() } }
    var drip: Drip { didSet { scheduleSave() } }
    /// DEMO ONLY: a fake clock ("HH:MM"), nil = the real one
    var demoClock: String? { didSet { scheduleSave() } }
    /// what Rilo remembers about them (AppState+Memory)
    var memory: [RiloMemory] { didSet { scheduleSave() } }

    // MARK: not saved
    /* saved since Phase 7 (the web kept these in memory) */
    /// a skin waiting to be celebrated, shown next time we head home
    var pendingSkin: String? = nil { didSet { scheduleSave() } }
    /// what Rilo said about his own plan, when he made it
    var riloWhy: [String: String] = [:] { didSet { scheduleSave() } }
    var riloLead: [String] = [] { didSet { scheduleSave() } }
    /// the Meet Rilo tour runs once
    var introTourDone = false { didSet { scheduleSave() } }
    /// a loosening change waiting on rilo's "are you sure"
    var loosenAsk: LoosenAsk? = nil
    /// the beat between finishing onboarding and the tour starting
    var handoff = false
    /// which beat of the YourNumber sequence they're on
    var numberBeat = 0 { didSet { scheduleSave() } }
    /// the plan screen's one blocking rule (AppState+Plan)
    var planRule = PlanRule() { didSet { scheduleSave() } }
    /// the Plan tab's own items (AppState+Today)
    var planItems: [PlanItem] = [] { didSet { scheduleSave() } }
    /// habits first (Models/Habits.swift), saved on its own key
    var habits: Habits = Habits.load() { didSet { if habits != oldValue { Habits.save(habits) } } }
    /// the habit the timer screen shows
    var habitOpen: String? = nil
    /// the last habit just got done: Home / the timer celebrate once
    var habitsJustUnlocked = false
    /// starting a habit relocked an app that was open ("instagram is locked
    /// again while you film a video."); the timer screen says it once
    var habitRelockNote: String? = nil
    /// today's reminders from the Reminders app (read-only, not saved)
    var remindersToday: [TodayItem] = []
    /// the reason they gave on the check-in, for this session
    var promise: Checkin? = nil
    /// "you said quick check on messages, and you used the whole open"
    var overNote = ""
    var session = Session()
    /// which screen opened the paywall, so it can hand them back
    var cameFrom: Screen? = nil
    /// the iOS notification Rilo sends from the shield
    var banner = false
    /// "you closed 7 min early" — shown on Home once
    var savedNote: SavedNote? = nil
    /// what they said they'd rather be doing (Rather ids)
    var rather: [String] = [] { didSet { scheduleSave() } }
    /// what the day summary shows
    var dayResult: DayResult? = nil
    /// ticks once a second while anything is pending, so countdowns move
    private(set) var tick = 0

    @ObservationIgnored private var saveQueued = false
    @ObservationIgnored private var loaded = false
    /// what the notifications were last scheduled for (AppState+Saving)
    @ObservationIgnored var lastNotifyKey: String? = nil
    /// the last check-in that was opened (AppState+CheckIn's de-dupe)
    @ObservationIgnored var lastCheckIn: (app: String, at: Double)? = nil
    /// where the unlock flow is (CheckInView draws this step), its reason,
    /// and the breathing's length and start (AppState+CheckIn)
    var unlockStep: UnlockStep = .unlock
    /// THE app this unlock is for: the one whose shield was just tapped
    /// (or tapped on Home). Never the running session's app: that one can
    /// be a different app (an Instagram open running while YouTube's shield
    /// is tapped), and Rilo rebuilds the session from iOS when it opens.
    var unlockApp: String = ""
    /// Home's "you're all set for <app>" banner (the app couldn't be opened directly)
    var openBanner: String? = nil
    @ObservationIgnored var openBannerAt: Double = 0
    /// when the step last changed: taps in the first moment after are
    /// ignored, so one quick double tap can't run through two steps
    @ObservationIgnored var unlockStepAt: Double = 0
    var unlockReason: CheckinReason? = nil
    /// this unlock is the emergency pass (a locked app: 60s breathing,
    /// PASS_MINUTES, no opens spent)
    var unlockIsPass = false
    /// this unlock started from the shield opening Rilo, so iOS shows the
    /// app's "◀ back" link in the top-left corner ("you're in" points at it)
    var unlockFromApp = false
    /// while the "you're in" screen shows, a new session doesn't switch to
    /// the timer screen
    @ObservationIgnored var holdSessionScreen = false
    /// the minutes the open that just started got
    var openMinutes = 0
    /// bumps when something saved outside the observed state changes
    /// (suggestion feedback, the daily question), so Home redraws
    var followUpTick = 0
    var breatheWait: Int = Limits.WAIT_NORMAL
    var breatheStartedAt: Double = 0
    /// the session (by its start) already charged (AppState+Sessions)
    @ObservationIgnored var finishedSessionAt: Double = 0
    @ObservationIgnored private var lastBreakdownKey: String? = nil
    @ObservationIgnored private var ticker: Task<Void, Never>? = nil
    /// Phase 8: the phone's Screen Time (demo or real, see ScreenTime.make)
    @ObservationIgnored let screenTimeService: any ScreenTimeService = ScreenTime.make()
    /// the phone's calendar (demo week or EventKit, see CalendarServices.make)
    @ObservationIgnored let calendarService: any CalendarService = CalendarServices.make()
    /// Apple Health, read only (workout habits). A var so checks can use a fake.
    @ObservationIgnored var healthService: any HealthService = HealthServices.make()
    /// one Apple Health check at a time (the sheet closing reopens Rilo)
    @ObservationIgnored var healthChecking = false
    /// Rilo's thinking: Apple's on-device model or the scripted one (RiloBrains.make)
    @ObservationIgnored let brain: any RiloBrain = RiloBrains.make()
    /// the next 7 days read from the real calendar (not saved; reloaded on
    /// launch and when the app comes back). Read through `calendarWeek`.
    var calendarEvents: [CalendarEvent] = []
    /// what the shields were last set to (AppState+ScreenTime)
    @ObservationIgnored var lastScreenTimeRules: ScreenTimeRules? = nil

    init(saved: SavedState = Storage.loadState()) {
        name = saved.name
        about = saved.about
        apps = saved.apps
        time = saved.time
        plan = saved.plan
        planChoice = saved.planChoice
        xp = saved.xp
        level = saved.level
        isPro = saved.isPro
        chosenRilo = saved.chosenRilo
        theme = saved.theme
        opens = saved.opens
        stats = saved.stats
        appSettings = saved.appSettings
        limitMode = saved.limitMode
        borrow = saved.borrow
        pending = saved.pending
        step = saved.step
        focus = saved.focus
        screenTime = saved.screenTime
        triedAgain = saved.triedAgain
        breakdown = saved.breakdown
        program = saved.program
        day = saved.day
        history = saved.history
        streak = saved.streak
        leanDays = saved.leanDays
        strict = saved.strict
        checkins = saved.checkins
        bedtime = saved.bedtime
        school = saved.school
        buddies = saved.buddies
        schedulePlan = saved.schedule
        creator = saved.creator
        creatorModeOn = saved.creatorModeOn
        calendar = saved.calendar
        night = saved.night
        drip = saved.drip
        /* the demo clock is a DEBUG tool: a Release build never restores it */
        #if DEBUG
        demoClock = saved.demoClock
        #endif
        memory = saved.memory
        /* Phase 7: the rest of what they did, and where they were */
        introTourDone = saved.introTourDone
        rather = saved.rather
        numberBeat = saved.numberBeat
        planRule = saved.planRule
        planItems = saved.planItems
        /* old hobby / goal chips → the round 8 tiles, once */
        if !about.migrated { about = AboutModel.migrate(about) }
        /* round 10: one store for what rilo knows */
        if !memory.isEmpty {
            var a = about
            for m in memory where !a.facts.contains(m.text) && !m.text.hasPrefix("into ") && !m.text.hasPrefix("goal: ") {
                a.facts.append(m.text)
            }
            about = a
            memory = []
        }
        riloWhy = saved.riloWhy
        riloLead = saved.riloLead
        pendingSkin = saved.pendingSkin
        screen = Self.restoredScreen(saved)
        loaded = true
        lastBreakdownKey = breakdownKey
        startTicker()
    }

    // MARK: saving (the web's saveState useEffect)

    var savedState: SavedState {
        SavedState(
            name: name, about: about, apps: apps, time: time, appSettings: appSettings,
            limitMode: limitMode, plan: plan, planChoice: planChoice, isPro: isPro, xp: xp,
            level: level, chosenRilo: chosenRilo, theme: theme, opens: opens, stats: stats,
            screenTime: screenTime, triedAgain: triedAgain, breakdown: breakdown, program: program,
            day: day, borrow: borrow, pending: pending, step: step, focus: focus, history: history,
            streak: streak, leanDays: leanDays, checkins: checkins, bedtime: bedtime, school: school,
            buddies: buddies, schedule: schedulePlan, creator: creator, creatorModeOn: creatorModeOn,
            introTourDone: introTourDone,
            calendar: calendar, night: night, demoClock: demoClock, drip: drip, strict: strict,
            screen: screen.rawValue, rather: rather, numberBeat: numberBeat,
            riloWhy: riloWhy, riloLead: riloLead, pendingSkin: pendingSkin, memory: memory, planRule: planRule, planItems: planItems)
    }

    private func scheduleSave() {
        guard loaded, !saveQueued else { return }
        saveQueued = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.saveQueued = false
            Storage.saveState(self.savedState)
            self.settingsChanged()
        }
    }

    /// Save right now (the app is going to the background).
    func saveNow() {
        guard loaded else { return }
        saveQueued = false
        Storage.saveState(savedState)
    }

    // MARK: navigation

    /// Move to a screen. Ignored when it's the one showing, or while a slide
    /// is still running (App.jsx goTo).
    func goTo(_ next: Screen, dir: NavDirection = .forward) {
        if screen == next { return }
        if isSliding { return }
        navDirection = dir
        navBox.direction = dir
        isSliding = true
        let curve = dir == .forward ? NavMotion.forwardEnter : NavMotion.backEnter
        withAnimation(.timingCurve(curve.x1, curve.y1, curve.x2, curve.y2, duration: curve.duration)) {
            screen = next
        }
        arrived(at: next)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(NavMotion.settleAfter))
            self?.isSliding = false
        }
        checkAutoPlan()
    }

    /// App.jsx go(): heading home with an unlock waiting shows the
    /// celebration first, and the paywall remembers where it was opened from.
    func go(_ next: Screen, dir: NavDirection = .forward) {
        /* payments off: the paywall never appears, from anywhere */
        if !FeatureFlags.PAYMENTS {
            if next == .upgrade { return }
            if next == .paywall { finishOnboardingFree(); return }
        }
        /* buddy mode isn't in v1 */
        if next == .buddies && !FeatureFlags.BUDDIES { return }
        if next == .upgrade { cameFrom = screen }
        goTo(next == .home && pendingSkin != nil ? .levelup : next, dir: dir)
    }

    /// goTo for moves the app makes after something already happened (a
    /// session ended, a day was scored, an app session began): if a slide
    /// is still running, wait for it instead of dropping the move. Dropping
    /// it would leave them on a screen whose job is done (e.g. App open
    /// after "close app" was tapped mid-slide, with nothing left to tap).
    /// Taps keep using goTo/go, which ignore a second tap mid-slide.
    func goToSoon(_ next: Screen, dir: NavDirection = .forward) {
        /* a new rilo waiting: home means the celebration first (go() does
           the same; this path used to skip it) */
        let next = next == .home && pendingSkin != nil ? .levelup : next
        if !isSliding { goTo(next, dir: dir); return }
        Task { @MainActor [weak self] in
            while self?.isSliding == true { try? await Task.sleep(for: .milliseconds(40)) }
            self?.goTo(next, dir: dir)
        }
    }

    /// go() with the same wait (the tour walking between tabs)
    func goSoon(_ next: Screen, dir: NavDirection = .forward) {
        if !isSliding { go(next, dir: dir); return }
        Task { @MainActor [weak self] in
            while self?.isSliding == true { try? await Task.sleep(for: .milliseconds(40)) }
            self?.go(next, dir: dir)
        }
    }

    /// Jump with no slide (start over, and the `-screen` launch argument).
    func jump(to next: Screen) {
        navDirection = .forward
        navBox.direction = .forward
        isSliding = false
        screen = next
        checkAutoPlan()
    }

    // MARK: the web's effects

    /// pickedKey, time.now, screenTime, isPro — the breakdown is rebuilt
    /// when any of these change, once Screen Time has been answered
    private var breakdownKey: String {
        "\(Plan.watchedFor(screenTimeService.pickedAppKeys ?? Apps.pickedApps(apps), hasPro).joined(separator: ","))|\(time.now)|\(String(describing: screenTime))|\(hasPro)"
    }

    private func breakdownDepsChanged() {
        guard loaded else { return }
        let key = breakdownKey
        if key == lastBreakdownKey { return }
        lastBreakdownKey = key
        guard screenTime != nil else { return }
        makeBreakdown()
    }

    /// The first time they reach the onboarding limits screen there's nothing
    /// set, so Rilo builds a plan rather than handing them an empty form.
    private func checkAutoPlan() {
        guard loaded, appSettings.isEmpty, breakdown != nil, !tracked.isEmpty,
              screen == .limitsonboard else { return }
        makeRiloPlan()
    }

    /// a pending change lands the moment its 24 hours are up
    private func startTicker() {
        ticker = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.tickOnce()
            }
        }
    }

    private func tickOnce() {
        let waiting = !pending.isEmpty || strict.endingAt != nil || strict.until != nil || step.skipAt != nil
            || !scheduleWait.isEmpty
        guard waiting else { return }
        let at = JS.nowMs
        tick += 1
        /* a strict bedtime / school change whose 24 h are up lands now, not
           only next time Rilo opens */
        if !scheduleWait.isEmpty { _ = landScheduleWait(now: at) }

        let due = pending.filter { $0.at <= at }
        if !due.isEmpty {
            due.forEach(applyPending)
            pending = pending.filter { $0.at > at }
        }
        if let end = strict.endingAt, end <= at {
            strict.on = false
            strict.endingAt = nil
        }
        /* the days they picked are up: strict ends by itself */
        if strict.on, let until = strict.until, until <= at {
            strict.on = false
            strict.until = nil
            track("strict", "ended: the days are up")
        }
        if let skip = step.skipAt, skip <= at {
            step.skipAt = nil
            step.status = "skipped"
        }
    }
}

import SwiftUI

/// The router: App.jsx `render()` — one line per screen — plus the overlays
/// it draws on top, under the same conditions.
struct RootView: View {
    @Environment(AppState.self) private var state

    /// the tabs the session bar shows on
    static let TABS: Set<Screen> = [.home, .plan, .progress, .you]
    @Environment(\.riloTheme) private var theme

    var body: some View {
        ZStack {
            /* always something behind the screens: while one slides out and
               the next pops in (both shrunk a little), the edges used to show
               the window's black for a moment */
            theme.skyGradient.ignoresSafeArea()

            screenView(state.screen)
                /* an open running: the session bar on every tab */
                .safeAreaInset(edge: .top, spacing: 0) {
                    if Self.TABS.contains(state.screen) { SessionBar() }
                }
                .id(state.screen)
                /* the incoming screen runs on goTo's curve (pop-in 0.36s /
                   rise-back 0.34s); the outgoing one always eases in over
                   0.3s, like the web's sink-out / drop-out */
                .transition(AsymmetricTransition(
                    insertion: ScreenTransition(nav: state.navBox),
                    removal: ScreenTransition(nav: state.navBox)
                        .animation(.easeIn(duration: NavMotion.exitDuration))))

            if state.showBanner { BannerOverlay().zIndex(40) }
            Color.clear.frame(width: 0, height: 0)
                .animation(.easeOut(duration: 0.25), value: state.openBanner)
            if state.loosenAsk != nil { BypassGuiltOverlay().zIndex(50) }
            if state.showTour { MeetRiloTourOverlay(screen: state.screen).zIndex(60) }
            if state.handoff { RiloHandoffOverlay().zIndex(70) }
            /* "you're all set for instagram. go open it 👋" */
            if let app = state.openBanner, state.screen == .home {
                VStack { OpenBanner(app: app).padding(.top, 6); Spacer() }.zIndex(45)
            }
            /* "+10 xp": every time xp really goes up, on any screen */
            XpToastOverlay().zIndex(46)
            #if DEBUG
            if DemoSeed.arguments.contains("-lapreview") { LiveActivityPreview().zIndex(99) }
            #endif
        }
        /* every text field stays visible above the keyboard (KeyboardSafe) */
        .keyboardSafe()
    }

    /// DEBUG `-realsession`: show the real-Screen-Time session screen while
    /// a screenshot seed runs on the demo (QA screenshots)
    private static var previewRealSession: Bool {
        #if DEBUG
        return DemoSeed.flag("-realsession")
        #else
        return false
        #endif
    }

    @ViewBuilder
    private func screenView(_ screen: Screen) -> some View {
        switch screen {
        /* onboarding, in order */
        case .welcome: WelcomeView()
        case .name: NameView()
        case .pickapps: PickAppsView()
        case .permission: PermissionView()
        /* screen time estimate → goal → about you (the old hours guess,
           "building your plan", your number, reality check and "rather"
           steps are gone; a save from one lands on the estimate) */
        case .hours, .crunching, .yournumber, .realitycheck, .rather: EstimateView()
        case .lifemath: LifeMathView()
        case .goalpick: GoalPickView()
        case .habitsonboard: HabitsOnboardingView()
        case .ready: ReadyView()
        case .habittimer: HabitTimerView()
        case .aboutyou: AboutYouView()
        case .notifyask: NotifyAskView()
        case .yourplan: YourPlanView()
        case .limitsonboard: LimitsView(onboarding: true)
        case .paywall, .upgrade: PaywallView()
        /* daily use */
        case .home: HomeView()
        case .plan: PlanView()
        case .creator: CreatorModeView()
        case .daysummary: DaySummaryView()
        case .limits: LimitsView()
        /* the blocked-app pop-up and its reasons */
        case .shield: ShieldView()
        /* real Screen Time: the real app is open, not Rilo's pretend one */
        case .checkin: CheckInView()
        case .appopen: if state.realScreenTime || Self.previewRealSession { RealSessionView() } else { AppOpenView() }
        case .intercept: InterceptView()
        case .whyopen: WhyOpenView()
        case .suggestion: SuggestionView()
        case .tired: TiredView()
        case .break: BreakView()
        /* progress */
        case .progress: ProgressScreenView()
        case .pickrilo: PickRiloView()
        case .levelup: LevelUpView()
        case .sharecard: ShareCardView()
        case .buddies: BuddiesView()
        /* you */
        case .you: YouView()
        case .nightcheckin: NightCheckInView()
        case .nighttime: NightTimeView()
        case .calendar: ConnectionsView()
        case .connect: ConnectionsView(onboarding: true)
        case .talkchat: TalkView()
        /* hidden tester stats */
        #if DEBUG
        case .results: ResultsView()
        #else
        case .results: HomeView()
        #endif
        }
    }
}

/// The web's screen pop-in / sink-out (Router.swift NavMotion). Reads the
/// direction from a reference box so the screen being removed animates the
/// way the CURRENT navigation goes, not the one it arrived with.
struct ScreenTransition: Transition {
    let nav: NavBox

    func body(content: Content, phase: TransitionPhase) -> some View {
        let back = nav.direction == .back
        let entering = phase == .willAppear
        let leaving = phase == .didDisappear
        let opacity: Double = phase.isIdentity ? 1 : 0
        let scale: CGFloat = entering ? (back ? 0.97 : 0.96) : (leaving ? 0.97 : 1)
        let y: CGFloat = entering ? (back ? 0 : 28) : (leaving && back ? 40 : 0)
        /* forward: the incoming screen is on top; back: the outgoing one */
        let z: Double = phase == .didDisappear ? (back ? 2 : 1) : (back ? 1 : 2)
        content
            .opacity(opacity)
            .scaleEffect(scale)
            .offset(y: y)
            .zIndex(z)
    }
}

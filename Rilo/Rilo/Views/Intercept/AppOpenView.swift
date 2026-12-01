import SwiftUI

/// Port of app/src/screens/AppOpen.jsx — the app actually running. Nothing
/// to look at on purpose; the demo button lets a tester burn the session.
///
/// The clock counts down the session's CAP. When it reaches zero the app
/// locks: one session never runs past one whole open (§2.4). It reports the
/// real minutes used, fractions included, so a ten-second peek still costs
/// half an open.
struct AppOpenView: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    /// the clock's "now", ticked every second; time left is always worked
    /// out from when the session started, so leaving this screen or going
    /// to the background never restarts or pauses it
    @State private var now = Date()
    /// DEBUG only: seconds burned by the demo button / -burned
    @State private var burned: Double = 0
    @State private var done = false
    @State private var timer: Timer? = nil

    var body: some View {
        let session = state.session
        let app = state.currentApp
        let shownLeft = secondsLeft(at: now)
        let clock = session.kind == "daily" ? SessionBar.hms(shownLeft)
            : "\(Int(shownLeft / 60)):\(String(format: "%02d", Int(shownLeft.truncatingRemainder(dividingBy: 60))))"
        /* minutes spent so far — the clock on screen is the truth */
        let spent = spentMins(at: now)

        ZStack {
            Color(hex: "#0C0F0D").ignoresSafeArea()

            VStack(spacing: 14) {
                /* the emergency pass: Rilo is mad (RILO_RULES §8) */
                if session.kind == "pass" {
                    RiloView(skin: state.chosenRilo, mood: "angry", size: 96)
                    /* at bedtime "go outside" makes no sense: "go to sleep!!!"
                       (passesUsedToday already counts this pass) */
                    Text(AppState.passMood(max(0, state.passesUsedToday - 1),
                                           bedtime: state.lockOf(app).kind == "bedtime").line)
                        .font(.fredoka(22, 700))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                AppLogo(label: app, size: 64, radius: 16)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))

                Text("\(Apps.name(app)) · \(clock) left\(session.kind == "daily" ? " today" : "")")
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel("\(Apps.name(app)), \(Int(shownLeft / 60)) minutes \(Int(shownLeft.truncatingRemainder(dividingBy: 60))) seconds left")
                    .font(.fredoka(30, 600))
                    .monospacedDigit()

                /* carrying on a session they only just closed */
                if session.carried > 0 {
                    Text("same session · \(JS.roundInt(session.carried)) min already used")
                        .accessibilityLabel("same session, \(JS.roundInt(session.carried)) minutes already used")
                        .font(.inter(12.5, 600))
                        .foregroundStyle(Color.white.opacity(0.8))
                        .padding(.vertical, 5)
                        .padding(.horizontal, 12)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                }

                Text(costNote(spent: spent))
                    .font(.inter(14, 600))
                    .webLineHeight(14, 1.4)
                    .foregroundStyle(Color.white.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                #if DEBUG
                Button { burned += min(5 * 60, shownLeft) } label: {
                    Text("demo: burn 5 min")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.3), lineWidth: 2))
                }
                .buttonStyle(.tap)
                #endif

                Button { finish(spentMins(at: Date())) } label: {
                    Text("relock it now")
                        .font(.fredoka(19, 600))
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Capsule().fill(.white))
                }
                .buttonStyle(.tap)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 26)
            .padding(.top, WebLayout.top(26))
            .padding(.bottom, WebLayout.bottom(26))
        }
        .onAppear(perform: start)
        .onDisappear { timer?.invalidate() }
        /* back from the background: the clock is right straight away */
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { tick() }
        }
    }

    /// seconds left: the cap minus the real time since the session started
    private func secondsLeft(at date: Date) -> Double {
        let s = state.session
        let total = s.cap * 60
        guard s.startedAt > 0 else { return max(0, total - burned) }
        let elapsed = max(0, (date.timeIntervalSince1970 * 1000 - s.startedAt) / 1000)
        return max(0, total - elapsed - burned)
    }

    /// minutes used so far, never more than the cap
    private func spentMins(at date: Date) -> Double {
        let cap = state.session.cap
        return min(cap, max(0, cap - secondsLeft(at: date) / 60))
    }

    /// what this session will cost once they close it
    private func costNote(spent: Double) -> String {
        let session = state.session
        if session.kind == "pass" {
            return "your emergency pass. \(Limits.fmtHalfMins(state.passMinutes(state.currentApp))), no opens spent."
        }
        if session.kind == "daily" { return "this uses your daily limit. relock early to save the rest." }
        if session.kind == "free" { return "\(Limits.fmtHalfMins(session.cap)), then it locks again." }
        if session.kind == "always" { return "always allowed. this one's free." }
        /* strict mode: no halves (RILO_RULES §7) */
        if state.strict.on {
            /* (a borrowed ½ open is capped at half the minutes and costs ½) */
            return session.cap <= Limits.halfOf(session.minutes)
                ? "this uses the ½ open you borrowed." : "strict mode: this costs a whole open."
        }
        let half = Limits.halfOf(session.minutes)
        let run = session.carried + spent
        return run <= half
            ? "leave before \(Limits.fmtHalfMins(half)) and it only costs half an open."
            : "this one costs a whole open."
    }

    private func finish(_ usedMins: Double) {
        if done { return }
        done = true
        timer?.invalidate()
        state.finishSession(state.currentApp, minutesUsed: max(0, usedMins))
    }

    /// real seconds, so a session feels like time passing
    private func start() {
        #if DEBUG
        /* -burned <min>: that much of the session already gone (the demo button) */
        if burned == 0, let b = DemoSeed.arg("-burned"), let m = Double(b) { burned = max(0, m * 60) }
        #endif
        timer?.invalidate()
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
    }

    private func tick() {
        now = Date()
        if !done && secondsLeft(at: now) <= 0 {
            timer?.invalidate()
            /* hit the cap — that's the whole open, the app locks */
            finish(state.session.cap)
        }
    }
}

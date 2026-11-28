import SwiftUI

/// The unlock flow (real Screen Time). Rilo opens here from the shield's
/// notification, from opening Rilo within 10 minutes of a shield, from the
/// optional Shortcuts automation, or from an app tapped on Home. The step
/// lives in AppState (`unlockStep`), so each one only follows the one
/// before it:
///
///   unlock    Rilo, the app pill, "unlock it?", opens left, [unlock],
///             "never mind" (small xp, home). Out of opens / blocked /
///             bedtime / daily limit: the emergency pass rules instead.
///   instead   one thing to do instead, from their hobbies and goals.
///             [ok, i'll do that] (small xp, stays locked) / "i still need it"
///   reason    bored / need it / a break / 5 more min
///   breathe   full screen: the circle grows on the breath in, shrinks on
///             the breath out. 5s, 15s, 30s, then 60s by today's opens of
///             this app; Rilo goes coach → let down → angry. Leaving the
///             screen cancels it.
///   open      Rilo, the app pill, "go back to instagram now", "10 min,
///             then i lock it again.", [unlock it] → one open, and the
///             session screen. Rilo never launches the app itself.
///
/// The app's real name only iOS can draw (Label(token)), so it's always on
/// its own in the pill, never inside one of Rilo's sentences.
struct CheckInView: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduce

    /// "something else" walks their other hobbies and goals
    @State private var nth = 0

    static let REASONS = [
        CheckinReason(id: "bored", label: "bored", sub: ""),
        CheckinReason(id: "need", label: "need it", sub: ""),
        CheckinReason(id: "break", label: "a break", sub: ""),
        CheckinReason(id: "5more", label: "5 more min", sub: ""),
    ]

    var body: some View {
        let app = state.currentApp
        let step = state.unlockStep

        ZStack {
            SkyView(hills: .low)
            /* each step is its own view (.id), and logs when it's really
               on screen, so the log shows whether a step was seen */
            ZStack {
                switch step {
                case .unlock: page { unlockStep(app) }
                case .instead: page { insteadStep(app) }
                case .reason: page { reasonStep(app) }
                case .breathe: breatheStep(app)
                case .open: page { openStep(app) }
                }
            }
            .id(step)
        }
        /* the step's screen is what's drawn now (logged from the body's own
           update, so a step that changes without being drawn shows up) */
        .onChange(of: step, initial: true) { _, now in UnlockLog.add("shown \(now.rawValue)") }
        /* the breathing only counts if they stay: leaving cancels it */
        .onChange(of: scenePhase) { _, phase in
            if state.unlockStep == .breathe && phase != .active { state.breatheCancelled() }
        }
        .onDisappear {
            if state.unlockStep == .breathe { state.setUnlockStep(.unlock, "screen went away mid-breath") }
        }
        .task(id: state.breatheStartedAt) {
            guard state.unlockStep == .breathe else { return }
            try? await Task.sleep(for: .seconds(state.breatheWait))
            if Task.isCancelled { return }
            state.breatheFinished()
            if state.unlockStep == .open { Haptics.success() }
        }
    }

    // MARK: unlock it?

    @ViewBuilder
    private func unlockStep(_ app: String) -> some View {
        let lock = state.lockOf(app)
        let setting = state.settingOf(app)
        let stuck = lock.locked || setting.mode == .blocked

        RiloView(skin: state.chosenRilo, mood: stuck ? "letdown" : "coach", size: 190, talks: true)
        AppPill(app: app)
        if stuck {
            outOfOpens(app, lock: lock)
            Color.clear.frame(height: 6)
            textButton("alright, close it") { state.checkInNeverMind(app, win: false) }
        } else {
            title("unlock it?")
            if setting.mode == .limited {
                Opens(total: state.totalOpensFor(app), used: lock.used ?? 0,
                      minutes: setting.minutes, size: 18, align: .center)
            }
            Color.clear.frame(height: 6)
            PillButton(title: "unlock", fill: RC.greenDeep, textColor: .white, action: tap("unlock") { state.unlockTapped() })
            textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app) })
        }
    }

    // MARK: one thing instead

    @ViewBuilder
    private func insteadStep(_ app: String) -> some View {
        let idea = Profile.quickInstead(state.about, nth: nth)
        RiloView(skin: state.chosenRilo, mood: "coach", size: 190, motion: .jump, talks: true)
        line("before you do. what about this:")
        title(idea)
            .id(idea)
            .transition(.opacity)
        Color.clear.frame(height: 6)
        PillButton(title: "ok, i'll do that", fill: RC.greenDeep, textColor: .white,
                   action: tap("ok, i'll do that") { state.checkInDidInstead(app, task: idea) })
        textButton("i still need it", action: tap("i still need it") { state.insteadStillNeed() })
    }

    // MARK: what for

    @ViewBuilder
    private func reasonStep(_ app: String) -> some View {
        RiloView(skin: state.chosenRilo, mood: "curious", size: 150, talks: true)
        title("what's it for?")
        Color.clear.frame(height: 2)
        VStack(spacing: 10) {
            ForEach(Self.REASONS) { r in
                PillButton(title: r.label, action: tap(r.label) { state.unlockReasonPicked(r) })
            }
        }
        textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app) })
    }

    // MARK: breathe

    private func breatheStep(_ app: String) -> some View {
        let wait = state.breatheWait
        let start = Date(timeIntervalSince1970: state.breatheStartedAt / 1000)
        /* a short wait is one breath; longer ones are 4s in, 4s out */
        let period = wait <= Limits.WAIT_NORMAL ? Double(wait) : 8
        return TimelineView(.animation(paused: reduce)) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(start))
            let p = t.truncatingRemainder(dividingBy: period) / period
            let breathingIn = p < 0.5
            /* 0 → 1 on the way in, 1 → 0 on the way out, eased */
            let k = Motion.easeInOut(breathingIn ? p * 2 : 2 - p * 2)
            let secondsLeft = max(0, Int((Double(wait) - t).rounded(.up)))

            VStack(spacing: 20) {
                RiloView(skin: state.chosenRilo, mood: AppState.breatheMood(wait), size: 120)
                Spacer(minLength: 0)
                ZStack {
                    Circle()
                        .fill(RC.green.opacity(0.35))
                        .frame(width: 300, height: 300)
                        .scaleEffect(reduce ? 0.8 : 0.45 + 0.55 * k)
                    Circle()
                        .fill(RC.greenDeep)
                        .frame(width: 150, height: 150)
                        .scaleEffect(reduce ? 1 : 0.7 + 0.3 * k)
                    Text("\(secondsLeft)")
                        .font(.fredoka(52, 700))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                .frame(width: 300, height: 300)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(secondsLeft) seconds left")
                title(breathingIn ? "breathe in" : "breathe out")
                Spacer(minLength: 0)
                line("stay here. leaving starts it over.")
                textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app) })
            }
            .padding(.horizontal, 24)
            .padding(.top, WebLayout.top(28))
            .padding(.bottom, WebLayout.bottom(28))
        }
    }

    // MARK: open

    @ViewBuilder
    private func openStep(_ app: String) -> some View {
        /* a typed name Rilo knows (instagram, youtube, …): Rilo opens it */
        let launchable = state.canReopen(app)
        RiloView(skin: state.chosenRilo, mood: "coach", size: 190, talks: true)
        AppPill(app: app)
        /* the name they typed, else "it": never Apple's label mid-sentence */
        title(Apps.isHiddenName(app) && AppMatch.name(for: app) == nil
              ? "go back to it now" : "go back to \(Apps.name(app)) now")
        line("\(state.unlockMinutes(app)) min, then i lock it again.")
        Color.clear.frame(height: 6)
        PillButton(title: launchable ? "open \(Apps.name(app))" : "unlock it", fill: RC.greenDeep, textColor: .white,
                   action: tap("open") { state.checkInOpen(app) })
        textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app) })
    }

    // MARK: taps

    /// A tap in the first moment after the step changed is the same finger
    /// still on its way down from the step before: ignore it (and log it).
    private func tap(_ what: String, _ action: @escaping () -> Void) -> () -> Void {
        {
            let since = JS.nowMs - state.unlockStepAt
            if since < Self.TAP_SETTLE_MS {
                UnlockLog.add("tap '\(what)' ignored, \(Int(since))ms after the step changed")
                return
            }
            UnlockLog.add("tap '\(what)' on \(state.unlockStep.rawValue)")
            action()
        }
    }

    static let TAP_SETTLE_MS: Double = 350

    // MARK: pieces (one font family, three sizes, Rilo's own buttons)

    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let content = content()
        return GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                /* the whole step centered, top to bottom, button right under it */
                VStack(spacing: 16) {
                    Spacer(minLength: 0)
                    content
                    Spacer(minLength: 0)
                }
                    .padding(.horizontal, 24)
                    .padding(.top, WebLayout.top(40))
                    .padding(.bottom, WebLayout.bottom(28))
                    .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(.fredoka(30, 700))
            .foregroundStyle(RC.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(.fredoka(18, 600))
            .foregroundStyle(RC.ink2)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func textButton(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.tap)
    }

    @ViewBuilder
    private func outOfOpens(_ app: String, lock: LockInfo) -> some View {
        let passes = state.passesLeft
        title(Self.stuckTitle(lock))
        line(["bedtime", "school", "focus"].contains(lock.kind ?? "")
             ? "it opens again at \(Addons.fmtClock(lock.until))."
             : lock.kind == "dailylimit" ? "you hit your daily limit. it resets at midnight."
             : "fresh opens at midnight.")
        VStack(alignment: .leading, spacing: 6) {
            Text("emergency pass")
                .font(.fredoka(18, 700))
                .foregroundStyle(RC.ink)
            Text("\(Int(Limits.PASS_MINUTES)) minutes, no opens used. costs \(AppState.PASS_XP) xp. one a day.")
                .font(.fredoka(15, 500))
                .foregroundStyle(RC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if lock.passable && passes > 0 {
                PillButton(title: "use my emergency pass", fill: RC.ink, textColor: .white) { state.checkInPass(app) }
                    .padding(.top, 4)
            } else {
                Text(passes > 0 ? "this lock can't be passed." : "you've used today's pass.")
                    .font(.fredoka(15, 600))
                    .foregroundStyle(RC.ink)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(fill: RC.card, radius: 22, drop: 3)
    }

    static func stuckTitle(_ lock: LockInfo) -> String {
        switch lock.kind {
        case "bedtime": return "it's bedtime. it's locked."
        case "school": return "school hours. it's locked."
        case "focus": return "focus block. it's locked."
        case "blocked": return "this one's blocked."
        case "dailylimit": return "that's your time for today."
        default: return "you're out of opens today."
        }
    }

    /// Rilo's one-line reply to a reason (kept for anything that still asks)
    static func reply(_ r: CheckinReason, minutes: Int) -> String {
        switch r.id {
        case "messages": return "reply, then get out. \(minutes) min."
        case "post": return "post it. don't scroll."
        case "bored": return "bored is ok. \(minutes) min, then do something real."
        case "tired": return "tired scrolling never helps. keep it short."
        default: return "fair. \(minutes) min."
        }
    }
}

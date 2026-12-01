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
///             the breath out. 5 s (15 s strict); pass 15 s. Leaving the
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
    /// a reason in their own words
    @State private var typed = ""

    static let REASONS = [
        CheckinReason(id: "bored", label: "bored", sub: ""),
        CheckinReason(id: "need", label: "need it", sub: ""),
        CheckinReason(id: "break", label: "a break", sub: ""),
    ]
    /// an emergency pass without a reason (the reason box is optional)
    static let NO_REASON = CheckinReason(id: "custom", label: "no reason given", sub: "")

    var body: some View {
        /* the app whose shield was tapped, never a running session's app */
        let app = state.unlockApp.isEmpty ? state.currentApp : state.unlockApp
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
                case .open:
                    /* gone in a blink: the app opens, or Home + its banner */
                    page { RiloView(skin: state.chosenRilo, mood: "proud", size: 160, motion: .jump) }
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
        /* (strict, borrowed ½ open: that half is still theirs to unlock) */
        let stuck = (lock.locked && !state.borrowedHalfLeft(app)) || setting.mode == .blocked

        let mad = AppState.passMood(state.passesUsedToday, bedtime: lock.kind == "bedtime", habits: lock.kind == "habits")
        RiloView(skin: state.chosenRilo, mood: stuck ? mad.mood : "coach", size: stuck ? 160 : 190, talks: true)
            .modifier(Shake(on: stuck && mad.shake && !reduce))
        AppPill(app: app)
        if stuck {
            stuckPart(app, lock)
        } else {
            title("unlock it?")
            if setting.mode == .limited && !state.onPool(app) {
                Opens(total: state.totalOpensFor(app), used: lock.used ?? 0,
                      minutes: setting.minutes, size: 18, align: .center)
            } else if setting.mode == .free || state.onPool(app) {
                /* daily limit: the shared pool left; block time: 15 min */
                Text(state.homeStatus(app))
                    .font(.fredoka(18, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
            }
            Color.clear.frame(height: 6)
            PillButton(title: "unlock", fill: RC.greenDeep, textColor: .white, action: tap("unlock") { state.unlockTapped() })
            textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app) })
        }
    }

    // MARK: out of opens / locked: the emergency pass

    /// Normal mode: always a way past (unlimited passes, each costs xp, Rilo
    /// madder each time). Strict: one pass (or borrow ½) a day, then locked.
    @ViewBuilder
    private func stuckPart(_ app: String, _ lock: LockInfo) -> some View {
        let used = state.passesUsedToday
        let mad = AppState.passMood(used, bedtime: lock.kind == "bedtime", habits: lock.kind == "habits")
        let mins = Int(state.passMinutes(app).rounded(.down))
        let half = state.passMinutes(app).truncatingRemainder(dividingBy: 1) >= 0.5 ? "½" : ""
        if lock.kind == "habits" {
            habitsStuck(app, lock)
        } else if lock.passable && state.passesLeft > 0 {
            Text(mad.line)
                .font(.fredoka(mad.shake ? 30 : 26, 700))
                .foregroundStyle(mad.shake ? Color(hex: "#B3261E") : RC.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            line(Self.stuckTitle(lock) + " " + Self.stuckLine(lock))
            if let rather = Profile.quickInstead(state.about) {
                Text("or instead: \(rather)")
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.greenDeep)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if used > 0 {
                Text("\(used) emergency pass\(used == 1 ? "" : "es") used today")
                    .font(.fredoka(14, 600)).foregroundStyle(RC.ink2)
            }
            Color.clear.frame(height: 4)
            PillButton(title: "emergency pass · \(mins)\(half) min", fill: RC.ink, textColor: .white,
                       action: tap("emergency pass") { state.passTapped() })
            Text(state.strict.on ? "your only one today. costs \(AppState.PASS_XP) xp." : "costs \(AppState.PASS_XP) xp.")
                .font(.fredoka(13, 600)).foregroundStyle(RC.ink2)
            if state.borrowableFor(app) {
                textButton("or borrow ½ an open from tomorrow", action: tap("borrow") { state.borrowTapped() })
            }
            textButton(state.winXpLeft ? "never mind · +\(AppState.NEVER_MIND_XP) xp" : "never mind", action: tap("never mind") { state.checkInNeverMind(app) })
        } else {
            /* bedtime / school / focus end at a time: never "the rest of the day" */
            title(["bedtime", "school", "focus"].contains(lock.kind ?? "") ? Self.stuckTitle(lock) : "locked for the rest of the day.")
            line(state.strict.on ? "strict mode: no more passes today. " + Self.stuckLine(lock) : Self.stuckLine(lock))
            Color.clear.frame(height: 6)
            PillButton(title: "ok", action: tap("ok") { state.checkInNeverMind(app, win: false) })
        }
    }

    /// Habits not done. Normal: do the next one, or skip with a pass (15s
    /// breathing, a short session, Rilo mad). Strict: no skipping.
    @ViewBuilder
    private func habitsStuck(_ app: String, _ lock: LockInfo) -> some View {
        let canSkip = lock.passable && state.passesLeft > 0
        let mins = Int(state.passMinutes(app).rounded(.down))
        let half = state.passMinutes(app).truncatingRemainder(dividingBy: 1) >= 0.5 ? "½" : ""
        title("you haven't done your habits yet.")
        if let next = state.habitsLeft.first {
            /* the one that's going first, and "continue" when it is */
            let goingId = state.habitsLeft.first { state.habitRunning($0.id) || state.habitElapsed($0.id) > 0 }?.id
            let h = goingId.flatMap { state.habit($0) } ?? next
            PillButton(title: "\(state.habitStartWord(h.id)) \(Habits.emoji(h.name)) \(h.name)", fill: RC.greenDeep, textColor: .white,
                       action: tap("start habit") { state.startHabitNow(h.id) })
        }
        if canSkip {
            PillButton(title: "skip with a pass · \(mins)\(half) min", fill: RC.ink, textColor: .white,
                       action: tap("skip habits") { state.passTapped() })
            Text("15s of breathing. costs \(AppState.PASS_XP) xp.")
                .font(.fredoka(13, 600)).foregroundStyle(RC.ink2)
        } else {
            line("strict mode: no skipping.")
        }
        textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app, win: false) })
    }

    // MARK: one thing instead

    @ViewBuilder
    private func insteadStep(_ app: String) -> some View {
        let _ = state.followUpTick
        RiloView(skin: state.chosenRilo, mood: "coach", size: 190, motion: .jump, talks: true)
        if let idea = Profile.quickInstead(state.about, nth: nth) {
            /* only ever from their own hobbies and goals */
            line("before you do. what about this:")
            title(idea)
                .id(idea)
                .transition(.opacity)
            Color.clear.frame(height: 6)
            PillButton(title: "ok, i'll do that", fill: RC.greenDeep, textColor: .white,
                       action: tap("ok, i'll do that") {
                           state.suggestionAccepted(idea)
                           state.checkInDidInstead(app, task: idea)
                       })
            textButton("i still need it", action: tap("i still need it") {
                state.suggestionPassed(idea)
                state.insteadStillNeed()
            })
        } else {
            /* Rilo doesn't know enough to suggest anything: he asks */
            title("what's something you'd rather be doing?")
            HStack(spacing: 8) {
                TextField("e.g. skating", text: $typed)
                    .font(.fredoka(18, 600))
                    .foregroundStyle(RC.ink)
                    .submitLabel(.done)
                    .onSubmit { addTyped() }
                    .padding(.horizontal, 18)
                    .frame(height: 50)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button(action: tap("add hobby") { addTyped() }) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 50, height: 50)
                            .background(Circle().fill(RC.greenDeep))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("add")
                }
            }
            textButton("i still need it", action: tap("i still need it") {
                /* a hobby typed but not sent shouldn't land in the reason box */
                typed = ""
                state.insteadStillNeed()
            })
        }
    }

    /// their answer becomes a hobby, and the suggestion comes from it
    private func addTyped() {
        let t = typed
        typed = ""
        state.addHobby(t)
    }

    // MARK: what for

    @ViewBuilder
    private func reasonStep(_ app: String) -> some View {
        let pass = state.unlockIsPass
        RiloView(skin: state.chosenRilo, mood: pass ? AppState.passMood(max(0, state.passesUsedToday)).mood : "curious",
                 size: pass ? 120 : 150, talks: true)
        title(pass ? "fine. what's it for?" : "what's it for?")
        if pass { line("optional. then 15 seconds of breathing.") }
        Color.clear.frame(height: 2)
        VStack(spacing: 10) {
            ForEach(Self.REASONS) { r in
                PillButton(title: r.label, action: tap(r.label) { state.unlockReasonPicked(r) })
            }
            /* or say it in their own words */
            HStack(spacing: 8) {
                TextField("or type it", text: $typed)
                    .font(.fredoka(18, 600))
                    .foregroundStyle(RC.ink)
                    .submitLabel(.go)
                    .onSubmit { pickTyped() }
                    .padding(.horizontal, 18)
                    .frame(height: 50)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                    Button(action: tap("typed reason") { pickTyped() }) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 50, height: 50)
                            .background(Circle().fill(RC.greenDeep))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("go")
                }
            }
        }
        if state.unlockIsPass {
            textButton("skip the reason", action: tap("skip reason") { state.unlockReasonPicked(Self.NO_REASON) })
        }
        textButton("never mind", action: tap("never mind") { state.checkInNeverMind(app) })
    }

    // MARK: breathe

    private func breatheStep(_ app: String) -> some View {
        let wait = state.breatheWait
        let start = Date(timeIntervalSince1970: state.breatheStartedAt / 1000)
        /* a short wait is one breath; longer ones are 4s in, 4s out */
        let period = wait <= Limits.WAIT_NORMAL ? Double(wait) : 8
        /* iPhone SE (667pt): a 300pt ring pushed Rilo and "never mind" off the screen */
        let ring: CGFloat = WebLayout.hasHomeButton ? 250 : 300
        return TimelineView(.animation(paused: reduce)) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(start))
            let p = t.truncatingRemainder(dividingBy: period) / period
            let breathingIn = p < 0.5
            /* 0 → 1 on the way in, 1 → 0 on the way out, eased */
            let k = Motion.easeInOut(breathingIn ? p * 2 : 2 - p * 2)
            let secondsLeft = max(0, Int((Double(wait) - t).rounded(.up)))

            VStack(spacing: 20) {
                RiloView(skin: state.chosenRilo, mood: state.unlockIsPass ? "angry" : AppState.breatheMood(wait), size: 120)
                Spacer(minLength: 0)
                ZStack {
                    Circle()
                        .fill(RC.green.opacity(0.35))
                        .frame(width: ring, height: ring)
                        .scaleEffect(reduce ? 0.8 : 0.45 + 0.55 * k)
                    Circle()
                        .fill(RC.greenDeep)
                        .frame(width: ring / 2, height: ring / 2)
                        .scaleEffect(reduce ? 1 : 0.7 + 0.3 * k)
                    Text("\(secondsLeft)")
                        .font(.fredoka(52, 700))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                }
                .frame(width: ring, height: ring)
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

    private func pickTyped() {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        typed = ""
        state.unlockReasonPicked(CheckinReason(id: "custom", label: t, sub: ""))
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
            /* a small capsule, so a hill flower behind it never cuts the words (SE) */
            Text(text)
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .background(Capsule().fill(Color.white.opacity(0.85)))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.tap)
    }

    /// when a locked app opens again
    static func stuckLine(_ lock: LockInfo) -> String {
        switch lock.kind {
        case "bedtime", "school", "focus": return "locked till \(Addons.fmtClock(lock.until))."
        case "dailylimit": return "it resets at midnight."
        case "habits": return "do today's habits and it opens."
        case "blocked": return "it stays locked today."
        default: return "new opens at midnight."
        }
    }

    /// `habitsProgress`: "1 of 2 done", shown with the habits title
    static func stuckTitle(_ lock: LockInfo, habitsProgress: String = "") -> String {
        switch lock.kind {
        case "bedtime": return "it's bedtime."
        case "school": return "school hours."
        case "focus": return "focus time."
        case "blocked": return "this one's blocked."
        case "dailylimit": return "your apps' time is up today."
        case "habits": return habitsProgress.isEmpty ? "do your habits first." : "do your habits first (\(habitsProgress))."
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

/// a curved green arrow from the middle of the screen up to the top-left
/// corner, where iOS shows "◀ Instagram" after an app opened Rilo
private struct BackLinkArrow: View {
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        TimelineView(.animation(paused: reduce)) { ctx in
            let p = Motion.phase(ctx.date.timeIntervalSinceReferenceDate, period: 1.2)
            let k = reduce ? 0 : Motion.keyframes([(0, 0), (0.5, 1), (1, 0)], p, ease: Motion.easeInOut)
            Canvas { g, size in
                let tip = CGPoint(x: 26, y: 8)
                var line = Path()
                line.move(to: CGPoint(x: size.width - 10, y: size.height - 10))
                line.addQuadCurve(to: tip, control: CGPoint(x: size.width * 0.15, y: size.height * 0.95))
                g.stroke(line, with: .color(RC.greenDeep), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                var head = Path()
                head.move(to: CGPoint(x: tip.x - 10, y: tip.y + 16))
                head.addLine(to: tip)
                head.addLine(to: CGPoint(x: tip.x + 16, y: tip.y + 8))
                g.stroke(head, with: .color(RC.greenDeep),
                         style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            .offset(x: -4 * k, y: -5 * k)
        }
        .frame(width: 150, height: 170)
        /* just under the status bar, where the back link sits */
        .padding(.top, 6)
        .padding(.leading, 8)
        .accessibilityHidden(true)
    }
}

/// Rilo shaking mad (3rd emergency pass and on)
struct Shake: ViewModifier {
    let on: Bool
    @State private var phase = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(on ? (phase ? 4 : -4) : 0))
            .offset(x: on ? (phase ? 5 : -5) : 0)
            .onAppear {
                guard on else { return }
                withAnimation(.easeInOut(duration: 0.08).repeatForever(autoreverses: true)) { phase = true }
            }
    }
}

import SwiftUI

/// The check-in (real Screen Time). Rilo opens here when a shield showed in
/// the last 10 minutes, from the optional Shortcuts automation, or when an
/// app is tapped on Home. One screen, five steps:
///
///   unlock     the app's icon, opens left today, Rilo (coach).
///              "unlock <app>" or a small "never mind" (small xp, home).
///              Out of opens / blocked / bedtime: the emergency pass rules.
///   instead    one thing to do instead, from their hobbies and goals
///              ("go shoot around for 10 min?"). "ok, i'll do that" (small
///              xp, the app stays locked) or "i still need it".
///   reason     bored / need it / a break / 5 more min
///   breathe    full screen: the circle grows on the breath in and shrinks
///              on the breath out. 5s, 15s, 30s, then 60s by today's opens
///              of this app (AppState.checkInWait); Rilo goes coach → let
///              down → angry. Leaving the screen cancels it.
///   ready      "go back to <app> now" + "open <app>": one open.
struct CheckInView: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduce

    enum Stage { case unlock, instead, reason, breathe, ready }

    @State private var stage: Stage = .unlock
    @State private var picked: CheckinReason? = nil
    @State private var wait = Limits.WAIT_NORMAL
    @State private var breathStart = Date()
    /// "something else": walks their other hobbies and goals
    @State private var nth = 0

    static let REASONS = [
        CheckinReason(id: "bored", label: "bored", sub: ""),
        CheckinReason(id: "need", label: "need it", sub: ""),
        CheckinReason(id: "break", label: "a break", sub: ""),
        CheckinReason(id: "5more", label: "5 more min", sub: ""),
    ]

    var body: some View {
        let app = state.currentApp

        ZStack {
            SkyView(hills: stage == .breathe ? .low : .mid)
            switch stage {
            case .unlock: column { unlockStep(app) }
            case .instead: column { insteadStep(app) }
            case .reason: column { reasonStep(app) }
            case .breathe: breatheStep(app)
            case .ready: column { readyStep(app) }
            }
        }
        .animation(.easeOut(duration: 0.2), value: stage)
        /* the breathing only counts if they stay: leaving cancels it */
        .onChange(of: scenePhase) { _, phase in
            if stage == .breathe && phase != .active { cancelBreathing() }
        }
        .task(id: breathStart) {
            guard stage == .breathe else { return }
            try? await Task.sleep(for: .seconds(wait))
            if Task.isCancelled || stage != .breathe { return }
            Haptics.success()
            stage = .ready
        }
    }

    // MARK: 1. unlock <app>?

    @ViewBuilder
    private func unlockStep(_ app: String) -> some View {
        let lock = state.lockOf(app)
        let setting = state.settingOf(app)
        let stuck = lock.locked || setting.mode == .blocked

        AppLogo(label: app, size: 84, radius: 22)
        AppName(app: app)
            .font(.fredoka(20, 600))
            .foregroundStyle(RC.ink)
        RiloView(skin: state.chosenRilo, mood: stuck ? "letdown" : "coach", size: 150, talks: true)

        if stuck {
            outOfOpens(app, lock: lock)
            smallButton(stuck ? "alright, close it" : "never mind") { state.checkInNeverMind(app, win: false) }
        } else {
            appLine("unlock", app, "?")
                .font(.fredoka(34, 700))
                .foregroundStyle(RC.ink)
                .accessibilityAddTraits(.isHeader)
            if setting.mode == .limited {
                Opens(total: state.totalOpensFor(app), used: lock.used ?? 0,
                      minutes: setting.minutes, size: 18, align: .center)
            }
            Spacer(minLength: 8)
            bigButton { appLine("unlock", app) } action: { stage = .instead }
            smallButton("never mind") { state.checkInNeverMind(app) }
        }
    }

    // MARK: 2. one thing instead

    @ViewBuilder
    private func insteadStep(_ app: String) -> some View {
        let idea = Profile.quickInstead(state.about, nth: nth)
        RiloView(skin: state.chosenRilo, mood: "coach", size: 170, motion: .jump, talks: true)
        Text("wait. what about this:")
            .font(.fredoka(20, 600))
            .foregroundStyle(RC.ink2)
        Text(idea)
            .font(.fredoka(30, 700))
            .foregroundStyle(RC.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .id(idea)
            .transition(.opacity)
        Spacer(minLength: 8)
        bigButton { Text("ok, i'll do that") } action: { state.checkInDidInstead(app, task: idea) }
        smallButton("i still need it") { stage = .reason }
    }

    // MARK: 3. what for

    @ViewBuilder
    private func reasonStep(_ app: String) -> some View {
        RiloView(skin: state.chosenRilo, mood: "curious", size: 150, talks: true)
        Text("what's it for?")
            .font(.fredoka(32, 700))
            .foregroundStyle(RC.ink)
            .accessibilityAddTraits(.isHeader)
        VStack(spacing: 10) {
            ForEach(Self.REASONS) { r in
                Button { startBreathing(app, r) } label: {
                    Text(r.label)
                        .font(.fredoka(20, 600))
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Capsule().fill(Color.white))
                        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
                }
                .buttonStyle(.tap)
            }
        }
        Spacer(minLength: 8)
        smallButton("never mind") { state.checkInNeverMind(app) }
    }

    // MARK: 4. breathe

    private func breatheStep(_ app: String) -> some View {
        /* a short wait is one breath; longer ones are 4s in, 4s out */
        let period = wait <= Limits.WAIT_NORMAL ? Double(wait) : 8
        return TimelineView(.animation(paused: reduce)) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(breathStart))
            let p = (t.truncatingRemainder(dividingBy: period)) / period
            let breathingIn = p < 0.5
            /* 0 → 1 on the way in, 1 → 0 on the way out, eased */
            let k = Motion.easeInOut(breathingIn ? p * 2 : 2 - p * 2)
            let secondsLeft = max(0, Int((Double(wait) - t).rounded(.up)))

            VStack(spacing: 22) {
                RiloView(skin: state.chosenRilo, mood: AppState.breatheMood(wait), size: 110)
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
                Text(breathingIn ? "breathe in" : "breathe out")
                    .font(.fredoka(30, 700))
                    .foregroundStyle(RC.ink)
                Spacer(minLength: 0)
                Text("stay here. leaving starts it over.")
                    .font(.inter(14, 600))
                    .foregroundStyle(RC.ink2)
                smallButton("never mind") {
                    cancelBreathing(home: false)
                    state.checkInNeverMind(app)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, WebLayout.top(28))
            .padding(.bottom, WebLayout.bottom(28))
        }
    }

    // MARK: 5. open it

    @ViewBuilder
    private func readyStep(_ app: String) -> some View {
        RiloView(skin: state.chosenRilo, mood: "coach", size: 150, talks: true)
        appLine("go back to", app, " now")
            .font(.fredoka(28, 700))
            .foregroundStyle(RC.ink)
            .accessibilityAddTraits(.isHeader)
        Text(picked?.id == "5more" ? "5 minutes. i'll lock it after."
             : "one open. \(state.settingOf(app).minutes) min, then i lock it again.")
            .font(.fredoka(18, 600))
            .foregroundStyle(RC.ink2)
            .multilineTextAlignment(.center)
        Spacer(minLength: 8)
        bigButton { appLine("open", app) } action: {
            if let picked { state.checkInOpen(app, reason: picked) }
        }
        smallButton("never mind") { state.checkInNeverMind(app) }
    }

    // MARK: the breathing

    private func startBreathing(_ app: String, _ r: CheckinReason) {
        picked = r
        wait = state.checkInWait(app)
        track("checkin", "\(r.label) · wait \(wait)s")
        breathStart = Date()
        stage = .breathe
    }

    private func cancelBreathing(home: Bool = true) {
        guard stage == .breathe else { return }
        track("checkin", "left during the breathing")
        stage = .unlock
        if home { state.go(.home, dir: .back) }
    }

    // MARK: pieces

    private func column<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let content = content()
        return GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) { content }
                    .padding(.horizontal, 24)
                    .padding(.top, WebLayout.top(28))
                    .padding(.bottom, WebLayout.bottom(28))
                    .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// "unlock tiktok?" with the app's real name (only iOS can draw it)
    private func appLine(_ before: String, _ app: String, _ after: String = "") -> some View {
        HStack(spacing: 0) {
            Text(before + " ")
            AppName(app: app)
            if !after.isEmpty { Text(after) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func bigButton<Label: View>(@ViewBuilder _ label: () -> Label, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label()
                .font(.fredoka(20, 700))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(Capsule().fill(RC.greenDeep))
        }
        .buttonStyle(.tap)
    }

    private func smallButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.tap)
    }

    @ViewBuilder
    private func outOfOpens(_ app: String, lock: LockInfo) -> some View {
        let passes = state.passesLeft
        Text(Self.stuckTitle(lock))
            .font(.fredoka(30, 700))
            .foregroundStyle(RC.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        Text(lock.kind == "bedtime" || lock.kind == "school" || lock.kind == "focus"
             ? "it opens again at \(Addons.fmtClock(lock.until))."
             : "fresh opens at midnight.")
            .font(.fredoka(19, 600))
            .foregroundStyle(RC.ink2)
        VStack(alignment: .leading, spacing: 6) {
            Text("emergency pass")
                .font(.fredoka(18, 700))
                .foregroundStyle(RC.ink)
            Text("\(Int(Limits.PASS_MINUTES)) minutes, no opens used. costs \(AppState.PASS_XP) xp. one a day.")
                .font(.inter(15, 600))
                .foregroundStyle(RC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if lock.passable && passes > 0 {
                Button { state.checkInPass(app) } label: {
                    Text("use my emergency pass")
                        .font(.fredoka(18, 700))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Capsule().fill(RC.ink))
                }
                .buttonStyle(.tap)
                .padding(.top, 4)
            } else {
                Text(passes > 0 ? "this lock can't be passed." : "you've used today's pass.")
                    .font(.inter(15, 700))
                    .foregroundStyle(RC.ink)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(fill: RC.card, radius: 22, drop: 3)
    }

    /// Rilo's one-line reply to a reason (RealSessionView uses it too)
    static func reply(_ r: CheckinReason, minutes: Int) -> String {
        switch r.id {
        case "messages": return "reply, then get out. \(minutes) min."
        case "post": return "post it. don't scroll."
        case "bored": return "bored is ok. \(minutes) min, then do something real."
        case "tired": return "tired scrolling never helps. keep it short."
        default: return "fair. \(minutes) min."
        }
    }

    static func stuckTitle(_ lock: LockInfo) -> String {
        switch lock.kind {
        case "bedtime": return "it's bedtime. it's locked."
        case "school": return "school hours. it's locked."
        case "focus": return "focus block. it's locked."
        case "blocked": return "this one's blocked."
        default: return "you're out of opens today."
        }
    }
}

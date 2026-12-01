import SwiftUI

/// Port of app/src/screens/Permission.jsx. Rilo asks, then "allow" asks iOS.
///
/// RELEASE: there is no look-alike alert (App Review rejects apps that imitate
/// system alerts). "allow" calls `permissionAllow()`, which asks the Screen
/// Time service: with FeatureFlags.REAL_SCREEN_TIME on that is Apple's real
/// FamilyControls AuthorizationCenter prompt; with it off, the demo service
/// just says yes and nothing pops up.
/// DEBUG (demo Screen Time only): the old drawn copy of Apple's alert, for
/// the web-demo look and screenshots.
struct PermissionView: View {
    @Environment(AppState.self) private var state
    @State private var sheet = false
    @State private var denied = false
    @State private var asking = false
    /// no answer from iOS after 20 seconds
    @State private var slow = false
    /// which ask is current (a retry replaces it)
    @State private var tries = UUID()
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var real: Bool { ScreenTime.isReal(state.screenTimeService) }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
                .blur(radius: sheet ? 3 : 0)

            GeometryReader { geo in
                /* iPhone SE (667pt): smaller Rilo, tighter rows, so
                   "don't allow" is on screen without scrolling */
                let small = geo.size.height < 700
                ScrollView(showsIndicators: false) {
                    VStack(spacing: small ? 10 : 16) {
                        BackButton { state.goTo(.name, dir: .back) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        RiloView(skin: AppState.OG_SKIN, mood: denied ? "letdown" : "coach",
                                 size: small ? 110 : 190, talks: true)
                        Text(denied
                             ? (real ? "i can't lock your apps without screen time. it all stays on your phone."
                                     : "no problem. i'll go off your hours and your goal instead.")
                             : (real ? "i need screen time to lock the apps you pick."
                                     : "i need to see where your time goes to build your plan."))
                            .font(.fredoka(small ? 24 : 28, 600))
                            .webLineHeight(small ? 24 : 28, small ? 1.2 : 1.25)
                            .foregroundStyle(RC.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .id(denied)
                            .rise(0.1, duration: 0.5)
                        Spacer(minLength: 0)
                        if !denied { hint(small) }
                        buttons
                    }
                    .padding(.top, WebLayout.top(small ? 40 : 72))
                    .padding(.horizontal, 24)
                    .padding(.bottom, WebLayout.bottom(34 + 16))   // --tail + the column gap
                    .frame(minHeight: geo.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            /* the alert's backdrop-filter: blur(3px) */
            .blur(radius: sheet ? 3 : 0)
            .animation(.easeOut(duration: 0.25), value: sheet)

            #if DEBUG
            if sheet {
                SystemSheet(
                    onAllow: {
                        sheet = false
                        state.permissionAllow()
                    },
                    onDeny: {
                        sheet = false
                        denied = true
                        state.permissionDeny()
                    }
                )
                .zIndex(30)
            }
            #endif
        }
        .onAppear {
            #if DEBUG
            if DemoSeed.arguments.contains("-permsheet") { sheet = true }
            if DemoSeed.arguments.contains("-permdenied") { denied = true }
            #endif
        }
    }

    /// The promise, then a curved green arrow pointing down at "allow"
    /// (Rilo's own button, just below), which brings up Apple's pop-up.
    private func hint(_ small: Bool) -> some View {
        VStack(spacing: small ? 4 : 10) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .bold))
                    .accessibilityHidden(true)
                Text("everything stays 100% on your phone.")
                    .font(.inter(15, 700))
            }
            .foregroundStyle(RC.ink)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .background(Capsule().fill(Color.white.opacity(0.9)))
            CurvedArrow(reduce: reduce)
                .frame(width: 90, height: 84)
                .scaleEffect(small ? 0.6 : 1)
                .frame(width: small ? 54 : 90, height: small ? 50 : 84)
        }
        .rise(0.25, duration: 0.5)
    }

    @ViewBuilder private var buttons: some View {
        VStack(spacing: 8) {
            if asking {
                /* Apple's pop-up is on its way: Rilo waits with them */
                RiloLoader(size: 44, text: slow ? "still waiting on your iphone…" : "asking your iphone…")
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 58)
                if slow {
                    outlineButton("try again") { asking = false; ask() }
                }
            } else if denied {
                Text(real ? "screen time is still off. try again, or turn it on in settings."
                          : "no screen time yet.")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                bigButton("try again") {
                    state.permissionTriedAgain()
                    denied = false
                    ask()
                }
                /* real Screen Time: Rilo can't pick or limit apps without it */
                if !real {
                    outlineButton("keep going without it") { state.permissionSkip() }
                } else {
                    outlineButton("open settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            } else {
                bigButton("allow") { ask() }
                outlineButton("don't allow") {
                    denied = true
                    state.permissionDeny()
                }
            }
        }
    }

    /// "allow" / "try again": real Screen Time → Apple's prompt
    /// (AuthorizationCenter, .individual), then Apple's app picker. The drawn
    /// alert only in DEBUG with demo Screen Time.
    private func ask() {
        if real {
            guard !asking else { return }
            /* straight to Apple's pop-up: nothing else first */
            asking = true
            slow = false
            let attempt = UUID()
            tries = attempt
            Task { @MainActor in
                let ok = await state.permissionAllowReal()
                guard tries == attempt else { return }
                asking = false
                if !ok { denied = true }
            }
            /* no answer in 20s: say so, offer to ask again */
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(20))
                if tries == attempt && asking { slow = true }
            }
            return
        }
        #if DEBUG
        sheet = true
        #else
        state.permissionAllow()
        #endif
    }

    private func bigButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.fredoka(20, 600))
                .foregroundStyle(RC.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Capsule().fill(.white))
                .cssShadow(Color(.sRGB, red: 10 / 255, green: 40 / 255, blue: 20 / 255, opacity: 0.25), y: 10, blur: 30)
        }
        .buttonStyle(.tap)
    }

    private func outlineButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.fredoka(18, 600))
                .foregroundStyle(RC.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Capsule().fill(Color.white.opacity(0.92)))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
        }
        .buttonStyle(.tap)
    }
}

#if DEBUG
/// DEBUG ONLY. Apple's own alert, near enough: centred, blurred behind, two buttons
/// split by a hairline. Not in Rilo's voice. Rilo points at "Continue".
private struct SystemSheet: View {
    let onAllow: () -> Void
    let onDeny: () -> Void
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private let hair = Color(.sRGB, red: 60 / 255, green: 60 / 255, blue: 67 / 255, opacity: 0.29)
    private let blue = Color(hex: "#007AFF")

    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .opacity(shown ? 1 : 0)
                .animation(.easeOut(duration: 0.25), value: shown)

            VStack(spacing: 10) {
                alert
                    .opacity(shown ? 1 : 0)
                    .scaleEffect(shown ? 1 : 0.9)
                    .animation(.timingCurve(0.2, 0.9, 0.3, 1.1, duration: 0.22), value: shown)
                pointer
                    .rise(0.35, duration: 0.45)
            }
        }
        .onAppear { shown = true }
    }

    private var alert: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Text("“Rilo” Would Like to Access Screen Time")
                    .font(.system(size: 17, weight: .semibold))
                    .webLineHeight(17, 1.3)
                Text("Providing Rilo access to Screen Time may allow it to see your activity data, restrict content, and limit the use of apps and websites.")
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: "#1C1C1E"))
                    .webLineHeight(13, 1.33)
            }
            .foregroundStyle(.black)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 19)
            .padding(.horizontal, 16)
            .padding(.bottom, 15)

            hair.frame(height: 1)

            HStack(spacing: 0) {
                Button(action: onDeny) {
                    Text("Don't Allow")
                        .font(.system(size: 17))
                        .foregroundStyle(blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plainTap)
                hair.frame(width: 1, height: 44)
                Button(action: onAllow) {
                    Text("Continue")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plainTap)
            }
        }
        .frame(width: 270)
        .background(Color(.sRGB, red: 250 / 255, green: 250 / 255, blue: 250 / 255, opacity: 0.94))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Screen Time permission")
    }

    /* Rilo can't reach into Apple's sheet, so he points at it instead */
    private var pointer: some View {
        HStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            VStack(spacing: 2) {
                TimelineView(.animation(paused: reduce)) { ctx in
                    let p = Motion.phase(ctx.date.timeIntervalSinceReferenceDate, period: 1.1)
                    let k = Motion.keyframes([(0, 0), (0.5, 1), (1, 0)], p, ease: Motion.easeInOut)
                    Text("↑")
                        .font(.system(size: 30))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 3, y: 2)
                        .offset(y: reduce ? 0 : -7 * k)
                }
                .frame(height: 30)
                Text("tap here")
                    .font(.fredoka(14, 600))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(Capsule().fill(RC.ink))
            }
            .frame(maxWidth: .infinity)
        }
        .frame(width: 270)
        .accessibilityHidden(true)
    }
}
#endif

/// a hand-drawn green arrow curving down onto the "allow" button
private struct CurvedArrow: View {
    let reduce: Bool

    var body: some View {
        TimelineView(.animation(paused: reduce)) { ctx in
            let p = Motion.phase(ctx.date.timeIntervalSinceReferenceDate, period: 1.2)
            let k = reduce ? 0 : Motion.keyframes([(0, 0), (0.5, 1), (1, 0)], p, ease: Motion.easeInOut)
            Canvas { g, size in
                let w = size.width, h = size.height
                let tip = CGPoint(x: w * 0.5, y: h - 4)
                var line = Path()
                line.move(to: CGPoint(x: w - 8, y: 6))
                line.addQuadCurve(to: tip, control: CGPoint(x: w * 0.05, y: h * 0.1))
                g.stroke(line, with: .color(RC.greenDeep), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                /* the head, pointing down */
                var head = Path()
                head.move(to: CGPoint(x: tip.x - 13, y: tip.y - 12))
                head.addLine(to: tip)
                head.addLine(to: CGPoint(x: tip.x + 12, y: tip.y - 14))
                g.stroke(head, with: .color(RC.greenDeep),
                         style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            .offset(y: 5 * k)
        }
        .accessibilityHidden(true)
    }
}


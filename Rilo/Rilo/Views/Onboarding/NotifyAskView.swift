import SwiftUI

/// Right after Screen Time (real Screen Time onboarding): Rilo says why he
/// wants notifications, then iOS asks. The shield's "open rilo" sends one
/// that opens his unlock screen; without them, the shield just says
/// "open rilo to unlock". Either answer goes on to picking apps.
struct NotifyAskView: View {
    @Environment(AppState.self) private var state
    @State private var asking = false
    /// they said no (here or to iOS): Rilo says it's fine, once, and moves on
    @State private var declined = false

    /// the permission screen was skipped when Screen Time was already
    /// allowed (NameView.after), so back goes to the name then
    private var backTo: Screen {
        state.screenTimeService.authorization == .approved && ScreenTime.isReal(state.screenTimeService)
            ? .name : .permission
    }

    var body: some View {
        GeometryReader { geo in
        /* iPhone SE (667pt): smaller Rilo and title so it all fits */
        let small = geo.size.height < 700
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: small ? 10 : 16) {
                BackButton { state.goTo(backTo, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: AppState.OG_SKIN, mood: "coach", size: small ? 110 : 190, talks: true)
                Text("turn on notifications so i can bring you back when an app's locked.")
                    .font(.fredoka(small ? 24 : 28, 600))
                    .webLineHeight(small ? 24 : 28, small ? 1.2 : 1.25)
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .rise(0.1, duration: 0.5)
                Text("tap \u{201C}open rilo\u{201D} on a locked app and i'll ping you. tap it to unlock.")
                    .font(.inter(15, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if declined {
                    Text("no worries. you can turn them on later in settings.")
                        .font(.fredoka(18, 600))
                        .foregroundStyle(RC.ink)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 58)
                        .transition(.opacity)
                } else {
                PillButton(title: "turn on notifications", fill: RC.greenDeep, textColor: .white) {
                    guard !asking else { return }
                    asking = true
                    if Track.muted { state.go(.pickapps); return }
                    RiloNotifications.shared.askPermission { granted in
                        if granted { state.go(.pickapps) } else { decline() }
                    }
                }
                }
                Button { decline() } label: {
                    Text("not now")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.tap)
                .opacity(declined ? 0 : 1)
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
        }
    }

    /// "no worries", then on (no second ask, no nagging)
    private func decline() {
        guard !declined else { return }
        withAnimation(.easeOut(duration: 0.2)) { declined = true }
        track("notifications", "not now")
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            /* they tapped back in the meantime: don't pull them forward */
            if state.screen == .notifyask { state.go(.pickapps) }
        }
    }
}

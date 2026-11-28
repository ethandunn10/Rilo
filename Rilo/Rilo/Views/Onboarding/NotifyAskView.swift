import SwiftUI

/// Right after Screen Time (real Screen Time onboarding): Rilo says why he
/// wants notifications, then iOS asks. The shield's "open rilo" sends one
/// that opens his unlock screen; without them, the shield just says
/// "open rilo to unlock". Either answer goes on to picking apps.
struct NotifyAskView: View {
    @Environment(AppState.self) private var state
    @State private var asking = false

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 16) {
                BackButton { state.goTo(.permission, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: AppState.OG_SKIN, mood: "coach", size: 190, talks: true)
                Text("this is how i get you back to me when an app's locked.")
                    .font(.fredoka(28, 600))
                    .webLineHeight(28, 1.25)
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .rise(0.1, duration: 0.5)
                Text("tap \u{201C}open rilo\u{201D} on a locked app and i'll send you one tap back here.")
                    .font(.inter(15, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                PillButton(title: "turn on notifications", fill: RC.greenDeep, textColor: .white) {
                    guard !asking else { return }
                    asking = true
                    if Track.muted { state.go(.pickapps); return }
                    RiloNotifications.shared.askPermission { state.go(.pickapps) }
                }
                Button { state.go(.pickapps) } label: {
                    Text("not now")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.tap)
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
    }
}

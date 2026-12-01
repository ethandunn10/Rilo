import SwiftUI

/// The last onboarding step, right before Rilo's run-up and the tour:
/// "ethan, ready to get your time back?" and ONE button. No "no", and no
/// two yeses that do the same thing (RILO_RULES §6: no fake choices).
/// "let's go" → AppState.readyGo() (shields up, Rilo's run-up, home).
struct ReadyView: View {
    @Environment(AppState.self) private var state

    /// "ethan, ready to get your time back?" (no name → without it)
    static func title(name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return n.isEmpty ? "ready to get your time back?" : "\(n), ready to get your time back?"
    }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 18) {
                BackButton { state.readyBack() }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: AppState.OG_SKIN, mood: "proud", size: WebLayout.hasHomeButton ? 150 : 190,
                         motion: .jump, talks: true)
                Text(Self.title(name: state.name))
                    .font(.fredoka(WebLayout.hasHomeButton ? 30 : 34, 700))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                PillButton(title: "let's go", fill: RC.greenDeep, textColor: .white) {
                    Haptics.success()
                    state.readyGo()
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(28))
        }
    }
}

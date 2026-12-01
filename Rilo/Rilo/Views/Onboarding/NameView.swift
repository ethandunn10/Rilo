import SwiftUI

/// Port of app/src/screens/Name.jsx: "what should i call you?" One field,
/// one tap, no confirm. Return or the arrow goes straight on.
struct NameView: View {
    @Environment(AppState.self) private var state
    var next: Screen = .pickapps

    @State private var draft = ""
    @FocusState private var focused: Bool

    private var ready: Bool { !draft.trimmingCharacters(in: .whitespaces).isEmpty }

    /// real Screen Time asks for the permission before the picker
    private var after: Screen {
        /* Screen Time already allowed (a reinstall, or onboarding again): no pop-up */
        guard next == .pickapps else { return next }
        return state.screenTimeService.authorization == .approved && ScreenTime.isReal(state.screenTimeService)
            ? .notifyask : .permission
    }

    private func onward() {
        state.name = draft.trimmingCharacters(in: .whitespaces)
        state.go(after)
    }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    /* skip sits up top, next to back: on an SE the
                       keyboard covers anything under the field */
                    HStack {
                        BackButton { state.goTo(.welcome, dir: .back) }
                        Spacer()
                        Button {
                            state.name = ""
                            state.go(after)
                        } label: {
                            Text("skip")
                                .font(.fredoka(16, 600))
                                .foregroundStyle(RC.ink2)
                                .underline()
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.tap)
                    }
                    RiloView(skin: AppState.OG_SKIN, mood: "wave", size: WebLayout.hasHomeButton ? 120 : 190, talks: true)
                    Text("what should i call you?")
                        .accessibilityAddTraits(.isHeader)
                        .font(.fredoka(30, 700))
                        .webLineHeight(30, 1.1)
                        .foregroundStyle(RC.ink)
                        .multilineTextAlignment(.center)
                    form
                }
                .padding(.top, WebLayout.top(56))
                .padding(.horizontal, 24)
                .padding(.bottom, 12 + 14)   // --tail + the column gap
            }
            .scrollDismissesKeyboard(.never)
        }
        .onAppear {
            draft = state.name
            focused = true
        }
    }

    private var form: some View {
        HStack(spacing: 9) {
            TextField("", text: $draft, prompt: Text("first name").foregroundStyle(Color(hex: "#757575")))
                .focused($focused)
                .accessibilityLabel("first name")
                .font(.fredoka(19, 600))
                .foregroundStyle(RC.ink)
                .tint(RC.ink)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit { if ready { onward() } }
                .padding(.horizontal, 20)
                .frame(height: 58)
                .capsuleSticker(fill: .white, drop: 4)

            Button(action: onward) {
                SVGPath("M5 12h12M12 6l6 6-6 6")
                    .stroke(.white, style: .svg(2.6))
                    .frame(width: 24, height: 24)
                    .frame(width: 58, height: 58)
                    .background(Circle().fill(ready ? RC.ink : RC.ink.opacity(0.18)))
                    .animation(.easeOut(duration: 0.18), value: ready)
            }
            .buttonStyle(.tap)
            .disabled(!ready)
            .accessibilityLabel("continue")
        }
        .frame(maxWidth: .infinity)
    }
}

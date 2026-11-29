import SwiftUI

/// What rilo knows ▸ "things you've told rilo": every fact from chats and
/// check-ins (`about.facts`). Tap one to change it, ✕ to delete it (and it's
/// never learned or used again).
struct FactsEditor: View {
    @Environment(AppState.self) private var state
    @State private var editing: String? = nil
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("things you've told rilo")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
            if state.about.facts.isEmpty {
                Text("nothing yet. talk to rilo or tap 🌙 check in on home.")
                    .font(.fredoka(14, 500))
                    .foregroundStyle(RC.ink2)
            }
            ForEach(state.about.facts.reversed(), id: \.self) { f in
                if editing == f {
                    HStack(spacing: 8) {
                        TextField("", text: $text)
                            .font(.fredoka(16, 600))
                            .focused($focused)
                            .submitLabel(.done)
                            .onSubmit { save(f) }
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(Capsule().fill(Color.white))
                            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                        Button("save") { save(f) }
                            .font(.fredoka(15, 600)).foregroundStyle(RC.greenDeep).buttonStyle(.tap)
                    }
                } else {
                    KnowsRow(text: f, onEdit: { editing = f; text = f; focused = true }) { state.deleteFact(f) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        #if DEBUG
        .onAppear {
            /* -editfact: the first fact open for editing (keyboard screenshots) */
            if DemoSeed.flag("-editfact"), let f = state.about.facts.last {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { editing = f; text = f; focused = true }
            }
        }
        #endif
    }

    private func save(_ f: String) {
        state.editFact(f, to: text)
        editing = nil
    }
}

/// one line of what rilo knows: tap to edit (when it can be), ✕ to delete
struct KnowsRow: View {
    let text: String
    var onEdit: (() -> Void)? = nil
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button { onEdit?() } label: {
                Text(text)
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.tap)
            .disabled(onEdit == nil)
            .accessibilityHint(onEdit == nil ? "" : "edit")
            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(RC.ink2)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.tap)
            .accessibilityLabel("delete \(text)")
        }
        .padding(.leading, 14)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(RC.line, lineWidth: 1.5))
    }
}

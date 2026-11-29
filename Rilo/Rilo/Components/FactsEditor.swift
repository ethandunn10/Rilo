import SwiftUI

/// You ▸ what rilo knows ▸ "things you told me": the facts from check-ins
/// ("practice / lessons: tuesdays"). Tap one to change it, ✕ to delete.
struct FactsEditor: View {
    @Environment(AppState.self) private var state
    @State private var editing: String? = nil
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("things you told me")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
            if state.about.facts.isEmpty {
                Text("nothing yet. tap 🌙 check in on home and rilo will ask.")
                    .font(.fredoka(14, 500))
                    .foregroundStyle(RC.ink2)
            }
            ForEach(state.about.facts, id: \.self) { f in
                if editing == f {
                    HStack(spacing: 8) {
                        TextField("", text: $text)
                            .font(.fredoka(16, 600))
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
                    HStack(spacing: 8) {
                        Button { editing = f; text = f } label: {
                            Text(f)
                                .font(.fredoka(16, 600))
                                .foregroundStyle(RC.ink)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.tap)
                        .accessibilityHint("edit")
                        Button { state.deleteFact(f) } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(RC.ink2)
                                .frame(width: 32, height: 32)
                        }
                        .buttonStyle(.tap)
                        .accessibilityLabel("delete \(f)")
                    }
                    .padding(.leading, 14)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(RC.line, lineWidth: 1.5))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func save(_ f: String) {
        state.editFact(f, to: text)
        editing = nil
    }
}

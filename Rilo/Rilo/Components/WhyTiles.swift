import SwiftUI

/// "why do you want less screen time?" as tiles, the same look as the hobby
/// tiles: emoji + short label, selected = green. Up to 3. Their own typed
/// reasons show as ✏️ tiles (tap to remove). Onboarding and What rilo knows.
struct WhyTiles: View {
    @Environment(AppState.self) private var state
    var columns = 3
    var compact = false
    /// the ✏️ other tile (onboarding opens a text field with it)
    var onOther: (() -> Void)? = nil

    var body: some View {
        let a = state.about
        let own = a.whys.filter { !AboutModel.WHYS.contains($0) }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: compact ? 8 : 10), count: columns),
                  spacing: compact ? 8 : 10) {
            ForEach(AboutModel.WHYS + own, id: \.self) { w in
                let on = a.whys.contains(w)
                tile(AboutModel.WHY_EMOJI[w] ?? "✏️", w, on: on) {
                    var n = state.about
                    AboutModel.toggleWhy(&n, w)
                    state.about = n
                }
            }
            if let onOther {
                tile("✏️", "other", on: false, action: onOther)
            }
        }
    }

    private func tile(_ emoji: String, _ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: compact ? 2 : 4) {
                Text(emoji).font(.system(size: compact ? 22 : 30))
                Text(label)
                    .font(.fredoka(compact ? 12 : 15, 600))
                    .foregroundStyle(on ? .white : RC.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, minHeight: compact ? 66 : 92)
            .background(RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous).fill(on ? RC.greenDeep : .white))
            .overlay(RoundedRectangle(cornerRadius: compact ? 16 : 20, style: .continuous)
                .strokeBorder(RC.line, lineWidth: compact ? 1.5 : 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

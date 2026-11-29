import SwiftUI

/// THE onboarding choice style: the hobby tiles' look (rounded, Rilo's
/// border, an emoji where it fits, green when picked) in a grid that's
/// centered as a group: a short last row sits in the middle, never left.
struct OptionTiles: View {
    struct Option: Identifiable {
        var id: String
        var label: String
        var emoji: String? = nil
    }

    let options: [Option]
    var columns = 2
    var picked: (String) -> Bool
    let onTap: (String) -> Void

    var body: some View {
        CenteredGrid(columns: columns, spacing: 10) {
            ForEach(options) { o in
                let on = picked(o.id)
                Button { onTap(o.id) } label: {
                    VStack(spacing: 4) {
                        if let e = o.emoji { Text(e).font(.system(size: 26)).accessibilityHidden(true) }
                        Text(o.label)
                            .font(.fredoka(o.emoji == nil ? 19 : 16, 600))
                            .foregroundStyle(on ? .white : RC.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: o.emoji == nil ? 60 : 82)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? RC.greenDeep : .white))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
                }
                .buttonStyle(.tap)
                .accessibilityLabel(o.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    /// an emoji for the follow-up answers ("basketball" → 🏀)
    static func emoji(_ label: String) -> String? {
        [
            "basketball": "🏀", "soccer": "⚽️", "football": "🏈", "golf": "⛳️", "baseball": "⚾️", "tennis": "🎾",
            "other": "✏️", "gym": "🏋️", "running": "🏃", "home workouts": "🏠", "guitar": "🎸", "piano": "🎹",
            "singing": "🎤", "making beats": "🎧", "drawing": "🖍️", "painting": "🖌️", "photography": "📷",
            "filming": "🎥", "editing": "✂️", "both": "🎬", "coding": "💻", "lego/models": "🧱",
        ][label]
    }
}

/// equal-width cells, `columns` across; the last row is centered
struct CenteredGrid: Layout {
    var columns: Int
    var spacing: CGFloat

    private func cellWidth(_ width: CGFloat) -> CGFloat {
        (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
    }

    private func rows(_ n: Int) -> [Range<Int>] {
        stride(from: 0, to: n, by: columns).map { $0..<min($0 + columns, n) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let w = cellWidth(width)
        let heights = rows(subviews.count).map { r in
            r.map { subviews[$0].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }.max() ?? 0
        }
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let w = cellWidth(bounds.width)
        var y = bounds.minY
        for r in rows(subviews.count) {
            let h = r.map { subviews[$0].sizeThatFits(ProposedViewSize(width: w, height: nil)).height }.max() ?? 0
            let rowW = CGFloat(r.count) * w + spacing * CGFloat(r.count - 1)
            var x = bounds.minX + (bounds.width - rowW) / 2
            for i in r {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: w, height: h))
                x += w + spacing
            }
            y += h + spacing
        }
    }
}

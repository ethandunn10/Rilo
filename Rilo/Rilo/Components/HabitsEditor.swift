import SwiftUI

/// Habits first: their 1-3 habits, each a name + 10/20/30/45/60 min, plus
/// Rilo's ideas to tap. Used by onboarding and by You ▸ your plan.
struct HabitsEditor: View {
    @Environment(AppState.self) private var state
    @Binding var list: [Habit]
    @FocusState private var focused: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach($list) { $h in
                row($h)
            }
            if list.count < Habits.MAX {
                Button {
                    let h = Habit(name: "", mins: 20)
                    list.append(h)
                    focused = h.id
                } label: {
                    Text("+ add a habit")
                        .font(.fredoka(16, 600))
                        .foregroundStyle(RC.greenDeep)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.tap)
                let ideas = state.habitSuggestions.filter { s in !list.contains { $0.name == s.name } }
                if !ideas.isEmpty {
                    Text("rilo's ideas")
                        .font(.inter(12, 700))
                        .tracking(1)
                        .foregroundStyle(Color(hex: "#52715A"))
                    FlowChips(items: ideas.prefix(4).map { "\($0.name) · \($0.mins)m" }) { i in
                        let idea = ideas[i]
                        if list.count < Habits.MAX { list.append(Habit(name: idea.name, mins: idea.mins)) }
                    }
                }
            }
        }
    }

    private func row(_ h: Binding<Habit>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("e.g. read my bible", text: h.name)
                    .font(.fredoka(18, 600))
                    .foregroundStyle(RC.ink)
                    .submitLabel(.done)
                    .focused($focused, equals: h.wrappedValue.id)
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                Button {
                    list.removeAll { $0.id == h.wrappedValue.id }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(RC.ink2)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.tap)
                .accessibilityLabel("remove \(h.wrappedValue.name.isEmpty ? "habit" : h.wrappedValue.name)")
            }
            HStack(spacing: 6) {
                ForEach(Habits.LENGTHS, id: \.self) { m in
                    let on = h.wrappedValue.mins == m
                    Button { h.wrappedValue.mins = m } label: {
                        Text("\(m)m")
                            .font(.fredoka(15, 600))
                            .foregroundStyle(on ? .white : RC.ink)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Capsule().fill(on ? RC.greenDeep : Color.white))
                            .overlay(Capsule().strokeBorder(on ? RC.greenDeep : RC.line, lineWidth: 2))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("\(m) minutes")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

/// a wrapping row of tappable chips
struct FlowChips: View {
    let items: [String]
    let onTap: (Int) -> Void

    var body: some View {
        HabitFlowLayout(spacing: 8) {
            ForEach(items.indices, id: \.self) { i in
                Button { onTap(i) } label: {
                    Text(items[i])
                        .font(.fredoka(15, 600))
                        .foregroundStyle(RC.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 38)
                        .background(Capsule().fill(Color.white))
                        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                }
                .buttonStyle(.tap)
            }
        }
    }
}

/// left-to-right, wrapping
struct HabitFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        return CGSize(width: width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
    }
}

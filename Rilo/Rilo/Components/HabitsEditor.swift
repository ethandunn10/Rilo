import SwiftUI
import FamilyControls

/// Habits first: their 1-3 habits, one centered card each: the name, the
/// minutes, how it's tracked (picked from the name, they can change it),
/// and what it earns on their plan. Rilo's ideas to tap underneath. Used
/// by onboarding and by You ▸ your plan.
struct HabitsEditor: View {
    @Environment(AppState.self) private var state
    @Binding var list: [Habit]
    @FocusState private var focused: String?
    /// Apple's app picker, open for this habit
    @State private var pickingFor: String? = nil
    @State private var pickSel = FamilyActivitySelection()
    /// redraw "app picked ✓" after a pick
    @State private var picks = 0

    var body: some View {
        VStack(spacing: 14) {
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
                        .font(.fredoka(18, 600))
                        .foregroundStyle(RC.greenDeep)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.tap)
                /* Rilo's ideas, each with its time and what it earns
                   ("shoot 100 shots · 20 min · +10 min"); tapping one adds
                   it, and everything on it can still be changed */
                ideaRow("rilo's ideas", state.habitSuggestions.prefix(4).map { $0 })
                /* or something simpler */
                ideaRow("or something simpler", state.habitGeneral.prefix(6).map { $0 })
                Text("or type your own above")
                    .font(.inter(13, 600))
                    .foregroundStyle(RC.ink2)
            }
        }
        .frame(maxWidth: .infinity)
        .familyActivityPicker(isPresented: Binding(get: { pickingFor != nil }, set: { if !$0 { pickingFor = nil } }),
                              selection: $pickSel)
        .onChange(of: pickSel) { _, sel in
            guard let id = pickingFor else { return }
            RiloTokens.setHabitSelection(id, sel)
            picks += 1
            state.habitAppPicked(id)
        }
    }

    /// a label and tappable ideas: "read · 20 min · +10 min"
    @ViewBuilder private func ideaRow(_ label: String, _ all: [Habit]) -> some View {
        let ideas = all.filter { s in !list.contains { $0.name == s.name } }
        if !ideas.isEmpty {
            Text(label)
                .font(.inter(12, 700))
                .tracking(1)
                .foregroundStyle(Color(hex: "#52715A"))
            FlowChips(items: ideas.map(chipText)) { i in
                let idea = ideas[i]
                if list.count < Habits.MAX { list.append(Habit(name: idea.name, mins: idea.mins)) }
            }
        }
    }

    /// "shoot 100 shots · 20 min · +10 min" (block time: no reward part)
    private func chipText(_ h: Habit) -> String {
        switch state.planRule.kind {
        case "daily": return "\(h.name) · \(h.mins) min · +\(Habits.rewardMins(h)) min"
        case "opens": return "\(h.name) · \(h.mins) min · +\(Habits.half(h.rewardOpens)) open\(h.rewardOpens > 1 ? "s" : "")"
        default: return "\(h.name) · \(h.mins) min"
        }
    }

    /// one habit's card, in small pieces (fast to type-check)
    private func row(_ h: Binding<Habit>) -> some View {
        let habit: Habit = h.wrappedValue
        let plan: String = state.planRule.kind
        return VStack(spacing: 10) {
            Text(Habits.emoji(habit.name))
                .font(.system(size: 34))
                .accessibilityHidden(true)
            nameField(h)
            minutesRow(h)
            trackRow(h)
            if habit.track == "app" { appButton(habit) }
            rewardRow(h, plan: plan)
            removeButton(habit)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
    }

    private func nameField(_ h: Binding<Habit>) -> some View {
        let name = Binding<String>(get: { h.wrappedValue.name }, set: { (v: String) in
            h.wrappedValue.name = v
            /* how it's tracked follows the name until they pick one */
            if !h.wrappedValue.trackSet { h.wrappedValue.track = Habits.guessTrack(v) }
        })
        return TextField("read my bible", text: name)
            .font(.fredoka(21, 700))
            .foregroundStyle(RC.ink)
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($focused, equals: h.wrappedValue.id)
            .padding(.horizontal, 16)
            .frame(height: 50)
            .background(Capsule().fill(RC.card))
            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
    }

    private func minutesRow(_ h: Binding<Habit>) -> some View {
        let items: [ChoiceChip] = Habits.LENGTHS.map { (m: Int) -> ChoiceChip in
            ChoiceChip(value: String(m), label: String(m), say: "\(m) minutes")
        }
        return VStack(spacing: 4) {
            ChoiceChips(items: items, on: String(h.wrappedValue.mins)) { (v: String) in
                let m: Int = Int(v) ?? 20
                h.wrappedValue.mins = m
                /* Rilo's suggested reward follows the time till they pick one */
                if !h.wrappedValue.rewardSet {
                    h.wrappedValue.rewardMins = Habits.suggestedMins(m)
                    h.wrappedValue.rewardOpens = Habits.suggestedOpens(m)
                }
                h.wrappedValue.rewardMins = Habits.rewardMins(h.wrappedValue)
            }
            Text("min").font(.inter(12, 700)).foregroundStyle(RC.ink2)
        }
    }

    private func trackRow(_ h: Binding<Habit>) -> some View {
        let items: [ChoiceChip] = Habits.TRACKS.map { (t: String) -> ChoiceChip in
            ChoiceChip(value: t, label: Habits.trackChip(t), say: "tracked by " + Habits.trackChip(t))
        }
        return VStack(spacing: 4) {
            ChoiceChips(items: items, on: h.wrappedValue.track) { (v: String) in
                h.wrappedValue.track = v
                h.wrappedValue.trackSet = true
            }
            Text(Habits.trackLine(h.wrappedValue.track)).font(.inter(13, 600)).foregroundStyle(RC.ink2)
        }
    }

    /// the reward, in the plan's own unit (block time: none)
    @ViewBuilder private func rewardRow(_ h: Binding<Habit>, plan: String) -> some View {
        let habit: Habit = h.wrappedValue
        if plan == "opens" {
            let items: [ChoiceChip] = Habits.REWARD_OPENS.map { (o: Double) -> ChoiceChip in
                ChoiceChip(value: String(o), label: "+" + Habits.half(o), say: "earns " + Habits.half(o) + " opens")
            }
            ChoiceChips(items: items, on: String(habit.rewardOpens)) { (v: String) in
                h.wrappedValue.rewardOpens = Double(v) ?? 1
                h.wrappedValue.rewardSet = true
            }
        } else if plan == "daily" {
            let fit: [Int] = Habits.REWARD_MINS.filter { $0 <= habit.mins }
            let items: [ChoiceChip] = fit.map { (m: Int) -> ChoiceChip in
                ChoiceChip(value: String(m), label: "+" + String(m), say: "earns \(m) minutes")
            }
            ChoiceChips(items: items, on: String(Habits.rewardMins(habit))) { (v: String) in
                h.wrappedValue.rewardMins = Int(v) ?? 10
                h.wrappedValue.rewardSet = true
            }
        }
        let line: String = Habits.rewardLine(habit, plan: plan)
        if !line.isEmpty {
            Text(line).font(.fredoka(16, 700)).foregroundStyle(RC.greenDeep)
        }
    }

    private func removeButton(_ habit: Habit) -> some View {
        Button {
            list.removeAll { $0.id == habit.id }
        } label: {
            Text("remove")
                .font(.fredoka(15, 600))
                .foregroundStyle(RC.ink2)
                .frame(minHeight: 40)
        }
        .buttonStyle(.tap)
        .accessibilityLabel("remove " + (habit.name.isEmpty ? "habit" : habit.name))
    }

    /// app time: pick the app once (Apple's picker). Demo Screen Time
    /// can't count it: Rilo's timer stands in.
    @ViewBuilder private func appButton(_ habit: Habit) -> some View {
        let _ = picks
        if state.realScreenTime {
            let picked = RiloTokens.hasHabitApp(habit.id)
            Button {
                pickSel = RiloTokens.habitSelection(habit.id)
                pickingFor = habit.id
            } label: {
                Text(picked ? "app picked ✓ · change" : "pick the app")
                    .font(.fredoka(16, 700))
                    .foregroundStyle(picked ? RC.greenDeep : .white)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 40)
                    .background(Capsule().fill(picked ? Color.clear : RC.greenDeep))
                    .overlay(Capsule().strokeBorder(picked ? RC.greenDeep : Color.clear, lineWidth: 2))
            }
            .buttonStyle(.tap)
        } else {
            Text("(demo: rilo's timer for now)")
                .font(.inter(12, 600)).foregroundStyle(RC.ink2)
        }
    }

}

/// one choice chip: what it saves, what it shows, what VoiceOver says
struct ChoiceChip: Hashable {
    let value: String
    let label: String
    let say: String
}

/// one row of choice chips, centered
struct ChoiceChips: View {
    let items: [ChoiceChip]
    let on: String
    let pick: (String) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(items, id: \.value) { (c: ChoiceChip) in
                chip(c, isOn: c.value == on)
            }
        }
    }

    private func chip(_ c: ChoiceChip, isOn: Bool) -> some View {
        Button { pick(c.value) } label: {
            Text(c.label)
                .font(.fredoka(15, 600))
                .foregroundStyle(isOn ? Color.white : RC.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(Capsule().fill(isOn ? RC.greenDeep : Color.white))
                .overlay(Capsule().strokeBorder(isOn ? RC.greenDeep : RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(c.say)
        .accessibilityAddTraits(isOn ? .isSelected : [])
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

/// wrapping, each row centered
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

    /// each row centered
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var rows: [[(Int, CGSize)]] = [[]]
        var x: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > bounds.width { rows.append([]); x = 0 }
            rows[rows.count - 1].append((i, size))
            x += size.width + spacing
        }
        var y = bounds.minY
        for row in rows where !row.isEmpty {
            let w = row.map(\.1.width).reduce(0, +) + spacing * CGFloat(row.count - 1)
            var rx = bounds.minX + max(0, (bounds.width - w) / 2)
            let h = row.map(\.1.height).max() ?? 0
            for (i, size) in row {
                subviews[i].place(at: CGPoint(x: rx, y: y), proposal: ProposedViewSize(size))
                rx += size.width + spacing
            }
            y += h + spacing
        }
    }
}

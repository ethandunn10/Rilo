import SwiftUI

/// Habits first setup (onboarding and You ▸ your plan): big tiles like the
/// onboarding emoji tiles. Their habits (green, tap to edit), up to 4
/// ideas made only from the hobbies/goals they picked, and "+ add your
/// own". Tapping one opens HabitEditSheet: how long, what it earns.
struct HabitsEditor: View {
    @Environment(AppState.self) private var state
    @Binding var list: [Habit]
    /// the habit in the sheet
    @State private var editing: Habit? = nil
    @State private var isNew = false

    var body: some View {
        let ideas = state.habitSuggestions(excluding: list)
        CenteredGrid(columns: 2, spacing: 10) {
            ForEach(list) { h in
                HabitTile(emoji: Habits.emoji(h.name), label: h.name,
                          sub: [ "\(h.mins) min", Habits.rewardAmount(h, plan: state.planRule.kind)].filter { !$0.isEmpty }.joined(separator: " · "),
                          on: true) {
                    isNew = false
                    editing = h
                }
            }
            if list.count < Habits.MAX {
                ForEach(ideas) { h in
                    HabitTile(emoji: Habits.emoji(h.name), label: h.name, sub: nil, on: false) {
                        isNew = true
                        editing = h
                    }
                }
                HabitTile(emoji: "➕", label: "add your own", sub: nil, on: false) {
                    isNew = true
                    editing = Habit(name: "", mins: 20)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .sheet(item: $editing) { h in
            /* new = not in their list yet (read here, not from a second
               @State, which the sheet could see stale: "add your own"
               opened with no name box and a delete button) */
            let fresh = !list.contains { $0.id == h.id }
            HabitEditSheet(habit: h, isNew: fresh, askName: fresh && h.name.isEmpty,
                           onSave: { save($0) },
                           onDelete: fresh || strictKept(h) != nil ? nil : { list.removeAll { $0.id == h.id } },
                           minMins: strictKept(h)?.mins ?? Habits.MIN_MINS)
        }
    }

    /// strict mode: a saved habit can't be deleted or made shorter
    private func strictKept(_ h: Habit) -> Habit? {
        guard state.strict.on && state.habitsActive else { return nil }
        return state.habits.list.first { $0.id == h.id }
    }

    private func save(_ h: Habit) {
        var h = h
        h.name = Habits.specific(h.name)
        guard !h.name.isEmpty else { return }
        if !h.trackSet { h.track = Habits.guessTrack(h.name) }
        if let i = list.firstIndex(where: { $0.id == h.id }) { list[i] = h }
        else if list.count < Habits.MAX { list.append(h) }
    }
}

/// one big tile: emoji + 1-3 words (green when it's theirs, with its minutes)
struct HabitTile: View {
    let emoji: String
    let label: String
    let sub: String?
    let on: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: 4) {
                Text(emoji).font(.system(size: 30)).accessibilityHidden(true)
                Text(label)
                    .font(.fredoka(18, 600))
                    .foregroundStyle(on ? .white : RC.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if let sub {
                    Text(sub)
                        .font(.fredoka(14, 600))
                        .foregroundStyle(on ? .white.opacity(0.9) : RC.ink2)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 100)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? RC.greenDeep : .white))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel([label, sub ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Adding or editing one habit: only "how long?" and "how much does it
/// earn?" (in the plan's unit; block time skips it), plus delete. A new
/// "add your own" one also asks its name, first.
struct HabitEditSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State var habit: Habit
    let isNew: Bool
    let askName: Bool
    let onSave: (Habit) -> Void
    let onDelete: (() -> Void)?
    /// strict mode: never shorter than it was
    var minMins: Int = Habits.MIN_MINS

    @State private var custom = false
    @State private var customText = ""
    @FocusState private var focus: Field?
    enum Field { case name, mins }

    private var ready: Bool {
        !habit.name.trimmingCharacters(in: .whitespaces).isEmpty && habit.mins >= max(Habits.MIN_MINS, minMins)
            && !(askName && Habits.tooVague(habit.name))
            /* "other" cleared or out of range: nothing on screen to save */
            && !(custom && (Int(customText) ?? 0) < Habits.MIN_MINS)
    }

    var body: some View {
        ZStack {
            RC.card.ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    header
                    minutesPart
                    if state.planRule.kind == "opens" || state.planRule.kind == "daily" { rewardPart }
                    buttons
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .keyboardSafe()
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("done") { focus = nil }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            custom = !Habits.LENGTHS.contains(habit.mins)
            if custom { customText = String(habit.mins) }
            if askName { focus = .name }
        }
    }

    @ViewBuilder private var header: some View {
        if askName {
            TextField("e.g. practice piano", text: $habit.name)
                .font(.fredoka(22, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .submitLabel(.done)
                .focused($focus, equals: .name)
                .padding(.horizontal, 16)
                .frame(height: 54)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                .padding(.top, 8)
            if Habits.tooVague(habit.name) {
                Text("say a bit more, like “do 10 \(habit.name.lowercased()) problems” or “practice \(habit.name.lowercased())”.")
                    .font(.fredoka(15, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Text("\(Habits.emoji(habit.name)) \(habit.name)")
                .font(.fredoka(28, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func question(_ t: String) -> some View {
        Text(t).font(.fredoka(19, 600)).foregroundStyle(RC.ink)
    }

    private var minutesPart: some View {
        let items: [ChoiceChip] = Habits.LENGTHS.filter { $0 >= minMins }.map { (m: Int) -> ChoiceChip in
            ChoiceChip(value: String(m), label: "\(m) min", say: "\(m) minutes")
        } + [ChoiceChip(value: "custom", label: "other", say: "other amount")]
        return VStack(spacing: 10) {
            question("how long?")
            if minMins > Habits.MIN_MINS {
                Text("strict mode: longer is ok, not shorter.")
                    .font(.inter(13, 600)).foregroundStyle(RC.ink2)
            }
            ChoiceChips(items: items, on: custom ? "custom" : String(habit.mins), columns: 3) { (v: String) in
                if v == "custom" {
                    custom = true
                    customText = String(habit.mins)
                    focus = .mins
                } else {
                    custom = false
                    focus = nil
                    setMins(Int(v) ?? 20)
                }
            }
            if custom {
                HStack(spacing: 8) {
                    TextField("20", text: $customText)
                        .keyboardType(.numberPad)
                        .font(.fredoka(22, 700))
                        .multilineTextAlignment(.center)
                        .focused($focus, equals: .mins)
                        .frame(width: 90, height: 50)
                        .background(Capsule().fill(Color.white))
                        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                    Text("min").font(.fredoka(18, 600)).foregroundStyle(RC.ink2)
                }
                .onChange(of: customText) { _, t in
                    let digits = String(t.filter(\.isNumber).prefix(3))
                    if digits != t { customText = digits }
                    if let m = Int(digits), m > 0 { setMins(min(Habits.MAX_MINS, m)) }
                }
                Text(customNote)
                    .font(.fredoka(14, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// what the "other" field will really save
    private var customNote: String {
        guard let m = Int(customText), m > 0 else { return "type the minutes (\(Habits.MIN_MINS)–\(Habits.MAX_MINS) min)" }
        if m > Habits.MAX_MINS { return "max is \(Habits.MAX_MINS) min, so it's \(Habits.MAX_MINS) min" }
        if m < Habits.MIN_MINS { return "at least \(Habits.MIN_MINS) min" }
        return "\(m) min"
    }

    /// Rilo's suggested reward follows the minutes until they pick one
    private func setMins(_ m: Int) {
        habit.mins = m
        if !habit.rewardSet {
            habit.rewardMins = Habits.suggestedMins(m)
            habit.rewardOpens = Habits.suggestedOpens(m)
        }
        habit.rewardMins = Habits.rewardMins(habit)
        habit.rewardOpens = Habits.rewardOpens(habit)
    }

    @ViewBuilder private var rewardPart: some View {
        VStack(spacing: 10) {
            question("how much does it earn?")
            if state.planRule.kind == "opens" && Habits.rewardOpensFit(habit.mins).isEmpty {
                Text("habits under 8 min don't earn opens.")
                    .font(.inter(13, 600)).foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
            } else if state.planRule.kind == "opens" {
                let items: [ChoiceChip] = Habits.rewardOpensFit(habit.mins).map { (o: Double) -> ChoiceChip in
                    ChoiceChip(value: String(o), label: Habits.opensText(o), say: Habits.half(o) + " extra open")
                }
                ChoiceChips(items: items, on: String(Habits.rewardOpens(habit))) { (v: String) in
                    habit.rewardOpens = Double(v) ?? 1
                    habit.rewardSet = true
                }
                Text("a bonus open is 15 min on any blocked app. up to 3 a day")
                    .font(.inter(13, 600)).foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
            } else {
                let fit: [Int] = Habits.REWARD_MINS.filter { $0 <= max(habit.mins, Habits.REWARD_MINS[0]) }
                let items: [ChoiceChip] = fit.map { (m: Int) -> ChoiceChip in
                    ChoiceChip(value: String(m), label: "+\(m) min", say: "\(m) extra minutes")
                }
                ChoiceChips(items: items, on: String(Habits.rewardMins(habit))) { (v: String) in
                    habit.rewardMins = Int(v) ?? 10
                    habit.rewardSet = true
                }
                Text("bonus scrolling time, up to 45 min a day")
                    .font(.inter(13, 600)).foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: 6) {
            PillButton(title: isNew ? "add" : "done", fill: RC.greenDeep, textColor: .white, disabled: !ready) {
                onSave(habit)
                dismiss()
            }
            if let onDelete {
                Button {
                    onDelete()
                    dismiss()
                } label: {
                    Text("delete")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(Color(hex: "#B3261E"))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.tap)
                .accessibilityLabel("delete " + habit.name)
            }
            Button { dismiss() } label: {
                Text("cancel")
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.tap)
        }
    }
}

/// one choice chip: what it saves, what it shows, what VoiceOver says
struct ChoiceChip: Hashable {
    let value: String
    let label: String
    let say: String
}

/// choice chips, centered: one row, or a grid of `columns` (so "45 min"
/// never gets squeezed on an iPhone SE)
struct ChoiceChips: View {
    let items: [ChoiceChip]
    let on: String
    var columns: Int? = nil
    let pick: (String) -> Void

    var body: some View {
        if let columns {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
                ForEach(items, id: \.value) { (c: ChoiceChip) in
                    chip(c, isOn: c.value == on)
                }
            }
        } else {
            HStack(spacing: 6) {
                ForEach(items, id: \.value) { (c: ChoiceChip) in
                    chip(c, isOn: c.value == on)
                }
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
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(isOn ? RC.greenDeep : Color.white))
                .overlay(Capsule().strokeBorder(isOn ? RC.greenDeep : RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(c.say)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

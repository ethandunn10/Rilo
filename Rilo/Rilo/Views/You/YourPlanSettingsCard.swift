import SwiftUI

/// You ▸ your plan: which blocking rule is on, in one line, and "change",
/// which opens the same cards as onboarding (PlanCards). Picking a card
/// changes the real blocking straight away (AppState.applyPlanRule).
struct YourPlanSettingsCard: View {
    @Environment(AppState.self) private var state
    @State private var open = false
    @State private var editHabits = false
    @State private var habitList: [Habit] = []
    /// the sheet came from flipping the switch on: done turns it on
    @State private var turningOn = false
    @State private var refused = false
    /// strict mode said no to switching habits off
    @State private var offRefused = false

    var body: some View {
        let kind = state.planRule.kind
        let title = PlanCards.CARDS.first { $0.kind == kind }?.title ?? "open limit"
        VStack(alignment: .leading, spacing: 8) {
            Text("your plan")
                .font(.fredoka(19, 600))
                .accessibilityAddTraits(.isHeader)
            Text(title)
                .font(.fredoka(17, 700))
                .foregroundStyle(RC.greenDeep)
            Text(state.planLine(kind))
                .font(.fredoka(15, 500))
                .foregroundStyle(RC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Button { open = true } label: {
                Text("change")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 40)
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            }
            .buttonStyle(.tap)
            .accessibilityLabel("change your plan")
            habitsRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .youCard(0.05)
        .sheet(isPresented: $open) {
            ZStack {
                SkyView(hills: .low).ignoresSafeArea()
                VStack(spacing: 16) {
                    Text("your plan")
                        .font(.fredoka(28, 700))
                        .foregroundStyle(RC.ink)
                        .padding(.top, 28)
                    PlanCards {
                        /* open limit's "edit": the per-app limits screen */
                        open = false
                        state.go(.limits)
                    }
                    Spacer(minLength: 0)
                    PillButton(title: "done", fill: RC.greenDeep, textColor: .white) { open = false }
                        .padding(.horizontal, 22)
                        .padding(.bottom, 20)
                }
            }
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $editHabits) { habitsSheet }
    }

    // MARK: habits first

    private var habitsRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider().padding(.vertical, 6)
            Toggle(isOn: Binding(get: { state.habits.on }, set: { on in
                if on && state.habits.list.isEmpty {
                    habitList = []
                    turningOn = true
                    editHabits = true
                } else if !state.setHabitsOn(on) {
                    offRefused = true
                }
            })) {
                Text("earn your scrolling")
                    .font(.fredoka(17, 700))
                    .foregroundStyle(RC.ink)
            }
            .tint(RC.greenDeep)
            Text(offRefused || (state.strict.on && state.habits.on)
                 ? "strict mode: this stays on. you can add habits or make them longer, not remove or shorten them."
                 : "your blocked apps stay locked each day till your habits are done.")
                .font(.fredoka(15, 500))
                .foregroundStyle(RC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            if !state.habits.list.isEmpty {
                Text(state.habits.list.map { "\(Habits.emoji($0.name)) \(Habits.label($0))" }.joined(separator: " · "))
                    .font(.inter(13, 600))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                habitList = state.habits.list
                turningOn = false
                editHabits = true
            } label: {
                Text(state.habits.list.isEmpty ? "add habits" : "edit habits")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 40)
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            }
            .buttonStyle(.tap)
        }
    }

    private var habitsSheet: some View {
        ZStack {
            RC.card.ignoresSafeArea()
            VStack(spacing: 14) {
                Text("your habits")
                    .font(.fredoka(26, 700))
                    .foregroundStyle(RC.ink)
                ScrollView(showsIndicators: false) {
                    HabitsEditor(list: $habitList)
                }
                .scrollDismissesKeyboard(.interactively)
                if refused {
                    Text("strict mode: you can't remove or shorten today's habits.")
                        .font(.fredoka(15, 600))
                        .foregroundStyle(Color(hex: "#C2541F"))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PillButton(title: "done", fill: RC.greenDeep, textColor: .white) {
                    guard state.setHabits(habitList) else { refused = true; return }
                    refused = false
                    if turningOn && !state.habits.list.isEmpty { state.setHabitsOn(true) }
                    if state.habits.list.isEmpty && state.habits.on { state.setHabitsOn(false) }
                    editHabits = false
                }
                Button { refused = false; editHabits = false } label: {
                    Text("cancel")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.tap)
            }
            .padding(24)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

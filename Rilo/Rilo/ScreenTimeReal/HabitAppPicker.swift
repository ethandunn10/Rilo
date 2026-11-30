import SwiftUI
import FamilyControls
import ManagedSettings

/// Habits tracked by app time (bible, duolingo, a podcast…): pick the ONE
/// app iOS should count. Only apps are kept (no categories, no websites),
/// so only real minutes in that app count (RILO_RULES.md §9).
struct HabitAppPickButton: View {
    @Environment(AppState.self) private var state
    let habitId: String
    @State private var picking = false
    @State private var selection = FamilyActivitySelection()

    var body: some View {
        Button {
            selection = RiloTokens.habitSelection(habitId)
            picking = true
        } label: {
            Text(RiloTokens.hasHabitApp(habitId) ? "change the app rilo counts" : "pick the app so rilo counts it")
                .font(.fredoka(16, 600))
                .foregroundStyle(RC.greenDeep)
                .underline()
                .frame(minHeight: 44)
        }
        .buttonStyle(.tap)
        .familyActivityPicker(isPresented: $picking, selection: $selection)
        .onChange(of: selection) { _, next in
            var sel = FamilyActivitySelection()
            /* one app only: the first one they picked */
            if let first = next.applicationTokens.first { sel.applicationTokens = [first] }
            RiloTokens.setHabitSelection(habitId, sel)
            state.habitAppPicked(habitId)
        }
    }
}

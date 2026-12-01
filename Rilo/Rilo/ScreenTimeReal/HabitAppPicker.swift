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
    @State private var note: String? = nil

    var body: some View {
        VStack(spacing: 4) {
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
            /* exactly one app (no categories, no websites), or nothing changes */
            guard next.applicationTokens.count == 1, next.categoryTokens.isEmpty, next.webDomainTokens.isEmpty,
                  let only = next.applicationTokens.first else {
                note = "pick just one app (not a category)."
                return
            }
            note = nil
            var sel = FamilyActivitySelection()
            sel.applicationTokens = [only]
            RiloTokens.setHabitSelection(habitId, sel)
            state.habitAppPicked(habitId)
        }
        if let note {
            Text(note)
                .font(.fredoka(15, 600))
                .foregroundStyle(Color(hex: "#C2541F"))
        }
        }
    }
}

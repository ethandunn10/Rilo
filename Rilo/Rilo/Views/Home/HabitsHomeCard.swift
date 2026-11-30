import SwiftUI

/// Home, habits first on: "1 of 2 done" big at the top, then one centered
/// card per habit (each opens its timer). All done: "apps open".
struct HabitsHomeCard: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let _ = state.tick
        VStack(spacing: 12) {
            Text(state.habitsProgressText)
                .font(.fredoka(30, 700))
                .foregroundStyle(state.habitsLocked ? RC.ink : RC.greenDeep)
                .accessibilityAddTraits(.isHeader)
            Text(state.habitsLocked ? "then your apps open" : "your apps are open")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink2)
            ForEach(state.habits.list) { h in
                HabitCard(habit: h, status: status(h), done: state.habitDone(h.id)) {
                    state.openHabit(h.id)
                }
            }
            if !state.habitBonusLine.isEmpty {
                Text(state.habitBonusLine)
                    .font(.fredoka(16, 700))
                    .foregroundStyle(RC.greenDeep)
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .homeCard()
    }

    private func status(_ h: Habit) -> String {
        if state.habitDone(h.id) { return "done ✓" }
        /* iOS counts it in its app: nothing to start */
        if state.habitCountedByApp(h) { return "open the app" }
        if state.habitRunning(h.id) { return "\(HabitTimerView.clock(state.habitRemaining(h.id))) left" }
        return state.habitElapsed(h.id) > 0 ? "keep going" : "start"
    }
}

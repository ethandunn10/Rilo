import SwiftUI

/// Home, habits first on: one small row per habit.
///     📖 bible · 30 min ........ ✓ done
///     🏀 basketball · 20 min .... not done
/// Tapping a "not done" row starts its timer. All done: one row,
/// "habits done ✓ apps unlocked".
struct HabitsHomeCard: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let _ = state.tick
        VStack(alignment: .leading, spacing: 0) {
            if state.habitsLocked {
                ForEach(Array(state.habits.list.enumerated()), id: \.element.id) { i, h in
                    if i > 0 { Divider().overlay(HomeView.cardLine) }
                    row(h)
                }
            } else {
                Text("habits done ✓ apps unlocked")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.greenDeep)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            }
        }
        .homeCard(v: 8, h: 16)
    }

    @ViewBuilder private func row(_ h: Habit) -> some View {
        let done = state.habitDone(h.id)
        let line = HStack(spacing: 8) {
            Text("\(Habits.emoji(h.name)) \(h.name) · \(h.mins) min")
                .font(.fredoka(16, 600))
                .foregroundStyle(RC.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            Text(status(h, done: done))
                .font(.inter(13, 700))
                .monospacedDigit()
                .foregroundStyle(done ? RC.greenDeep : RC.ink2)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        if done {
            line.accessibilityElement(children: .combine)
        } else {
            Button { state.startHabitNow(h.id) } label: { line }
                .buttonStyle(.tap)
                .accessibilityHint("starts the timer")
        }
    }

    /// "✓ done", "12:04 left", "not done"
    private func status(_ h: Habit, done: Bool) -> String {
        if done { return "✓ done" }
        if state.habitRunning(h.id) { return "\(HabitTimerView.clock(state.habitRemaining(h.id))) left" }
        return "not done"
    }
}

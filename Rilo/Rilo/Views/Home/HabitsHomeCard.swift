import SwiftUI

/// Home, habits first on: today's habits as big cards ("1 of 2 done"),
/// each one opens its timer. When they're all done: "apps unlocked".
struct HabitsHomeCard: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let _ = state.tick
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("HABITS FIRST")
                    .font(.inter(12, 700))
                    .tracking(1.2)
                    .foregroundStyle(Color(hex: "#52715A"))
                Spacer()
                Text(state.habitsProgressText)
                    .font(.fredoka(15, 700))
                    .foregroundStyle(state.habitsLocked ? RC.ink : RC.greenDeep)
            }
            Text(state.habitsLocked ? "your apps open when these are done." : "all done. your apps are open.")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(state.habits.list) { h in
                habitRow(h)
            }
            if !state.habitBonusLine.isEmpty {
                Text(state.habitBonusLine)
                    .font(.inter(13, 600))
                    .foregroundStyle(RC.greenDeep)
            }
        }
        .homeCard()
    }

    private func habitRow(_ h: Habit) -> some View {
        let done = state.habitDone(h.id)
        let running = state.habitRunning(h.id)
        let elapsed = state.habitElapsed(h.id)
        let status: String = done ? "done ✓"
            : running ? "\(HabitTimerView.clock(state.habitRemaining(h.id))) left"
            : elapsed > 0 ? "paused" : "start"
        return Button { state.openHabit(h.id) } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(done ? RC.greenDeep : RC.ink2)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(h.name)
                        .font(.fredoka(20, 700))
                        .foregroundStyle(RC.ink)
                        .strikethrough(done)
                        .lineLimit(2)
                    Text("\(h.mins) min")
                        .font(.inter(13, 600))
                        .foregroundStyle(RC.ink2)
                }
                Spacer(minLength: 8)
                Text(status)
                    .font(.fredoka(16, 700))
                    .monospacedDigit()
                    .foregroundStyle(done ? RC.greenDeep : .white)
                    .padding(.horizontal, done ? 0 : 14)
                    .frame(minHeight: 36)
                    .background(Capsule().fill(done ? Color.clear : RC.greenDeep))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel("\(h.name), \(h.mins) minutes, \(status)")
    }
}

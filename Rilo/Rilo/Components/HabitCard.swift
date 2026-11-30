import SwiftUI

/// One habit, one card, everything centered and big (Home, onboarding, the
/// shield's check-in):
///     🙏
///     read 1 chapter of your bible
///     15 min
///     counts your time in the app
///     earns +1 open                  (hidden on block time)
/// `status` is Home's button ("start", "12:04 left", "done ✓"); nil = none.
struct HabitCard: View {
    @Environment(AppState.self) private var state
    let habit: Habit
    var status: String? = nil
    var done = false
    var onTap: (() -> Void)? = nil

    var body: some View {
        if let onTap {
            Button(action: onTap) { card }
                .buttonStyle(.tap)
                .accessibilityLabel(a11y)
        } else {
            card
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(a11y)
        }
    }

    private var reward: String { state.habitRewardLine(habit) }

    private var a11y: String {
        [habit.name, "\(habit.mins) minutes", Habits.trackLine(habit.track, counted: state.habitCountedByApp(habit)), reward, status ?? ""]
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private var card: some View {
        VStack(spacing: 4) {
            Text(done ? "✅" : Habits.emoji(habit.name))
                .font(.system(size: 38))
                .accessibilityHidden(true)
            Text(habit.name)
                .font(.fredoka(23, 700))
                .foregroundStyle(RC.ink)
                .strikethrough(done)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(habit.mins) min")
                .font(.fredoka(19, 600))
                .foregroundStyle(RC.ink)
            Text(Habits.trackLine(habit.track, counted: state.habitCountedByApp(habit)))
                .font(.inter(14, 600))
                .foregroundStyle(RC.ink2)
            if !reward.isEmpty {
                Text(reward)
                    .font(.fredoka(16, 700))
                    .foregroundStyle(RC.greenDeep)
            }
            if let status {
                Text(status)
                    .font(.fredoka(18, 700))
                    .monospacedDigit()
                    .foregroundStyle(done ? RC.greenDeep : .white)
                    .padding(.horizontal, 22)
                    .frame(minHeight: 44)
                    .background(Capsule().fill(done ? Color.clear : RC.greenDeep))
                    .padding(.top, 6)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
    }
}

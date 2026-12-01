import SwiftUI

/// Home, habits on: one row per habit, everything in words (RILO_RULES §9).
///     🎹 practice piano · 20 min
///     not done yet · earns +10 min                    [start]
///     🏀 shoot hoops · 20 min
///     in progress · 18:32 left                        [open]
///     📖 read a book · 20 min
///     done ✓                                [claim +10 min]
/// A finished habit's reward waits on its row as "claim +10 min" until
/// midnight. Under the rows: what today's claimed rewards added
/// ("+10 min bonus today"), and a timer that started over because they
/// left to scroll says so on top.
struct HabitsHomeCard: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let _ = state.tick
        let allDone = !state.habitsLocked
        let claims = state.habits.list.contains { state.habitToClaim($0.id) }
        VStack(alignment: .leading, spacing: 0) {
            if let reset = state.habitResetLine {
                Text(reset)
                    .font(.fredoka(15, 600))
                    .foregroundStyle(Color(hex: "#C2541F"))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
            }
            if allDone && !claims {
                Text(state.stillLockedAfterHabits.map { "habits done ✓ · \($0)" } ?? "habits done ✓ · your apps are unlocked")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.greenDeep)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            } else {
                if !allDone {
                    Text("do these first. your blocked apps unlock when they're done.")
                        .font(.inter(13, 600))
                        .foregroundStyle(RC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                }
                ForEach(Array(state.habits.list.enumerated()), id: \.element.id) { i, h in
                    if i > 0 { Divider().overlay(HomeView.cardLine) }
                    row(h)
                }
            }
            if !state.habitBonusLine.isEmpty {
                Text(state.habitBonusLine)
                    .font(.fredoka(15, 700))
                    .foregroundStyle(RC.greenDeep)
                    .padding(.top, 6)
            }
        }
        .homeCard(v: 8, h: 16)
    }

    @ViewBuilder private func row(_ h: Habit) -> some View {
        let done = state.habitDone(h.id)
        let claim = state.habitToClaim(h.id)
        let text = VStack(alignment: .leading, spacing: 2) {
            Text("\(Habits.emoji(h.name)) \(h.name) · \(h.mins) min")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(status(h, done: done))
                .font(.inter(13, 700))
                .monospacedDigit()
                .foregroundStyle(done ? RC.greenDeep : RC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        HStack(spacing: 10) {
            text
            Spacer(minLength: 6)
            if claim {
                small("claim \(state.habitClaimText(h.id))", filled: true) {
                    state.claimHabitReward(h.id)
                    Haptics.success()
                }
            } else if !done && state.habitReady(h.id) {
                small("finish", filled: true) {
                    state.finishHabit(h.id)
                    state.openHabit(h.id)
                    Haptics.success()
                }
            } else if !done {
                small(state.habitRunning(h.id) ? "open" : state.habitElapsed(h.id) > 0 ? "keep going" : "start", filled: false) {
                    state.startHabitNow(h.id)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private func small(_ title: String, filled: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(title)
                .font(.fredoka(15, 700))
                .foregroundStyle(filled ? Color.white : RC.greenDeep)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(Capsule().fill(filled ? RC.greenDeep : Color.white))
                .overlay(Capsule().strokeBorder(RC.greenDeep, lineWidth: 2))
        }
        .buttonStyle(.tap)
    }

    /// "not done yet · earns +10 min", "in progress · 18:32 left", "done ✓"
    private func status(_ h: Habit, done: Bool) -> String {
        if done { return "done ✓" }
        let reward = state.habitRewardLine(h)
        let tail = reward.isEmpty ? "" : " · \(reward)"
        if state.habitReady(h.id) { return "time's up · tap finish" + tail }
        if state.habitRunning(h.id) {
            return "in progress · \(HabitTimerView.clock(state.habitRemaining(h.id))) left" + tail
        }
        if state.habitElapsed(h.id) > 0 {
            return "paused · \(HabitTimerView.clock(state.habitRemaining(h.id))) left" + tail
        }
        return "not done yet" + tail
    }
}

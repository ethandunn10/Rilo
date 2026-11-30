import SwiftUI
import PhotosUI

/// Habits first: one habit's timer. Rilo cheering, a big countdown, pause,
/// "i'm done" only once the time is up, and an optional proof photo (it
/// stays on the phone). The timer keeps going if they leave Rilo: it
/// counts from when it started. The last one done: "apps unlocked."
struct HabitTimerView: View {
    @Environment(AppState.self) private var state
    @State private var pick: PhotosPickerItem? = nil

    /// 20:00, 4:05
    static func clock(_ secs: Double) -> String {
        let s = Int(secs.rounded(.up))
        return "\(s / 60):\(String(format: "%02d", s % 60))"
    }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            if let h = state.habit(state.habitOpen) {
                if state.habitDone(h.id) {
                    doneView(h)
                } else if state.habitCountedByApp(h) {
                    appView(h)
                } else {
                    /* timer, and "apple health" habits for now.
                       TODO(HealthKit): when Ethan adds the HealthKit capability
                       in Xcode, "health" habits read today's workout / steps
                       minutes here (HKSampleQuery on HKWorkout + stepCount)
                       and call state.completeHabit(h) when they reach h.mins,
                       instead of the timer. Until then: Rilo's timer. */
                    timerView(h)
                }
            } else {
                VStack(spacing: 16) {
                    Text("that habit's gone.")
                        .font(.fredoka(24, 700))
                    PillButton(title: "home") { state.goTo(.home, dir: .back) }
                }
                .padding(24)
            }
        }
    }

    // MARK: the timer

    private func timerView(_ h: Habit) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date.timeIntervalSince1970 * 1000
            let running = state.habitRunning(h.id)
            let left = state.habitRemaining(h.id, now: now)
            let ready = state.habitReady(h.id, now: now)
            let started = running || state.habitElapsed(h.id, now: now) > 0
            VStack(spacing: 14) {
                BackButton { state.goTo(.home, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: state.chosenRilo, mood: ready ? "proud" : "coach", size: 140,
                         motion: running ? .jump : .idle, talks: true)
                Text(ready ? "you did it!" : running ? "you got this." : started ? "paused." : "let's go.")
                    .font(.fredoka(20, 600))
                    .foregroundStyle(RC.ink2)
                Text("\(Habits.emoji(h.name)) \(h.name)")
                    .font(.fredoka(28, 700))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(Self.clock(left))
                    .font(.fredoka(72, 700))
                    .monospacedDigit()
                    .foregroundStyle(ready ? RC.greenDeep : RC.ink)
                    .accessibilityLabel("\(Int(left.rounded(.up)) / 60) minutes \(Int(left.rounded(.up)) % 60) seconds left")
                Text(Habits.trackLine(h.track))
                    .font(.inter(14, 600))
                    .foregroundStyle(RC.ink2)
                if !ready {
                    Text("you can leave rilo. the timer keeps going.")
                        .font(.inter(13, 600))
                        .foregroundStyle(RC.ink2)
                }
                Spacer(minLength: 0)
                photoButton(h)
                if ready {
                    PillButton(title: "i'm done", fill: RC.greenDeep, textColor: .white) {
                        state.finishHabit(h.id)
                        Haptics.success()
                    }
                } else if running {
                    PillButton(title: "pause") { state.pauseHabit(h.id) }
                    PillButton(title: "i'm done", fill: RC.greenDeep, textColor: .white, disabled: true) {}
                } else {
                    PillButton(title: started ? "keep going" : "start", fill: RC.greenDeep, textColor: .white) {
                        state.startHabit(h.id)
                    }
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(28))
        }
    }

    // MARK: app time: iOS counts it, nothing to start

    private func appView(_ h: Habit) -> some View {
        VStack(spacing: 14) {
            BackButton { state.goTo(.home, dir: .back) }
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            RiloView(skin: state.chosenRilo, mood: "coach", size: 140, motion: .idle, talks: true)
            HabitCard(habit: h)
            Text("open the app and do \(h.mins) min.\nrilo counts it, even when closed.")
                .font(.fredoka(18, 600))
                .foregroundStyle(RC.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            PillButton(title: "check now", fill: RC.greenDeep, textColor: .white) {
                state.pullHabitsDoneByApp()
            }
        }
        .padding(.top, WebLayout.top(56))
        .padding(.horizontal, 24)
        .padding(.bottom, WebLayout.bottom(28))
        .onAppear { state.pullHabitsDoneByApp() }
    }

    private func photoButton(_ h: Habit) -> some View {
        PhotosPicker(selection: $pick, matching: .images) {
            Text(state.habitHasPhoto(h.id) ? "pic saved ✓ (only on your phone)" : "add a pic (optional)")
                .font(.fredoka(16, 600))
                .foregroundStyle(RC.ink)
                .underline(!state.habitHasPhoto(h.id))
                .frame(minHeight: 44)
        }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    state.saveHabitPhoto(h.id, data: data)
                }
                pick = nil
            }
        }
    }

    // MARK: done

    private func doneView(_ h: Habit) -> some View {
        let all = state.habitsLeft.isEmpty
        let next = state.habitsLeft.first
        return VStack(spacing: 16) {
            Spacer(minLength: 0)
            RiloView(skin: state.chosenRilo, mood: "proud", size: 170, motion: .jump, talks: true)
            Text(all ? "apps unlocked. you earned it." : "nice. \(h.name) is done.")
                .font(.fredoka(30, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(state.habitRewardLine(h).isEmpty ? "+\(Habits.XP) xp" : "+\(Habits.XP) xp · " + state.habitRewardLine(h).replacingOccurrences(of: "earns ", with: "earned "))
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.greenDeep)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !all {
                Text(state.habitsProgressText)
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let next {
                PillButton(title: "next: \(next.name)", fill: RC.greenDeep, textColor: .white) {
                    state.openHabit(next.id)
                }
            }
            PillButton(title: all ? "let's go" : "home", fill: all ? RC.greenDeep : RC.card,
                       textColor: all ? .white : RC.ink) {
                state.habitsJustUnlocked = false
                state.goTo(.home, dir: .back)
            }
        }
        .padding(.top, WebLayout.top(56))
        .padding(.horizontal, 24)
        .padding(.bottom, WebLayout.bottom(28))
    }
}

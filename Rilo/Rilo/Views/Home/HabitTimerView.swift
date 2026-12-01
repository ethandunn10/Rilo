import SwiftUI
import PhotosUI

/// Habits first: one habit's timer. Rilo cheering, a big countdown, pause,
/// "i'm done" only once the time is up, and an optional proof photo (it
/// stays on the phone). The timer keeps going if they leave Rilo: it
/// counts from when it started. The last one done: "apps unlocked."
struct HabitTimerView: View {
    @Environment(AppState.self) private var state
    @State private var pick: PhotosPickerItem? = nil
    /// "check now" found it not done yet
    @State private var checked = false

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
                    /* timer, and workout habits (their timer still works;
                       a workout in Apple Health checks them off too, see
                       AppState.checkHealthHabits) */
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
            /* scrolls when it doesn't fit (iPhone SE + the "count it?" card),
               fills the screen when it does */
            GeometryReader { geo in
            ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                BackButton { state.goTo(.home, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: state.chosenRilo, mood: ready ? "proud" : "coach", size: 140,
                         motion: running ? .jump : .idle, talks: true)
                if let reset = state.habitWasReset(h.id) ? state.habitResetLine : nil, !running {
                    Text(reset)
                        .font(.fredoka(18, 600))
                        .foregroundStyle(Color(hex: "#C2541F"))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(ready ? "time's up!" : running ? "you got this." : started ? "paused." : "let's go.")
                        .font(.fredoka(20, 600))
                        .foregroundStyle(RC.ink2)
                }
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
                Text(state.habitTrackLine(h))
                    .font(.inter(14, 600))
                    .foregroundStyle(RC.ink2)
                /* starting it relocked an app that was open */
                if let note = state.habitRelockNote, running {
                    Text(note)
                        .font(.fredoka(16, 600))
                        .foregroundStyle(RC.greenDeep)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !ready {
                    Text("the timer keeps going if you leave rilo.\nopening a blocked app starts it over.")
                        .font(.inter(13, 600))
                        .foregroundStyle(RC.ink2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                /* the first start: "want rilo to count it?" (once) */
                if !started && state.habitNeedsConnectAsk(h) {
                    connectCard(h)
                } else if h.track == "app" && state.realScreenTime && !started {
                    /* an app-time habit (bible, duolingo…): pick its app and iOS
                       counts the real minutes instead of the timer */
                    HabitAppPickButton(habitId: h.id)
                }
                Spacer(minLength: 0)
                photoButton(h)
                if ready {
                    PillButton(title: "i'm done", fill: RC.greenDeep, textColor: .white) {
                        state.finishHabit(h.id)
                        Haptics.success()
                    }
                } else if running {
                    /* (no see-through disabled button over the grass: say when it turns on) */
                    Text("\"i'm done\" shows up when the timer hits 0:00.")
                        .font(.fredoka(15, 600))
                        .foregroundStyle(RC.ink2)
                        .multilineTextAlignment(.center)
                    PillButton(title: "pause") { state.pauseHabit(h.id) }
                } else if !state.habitNeedsConnectAsk(h) {
                    PillButton(title: state.habitStartWord(h.id), fill: RC.greenDeep, textColor: .white) {
                        state.startHabit(h.id)
                    }
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(28))
            .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    /// "want rilo to count it for you?" the first time a habit starts:
    /// app habits pick their app (iOS counts real minutes); workout habits
    /// can connect Apple Health (asked once, never in onboarding)
    private func connectCard(_ h: Habit) -> some View {
        VStack(spacing: 10) {
            Text(h.track == "app" ? "want rilo to count it for you?" : "want rilo to check apple health?")
                .font(.fredoka(20, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
            Text(h.track == "app"
                 ? "pick the app you use to \(h.name). rilo counts your real minutes in it, so you don't need the timer."
                 : "log a \(h.mins) min workout (like on your watch) and rilo checks it off. it only reads workouts, on your phone.")
                .font(.inter(14, 600))
                .foregroundStyle(RC.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if h.track == "app" {
                HabitAppPickButton(habitId: h.id)
                    .simultaneousGesture(TapGesture().onEnded { state.habitConnectAnswered(h.id) })
            }
            if h.track == "health" {
                PillButton(title: "connect apple health") {
                    state.habitConnectAnswered(h.id)
                    Task { await state.askHealth() }
                }
            }
            PillButton(title: "use the timer", fill: RC.greenDeep, textColor: .white) {
                state.habitConnectAnswered(h.id)
                state.startHabit(h.id)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
    }

    // MARK: app time: iOS counts it, nothing to start

    private func appView(_ h: Habit) -> some View {
        VStack(spacing: 14) {
            BackButton { state.goTo(.home, dir: .back) }
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            RiloView(skin: state.chosenRilo, mood: "coach", size: 140, motion: .idle, talks: true)
            HabitCard(habit: h)
            Text("open the app and spend \(h.mins) min in it.\nrilo counts it, even when closed.")
                .font(.fredoka(18, 600))
                .foregroundStyle(RC.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HabitAppPickButton(habitId: h.id)
            if checked {
                Text("not yet. keep going in the app. rilo checks on its own.")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PillButton(title: "check now", fill: RC.greenDeep, textColor: .white) {
                state.pullHabitsDoneByApp()
                checked = !state.habitDone(h.id)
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

    // MARK: done: the reward screen

    /// Rilo celebrating, "you did it. +10 min of scrolling", one big
    /// "claim +10 min". After claiming (or with nothing to claim: block
    /// time, or today's 45 min used up): what's next.
    private func doneView(_ h: Habit) -> some View {
        let all = state.habitsLeft.isEmpty
        let next = state.habitsLeft.first
        let claim = state.habitToClaim(h.id)
        let words = state.habitClaimWords(h.id)
        return VStack(spacing: 16) {
            BackButton { state.goTo(.home, dir: .back) }
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            RiloView(skin: state.chosenRilo, mood: "proud", size: 160, motion: .jump, talks: true)
            Text(claim ? "you did it: \(h.name)"
                 : all ? (state.stillLockedAfterHabits == nil ? "apps unlocked. you earned it." : "habits done ✓")
                 : "\(h.name) ✓")
                .font(.fredoka(30, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(claim ? words : sub(h, all: all))
                .font(.fredoka(claim ? 24 : 17, claim ? 700 : 600))
                .foregroundStyle(RC.greenDeep)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !all {
                Text(state.habitsProgressText)
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink2)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 0)
            if claim {
                PillButton(title: "claim \(state.habitClaimText(h.id))", fill: RC.greenDeep, textColor: .white) {
                    state.claimHabitReward(h.id)
                    Haptics.success()
                }
            } else {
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
        }
        .padding(.top, WebLayout.top(56))
        .padding(.horizontal, 24)
        .padding(.bottom, WebLayout.bottom(28))
    }

    /// after claiming: "+15 xp · +10 min bonus today" (block time: "+15 xp";
    /// today's 45 min used up: says so)
    private func sub(_ h: Habit, all: Bool) -> String {
        var parts = ["+\(Habits.XP) xp"]
        let kind = state.planRule.kind
        let d = state.habitDay
        if (kind == "daily" && d.bonusMins >= Habits.CAP_MINS) || (kind == "opens" && d.bonusOpens >= Habits.CAP_OPENS) {
            parts.append("you've earned the most bonus for today (45 min)")
        } else if !state.habitBonusLine.isEmpty {
            parts.append(state.habitBonusLine)
        }
        if all, let why = state.stillLockedAfterHabits { parts.append(why) }
        return parts.joined(separator: " · ")
    }
}

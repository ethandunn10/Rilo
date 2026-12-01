import SwiftUI

/// Onboarding, after their estimate: "what do you want to get it down
/// to?" A slider from 30 minutes up to what they said, in 30-minute steps.
/// Rilo suggests about half (and starts the slider there); THEY pick.
struct GoalPickView: View {
    @Environment(AppState.self) private var state
    @State private var goal: Double = 2

    static let MIN: Double = 0.5

    /// capped at 8h: the daily limit can't be set above 8h (setDailyLimit),
    /// so a 9h pick ("8h+") would make the edit sheet's "+" lower it
    private var top: Double { min(8, max(1, state.time.now > 0 ? state.time.now : 4)) }
    private var suggested: Double { Self.suggest(top) }

    /// about half of their estimate, rounded to 30m, at least 30m
    static func suggest(_ estimate: Double) -> Double { max(MIN, ((estimate / 2) / 0.5).rounded() * 0.5) }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 16) {
                BackButton { state.goTo(.lifemath, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                RiloView(skin: AppState.OG_SKIN, mood: "coach", size: 150, talks: true)
                Text("how much time a day do you want on these apps?")
                    .font(.fredoka(28, 700))
                    .foregroundStyle(RC.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("all of them together, per day. i'd go with \(Plan.fmtMins(suggested * 60)).")
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.ink2)
                Text(Plan.fmtMins(goal * 60) + " a day")
                    .font(.fredoka(44, 700))
                    .monospacedDigit()
                    .foregroundStyle(RC.greenDeep)
                    .contentTransition(.numericText())
                    .animation(.easeOut(duration: 0.15), value: goal)
                Slider(value: $goal, in: Self.MIN...top, step: 0.5)
                    .tint(RC.greenDeep)
                    .accessibilityLabel("daily limit for the apps you picked")
                    .accessibilityValue(Plan.fmtMins(goal * 60))
                HStack {
                    Text("30m").font(.fredoka(14, 600))
                    Spacer()
                    Text(Plan.fmtMins(top * 60)).font(.fredoka(14, 600))
                }
                .foregroundStyle(RC.ink2)
                Spacer(minLength: 0)
                PillButton(title: "that's my limit", fill: RC.greenDeep, textColor: .white) {
                    state.goalPicked(goal)
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
        .onAppear {
            /* back here from the next screen: keep the number they picked */
            if state.navDirection == .back {
                goal = min(top, max(Self.MIN, (state.time.goal / 0.5).rounded() * 0.5))
            } else {
                goal = min(top, suggested)
            }
        }
    }
}

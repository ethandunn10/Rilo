import SwiftUI
import DeviceActivity

/// Real Screen Time onboarding, in place of "about how many hours?": their
/// REAL daily average for the last 7 days (and what it adds up to, and
/// Rilo's suggestion of about half), drawn by the RiloReport extension
/// from the phone's own Screen Time, then "what do you want to get it
/// down to?" with a slider. Rilo suggests; THEY pick the goal.
///
/// Apple never lets Rilo itself read that number (only the extension can
/// draw it), so the slider can't stop at their exact average: it runs
/// 30 minutes to 10 hours in 30-minute steps, and the real number and
/// Rilo's suggestion sit right above it.
struct GoalPickView: View {
    @Environment(AppState.self) private var state
    @State private var goal: Double = 2

    static let MIN: Double = 0.5
    static let MAX: Double = 10

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 14) {
                BackButton { state.goTo(.pickapps, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        RiloView(skin: AppState.OG_SKIN, mood: "curious", size: 110, talks: true)
                        ZStack {
                            Text("screen time loads in a few minutes")
                                .font(.fredoka(17, 600))
                                .foregroundStyle(RC.ink2)
                            DeviceActivityReport(RiloReportContext.weekAverage, filter: RiloReportContext.lastWeek)
                        }
                        .frame(height: 210)
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .sticker(fill: RC.card, radius: 26, drop: 4)

                        Text("what do you want to get it down to?")
                            .font(.fredoka(26, 700))
                            .foregroundStyle(RC.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(Plan.fmtMins(goal * 60) + " a day")
                            .font(.fredoka(40, 700))
                            .monospacedDigit()
                            .foregroundStyle(RC.greenDeep)
                            .contentTransition(.numericText())
                            .animation(.easeOut(duration: 0.15), value: goal)
                        Slider(value: $goal, in: Self.MIN...Self.MAX, step: 0.5)
                            .tint(RC.greenDeep)
                            .accessibilityLabel("daily goal")
                            .accessibilityValue(Plan.fmtMins(goal * 60))
                        HStack {
                            Text("30m").font(.fredoka(14, 600))
                            Spacer()
                            Text("10h").font(.fredoka(14, 600))
                        }
                        .foregroundStyle(RC.ink2)
                    }
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, -4)
                PillButton(title: "that's my goal", fill: RC.greenDeep, textColor: .white) {
                    state.goalPicked(goal)
                }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
        .onAppear { if state.time.goal >= Self.MIN { goal = min(Self.MAX, state.time.goal) } }
    }
}

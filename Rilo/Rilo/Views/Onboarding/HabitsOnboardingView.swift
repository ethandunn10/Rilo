import SwiftUI

/// Onboarding, right after the plan (optional): "earn your scrolling?"
/// Add 1-3 habits (or tap Rilo's ideas) and habits go on: the blocked apps
/// unlock each day once they're done, and each one earns bonus time.
/// "not now" skips it. Either way on to the paywall / home.
struct HabitsOnboardingView: View {
    @Environment(AppState.self) private var state
    @State private var list: [Habit] = []

    private var earns: Bool { state.planRule.kind == "daily" || state.planRule.kind == "opens" }

    /// block time earns no bonus (RILO_RULES §9), so it doesn't promise one
    private var subline: String {
        let unlock = "pick up to 3 things to do first. your blocked apps unlock when they're done"
        return earns ? unlock + ", and each one earns bonus time." : unlock + "."
    }

    private var ready: Bool { list.contains { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty } }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 14) {
                BackButton { state.goTo(.yourplan, dir: .back) }
                    .frame(maxWidth: .infinity, alignment: .leading)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        RiloView(skin: AppState.OG_SKIN, mood: "coach", size: 110, talks: true)
                        Text(earns ? "earn your scrolling?" : "do these first?")
                            .font(.fredoka(32, 700))
                            .foregroundStyle(RC.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(subline)
                            .font(.fredoka(17, 500))
                            .foregroundStyle(RC.ink2)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        HabitsEditor(list: $list)
                            .padding(.top, 4)
                    }
                    .padding(.bottom, 12)
                }
                .scrollDismissesKeyboard(.interactively)
                PillButton(title: "use \(list.count == 1 ? "this habit" : "these habits")", fill: RC.greenDeep, textColor: .white, disabled: !ready) {
                    state.habitsOnboardingDone(list)
                }
                Button {
                    /* "not now" really skips habits, even after coming back */
                    state.setHabitsOn(false)
                    state.habitsOnboardingDone(nil)
                } label: {
                    Text("not now")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.tap)
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(24))
        }
        .onAppear { if list.isEmpty { list = state.habits.list } }
    }
}

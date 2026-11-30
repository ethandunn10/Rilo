import SwiftUI

/// Onboarding, right after the plan (optional): "want to earn your apps
/// each day?" Add 1-3 habits (or tap Rilo's ideas) and habits first goes
/// on; "not now" skips it. Either way on to the paywall / home.
struct HabitsOnboardingView: View {
    @Environment(AppState.self) private var state
    @State private var list: [Habit] = []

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
                        Text("want to earn your apps each day?")
                            .font(.fredoka(26, 700))
                            .foregroundStyle(RC.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text("do your habits first, then your apps open. each one earns bonus time.")
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        HabitsEditor(list: $list)
                            .padding(.top, 4)
                    }
                    .padding(.bottom, 12)
                }
                .scrollDismissesKeyboard(.interactively)
                PillButton(title: "yes, habits first", fill: RC.greenDeep, textColor: .white, disabled: !ready) {
                    state.habitsOnboardingDone(list)
                }
                Button { state.habitsOnboardingDone(nil) } label: {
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

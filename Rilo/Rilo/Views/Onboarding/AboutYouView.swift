import SwiftUI

/// Onboarding: three quick things, chips plus "add your own". Rilo's
/// suggestions only ever come from these (and what they add later).
///   1. what do you like doing?        hobbies, at least 3
///   2. what are you working toward?   goals, 1 or 2
///   3. when do you scroll the most?   morning / after school / bedtime / late night
struct AboutYouView: View {
    @Environment(AppState.self) private var state
    @State private var step = 0
    @State private var typed = ""

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 14) {
                BackButton {
                    if step > 0 { step -= 1 } else { state.goTo(.goalpick, dir: .back) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        RiloView(skin: AppState.OG_SKIN, mood: "curious", size: 110, talks: true)
                        Text(title)
                            .font(.fredoka(28, 700))
                            .foregroundStyle(RC.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(sub)
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                        chips
                        if step < 2 { addOwn }
                    }
                    .padding(.horizontal, 4)
                }
                .padding(.horizontal, -4)
                PillButton(title: step == 2 ? "done" : "next", fill: RC.greenDeep, textColor: .white,
                           disabled: !ready) { next() }
            }
            .padding(.top, WebLayout.top(56))
            .padding(.horizontal, 24)
            .padding(.bottom, WebLayout.bottom(34))
        }
        .id(step)
    }

    // MARK: per step

    private var title: String {
        ["what do you like doing?", "what are you working toward?", "when do you scroll the most?"][step]
    }

    private var sub: String {
        switch step {
        case 0: return hobbies.count >= 3 ? "nice. add more if you want." : "pick at least 3 (\(hobbies.count) so far)"
        case 1: return goals.isEmpty ? "pick 1 or 2" : "\(goals.count) of 2"
        default: return "pick any that fit"
        }
    }

    private var hobbies: [String] { Profile.pickedHobbies(state.about) }
    private var goals: [String] { Profile.pickedGoals(state.about) }

    private var options: [String] {
        switch step {
        case 0: return Profile.HOBBIES + state.about.extra.hobby
        case 1: return Profile.GOALS + state.about.extra.goal
        default: return Profile.SCROLL_TIMES.map(\.label)
        }
    }

    private var ready: Bool {
        switch step {
        case 0: return hobbies.count >= 3
        case 1: return (1...2).contains(goals.count)
        default: return true
        }
    }

    private func isOn(_ label: String) -> Bool {
        if step == 2 {
            let id = Profile.SCROLL_TIMES.first { $0.label == label }?.id ?? label
            return (state.about.scrollWhen ?? []).contains(id)
        }
        return state.about.on[label] == true
    }

    private func toggle(_ label: String) {
        if step == 2 {
            let id = Profile.SCROLL_TIMES.first { $0.label == label }?.id ?? label
            var w = state.about.scrollWhen ?? []
            if w.contains(id) { w.removeAll { $0 == id } } else { w.append(id) }
            state.about.scrollWhen = w
            return
        }
        /* goals: at most 2 */
        if step == 1 && !isOn(label) && goals.count >= 2 { return }
        state.about.on[label] = !isOn(label)
    }

    private var chips: some View {
        ChipFlow(spacing: 8) {
            ForEach(options, id: \.self) { o in
                let on = isOn(o)
                Button { toggle(o) } label: {
                    Text(o)
                        .font(.fredoka(17, 600))
                        .foregroundStyle(on ? .white : RC.ink)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(on ? RC.greenDeep : .white))
                        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                }
                .buttonStyle(.tap)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var addOwn: some View {
        HStack(spacing: 8) {
            TextField(step == 0 ? "add your own, e.g. fishing" : "add your own, e.g. make varsity", text: $typed)
                .font(.fredoka(17, 600))
                .submitLabel(.done)
                .onSubmit(addTyped)
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                Button(action: addTyped) {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(RC.greenDeep))
                }
                .buttonStyle(.tap)
                .accessibilityLabel("add")
            }
        }
    }

    private func addTyped() {
        if step == 1 && goals.count >= 2 { typed = ""; return }
        state.addAbout(typed, goal: step == 1)
        typed = ""
    }

    private func next() {
        if step < 2 { step += 1 } else { state.aboutDone() }
    }
}

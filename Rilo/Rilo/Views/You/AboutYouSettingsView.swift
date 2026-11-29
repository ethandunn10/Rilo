import SwiftUI

/// You ▸ what rilo knows about you: everything Rilo uses to suggest
/// things, all editable, all on the phone. Hobbies and goals (tap to turn
/// on/off, add your own, × to delete your own), when they scroll most, and
/// how his suggestions went (👍 did it / 👎 skipped), each deletable.
struct AboutYouSettingsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var s = state
        let _ = state.followUpTick
        ZStack {
            SkyView(hills: .low).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("what rilo knows about you")
                            .font(.fredoka(26, 700))
                            .foregroundStyle(RC.ink)
                        Spacer()
                        Button("done") { dismiss() }
                            .font(.fredoka(17, 600))
                            .foregroundStyle(RC.greenDeep)
                    }
                    Text("it all stays on your phone. rilo only suggests things from here.")
                        .font(.fredoka(14, 500))
                        .foregroundStyle(RC.ink2)

                    /* tiles + details + why, the onboarding's style */
                    AboutTilesEditor()
                    FactsEditor()

                    scrollTimes
                    sources
                    suggestions
                }
                .padding(20)
            }
        }
    }

    private var scrollTimes: some View {
        let picked = state.about.scrollWhen ?? []
        return VStack(alignment: .leading, spacing: 10) {
            Text("when you scroll the most").font(.fredoka(17, 600))
            ChipFlow(spacing: 7) {
                ForEach(Profile.SCROLL_TIMES, id: \.id) { w in
                    let on = picked.contains(w.id)
                    Button {
                        state.about.scrollWhen = on ? picked.filter { $0 != w.id } : picked + [w.id]
                    } label: {
                        Text(w.label)
                            .font(.fredoka(15, 600))
                            .foregroundStyle(on ? .white : RC.ink)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 40)
                            .background(Capsule().fill(on ? RC.greenDeep : .white))
                            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                    }
                    .buttonStyle(.tap)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .youCard(0.05, fill: Color.white.opacity(0.55))
    }

    /// where the Plan tab's items come from, each one switchable
    private var sources: some View {
        let cal = state.calendar.on && state.calendarService.hasAccess
        let rem = state.remindersOn
        return VStack(alignment: .leading, spacing: 10) {
            Text("schedule sources").font(.fredoka(17, 600))
            source("calendar", "calendar", on: cal) {
                var c = state.calendar; c.on = false; state.calendarSet(c)
            }
            source("checklist", "reminders", on: rem) { state.remindersOn = false }
            Text("\(state.planItems.count) thing\(state.planItems.count == 1 ? "" : "s") you added yourself (edit them on the plan tab)")
                .font(.fredoka(14, 500))
                .foregroundStyle(RC.ink2)
            if !cal || !rem {
                Button("connect more") { dismiss(); state.go(.calendar) }
                    .font(.fredoka(15, 700))
                    .foregroundStyle(RC.greenDeep)
                    .buttonStyle(.tap)
            }
        }
        .youCard(0.08, fill: Color.white.opacity(0.55))
    }

    private func source(_ icon: String, _ name: String, on: Bool, stop: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(RC.greenDeep)
                .frame(width: 26).accessibilityHidden(true)
            Text("\(name): \(on ? "connected" : "not connected")").font(.fredoka(15, 600)).foregroundStyle(RC.ink)
            Spacer()
            if on {
                Button("stop using") { stop(); state.followUpTick += 1 }
                    .font(.fredoka(14, 700))
                    .foregroundStyle(RC.ink)
                    .buttonStyle(.tap)
            }
        }
    }

    private var suggestions: some View {
        let all = SuggestFeedback.scores.sorted { $0.value.done * 2 - $0.value.skipped > $1.value.done * 2 - $1.value.skipped }
        return VStack(alignment: .leading, spacing: 10) {
            Text("how rilo's suggestions went").font(.fredoka(17, 600))
            if all.isEmpty {
                Text("nothing yet. when you say \u{201C}ok, i'll do that\u{201D}, rilo asks later how it went.")
                    .font(.fredoka(14, 500))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(all, id: \.key) { text, score in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(text).font(.fredoka(15, 600)).foregroundStyle(RC.ink)
                        Text("👍 \(score.done)  ·  👎 \(score.skipped)")
                            .font(.fredoka(13, 500))
                            .foregroundStyle(RC.ink2)
                    }
                    Spacer(minLength: 6)
                    Button {
                        SuggestFeedback.forget(text)
                        state.followUpTick += 1
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(RC.ink)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white))
                            .overlay(Circle().strokeBorder(RC.line, lineWidth: 1.5))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel("forget \(text)")
                }
            }
        }
        .youCard(0.1, fill: Color.white.opacity(0.55))
    }
}

/// You tab row into it
struct AboutYouSettingsRow: View {
    @Environment(AppState.self) private var state
    @State private var open: Bool = {
        #if DEBUG
        return DemoSeed.flag("-openknows")
        #else
        return false
        #endif
    }()

    var body: some View {
        Button { open = true } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("what rilo knows about you").font(.fredoka(17, 600)).foregroundStyle(RC.ink)
                    Text("hobbies, goals, things you told me")
                        .font(.fredoka(13, 500))
                        .foregroundStyle(RC.ink2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 15, weight: .bold)).foregroundStyle(RC.ink2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.tap)
        .youCard(0.05)
        .sheet(isPresented: $open) { AboutYouSettingsView() }
    }
}

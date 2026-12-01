import SwiftUI

/// You ▸ what rilo knows about you: THE one page (and one store, `about`)
/// with everything Rilo knows, all editable, all on the phone:
///   - what you'd rather be doing (tiles + details)
///   - why less screen time (up to 3)
///   - things you've told rilo (chat + check-ins; ✏️ edit, ✕ delete)
///   - from your calendar (things that repeat; ✕ hides them)
///   - patterns (when and why you reach for your apps, from unlocks)
/// plus where the plan comes from and how suggestions went.
struct AboutYouSettingsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var s = state
        let _ = state.followUpTick
        ZStack {
            SkyView(hills: .low).ignoresSafeArea()
            ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("what rilo knows about you")
                            .font(.fredoka(26, 700))
                            .foregroundStyle(RC.ink)
                        Spacer()
                        /* a solid pill: readable over the sun in the sky */
                        Button { dismiss() } label: {
                            Text("done")
                                .font(.fredoka(17, 600))
                                .foregroundStyle(RC.greenDeep)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 36)
                                .background(Capsule().fill(Color.white))
                        }
                        .frame(minHeight: 44)
                    }
                    Text("it all stays on your phone. rilo uses it to suggest things.")
                        .font(.fredoka(14, 500))
                        .foregroundStyle(RC.ink2)

                    /* tiles + details + why, the onboarding's style */
                    AboutTilesEditor()
                    FactsEditor()
                        .youCard(0.06, fill: Color.white.opacity(0.55))
                        .id("facts")
                    calendarSection
                    patternsSection
                    sources
                    suggestions.id("suggestions")
                }
                .padding(20)
            }
            #if DEBUG
            /* -knowsscroll: open scrolled to "things you've told rilo" (screenshots) */
            .onAppear {
                if DemoSeed.flag("-knowsscroll") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo("facts", anchor: .top) }
                }
                if DemoSeed.flag("-knowsbottom") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { proxy.scrollTo("suggestions", anchor: .bottom) }
                }
            }
            #endif
            }
        }
    }

    /// recurring things from the calendar (if it's connected)
    @ViewBuilder
    private var calendarSection: some View {
        if state.calendar.on {
            let regulars = state.calendarRegulars
            VStack(alignment: .leading, spacing: 8) {
                Text("from your calendar").font(.fredoka(17, 600))
                if regulars.isEmpty {
                    Text("nothing that repeats yet.").font(.fredoka(14, 500)).foregroundStyle(RC.ink2)
                }
                ForEach(regulars, id: \.title) { r in
                    KnowsRow(text: r.line) { state.hideCalendarRegular(r.title) }
                }
            }
            .youCard(0.07, fill: Color.white.opacity(0.55))
        }
    }

    private var patternsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("patterns").font(.fredoka(17, 600))
            Text(state.patternLine ?? "not enough yet. after a few unlocks, you'll see when and why you reach for your apps.")
                .font(.fredoka(state.patternLine == nil ? 14 : 16, state.patternLine == nil ? 500 : 600))
                .foregroundStyle(state.patternLine == nil ? RC.ink2 : RC.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .youCard(0.075, fill: Color.white.opacity(0.55))
    }

    /// where the Plan tab's items come from, each one switchable
    private var sources: some View {
        let cal = state.calendar.on && state.calendarService.hasAccess
        let rem = state.remindersOn
        return VStack(alignment: .leading, spacing: 10) {
            Text("where your plan comes from").font(.fredoka(17, 600))
            source("calendar", "calendar", on: cal) {
                var c = state.calendar; c.on = false; state.calendarSet(c)
            }
            source("checklist", "reminders", on: rem) { state.remindersOn = false }
            Text(state.planItems.isEmpty ? "nothing you added yourself yet. add things on the plan tab."
                 : "\(state.planItems.count) thing\(state.planItems.count == 1 ? "" : "s") you added (edit them on the plan tab)")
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
        /* the 5 newest (older ones were already dropped when saved) */
        let all = Array(SuggestFeedback.recent(SuggestFeedback.scores).prefix(SuggestFeedback.KEEP))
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
                        Text("done \(score.done) time\(score.done == 1 ? "" : "s") · skipped \(score.skipped) time\(score.skipped == 1 ? "" : "s")")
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
                    Text("hobbies, goals, things you told rilo")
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
        .sheet(isPresented: $open) { AboutYouSettingsView().keyboardSafe() }
    }
}

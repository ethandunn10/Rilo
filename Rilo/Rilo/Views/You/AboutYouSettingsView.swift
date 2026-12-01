import SwiftUI

/// You ▸ what rilo knows about you: THE one page (and one store, `about`)
/// with everything Rilo knows, all editable, all on the phone:
///   - what you'd rather be doing (tiles + details)
///   - why less screen time (up to 3)
///   - things you've told rilo (chat + check-ins; ✏️ edit, ✕ delete)
///   - from your calendar (things that repeat; ✕ hides them)
///   - patterns (when they said they scroll, and what their real unlocks
///     show: time, reason, app, how long, only once there's enough data)
/// plus their name, one question when rilo knows little, where the plan
/// comes from and how suggestions went.
struct AboutYouSettingsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var nameDraft = ""
    @State private var learnText = ""
    /// what the last "rilo wants to know" answer saved
    @State private var learnGot: [String] = []
    /// questions they skipped here (this visit only)
    @State private var learnSkipped: Set<String> = []
    @State private var allSuggestions = false
    @State private var confirmRestart = false
    @State private var confirmDiary = false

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

                    nameSection
                    learnSection
                    /* tiles + details + why, the onboarding's style */
                    AboutTilesEditor()
                    FactsEditor()
                        .youCard(0.06, fill: Color.white.opacity(0.55))
                        .id("facts")
                    calendarSection
                    patternsSection
                    doSection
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

    // MARK: your name

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("your name").font(.fredoka(17, 600))
            TextField("your name", text: $nameDraft)
                .font(.fredoka(16, 600))
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .onSubmit(saveName)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .youCard(0.04, fill: Color.white.opacity(0.55))
        .onAppear { nameDraft = state.name }
        .onDisappear(perform: saveName)
    }

    private func saveName() {
        let n = String(nameDraft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(30))
        /* emptied: the old name stays (rilo always has something to call them) */
        if n.isEmpty { nameDraft = state.name } else if n != state.name { state.name = n }
    }

    // MARK: rilo wants to know (only while he knows little)

    @ViewBuilder
    private var learnSection: some View {
        if let q = state.learnQuestion, !learnSkipped.contains(q.id) {
            VStack(alignment: .leading, spacing: 8) {
                Text("rilo wants to know").font(.fredoka(17, 600))
                if !learnGot.isEmpty {
                    Text("got it: \(learnGot.joined(separator: ", "))")
                        .font(.fredoka(14, 500))
                        .foregroundStyle(RC.greenDeep)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(q.text)
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if Self.isYesNo(q.save) {
                    HStack(spacing: 8) {
                        chip("yes", on: false) { answerLearn(q, "yes") }
                        chip("no", on: false) { answerLearn(q, "no") }
                    }
                } else {
                    TextField("type it", text: $learnText)
                        .font(.fredoka(15, 600))
                        .submitLabel(.done)
                        .onSubmit { answerLearn(q, learnText) }
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Capsule().fill(Color.white))
                        .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
                }
                Button("skip") { learnSkipped.insert(q.id); learnText = "" }
                    .font(.fredoka(14, 700))
                    .foregroundStyle(RC.ink2)
                    .frame(minHeight: 44)
                    .buttonStyle(.tap)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .youCard(0.045, fill: Color.white.opacity(0.55))
        }
    }

    static func isYesNo(_ s: CheckInBank.Save) -> Bool {
        if case .yesNo = s { return true }
        return false
    }

    /// saved where it belongs (tiles, why, facts), the same as the 🌙 check-in
    private func answerLearn(_ q: CheckInBank.Question, _ raw: String) {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        learnGot = state.saveCheckInAnswer(t, save: q.save, qid: q.id)
        learnText = ""
        state.followUpTick += 1
    }

    // MARK: patterns

    /// what Rilo has seen them do (habits, plan moves), real days only
    private var doSection: some View {
        let lines = state.diaryLines
        return VStack(alignment: .leading, spacing: 8) {
            Text("from what you do").font(.fredoka(17, 600))
            if lines.isEmpty {
                Text("rilo learns from your habits and your plan. after about a week, what it notices shows up here.")
                    .font(.fredoka(14, 500))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(lines, id: \.self) { l in
                    Text(l)
                        .font(.fredoka(16, 600))
                        .foregroundStyle(RC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("start over") { confirmDiary = true }
                    .font(.fredoka(14, 700))
                    .foregroundStyle(RC.ink2)
                    .frame(minHeight: 44)
                    .buttonStyle(.tap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .youCard(0.075, fill: Color.white.opacity(0.55))
        .alert("start over?", isPresented: $confirmDiary) {
            Button("start over", role: .destructive) { state.restartDiary() }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("rilo forgets what it noticed about your habits and plan, and starts learning again from today.")
        }
    }

    private var patternsSection: some View {
        let lines = state.patterns
        let count = state.patternCheckins().count
        let when = state.about.scrollWhen ?? []
        return VStack(alignment: .leading, spacing: 8) {
            Text("patterns").font(.fredoka(17, 600))
            /* what they said (onboarding / check-in), tap to change */
            Text("when you scroll most (you said)").font(.fredoka(14, 500)).foregroundStyle(RC.ink2)
            ChipFlow(spacing: 7) {
                ForEach(0..<Profile.SCROLL_TIMES.count, id: \.self) { i in
                    let t = Profile.SCROLL_TIMES[i]
                    chip(t.label, on: when.contains(t.id)) { toggleScroll(t.id) }
                }
            }
            /* what their real unlocks show */
            Text("from your unlocks, last 14 days").font(.fredoka(14, 500)).foregroundStyle(RC.ink2)
                .padding(.top, 4)
            if lines.isEmpty {
                Text("rilo needs a few days of unlocks to spot patterns. so far: \(count) unlock\(count == 1 ? "" : "s").")
                    .font(.fredoka(14, 500))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(lines, id: \.self) { p in
                    if let app = p.app {
                        HStack(spacing: 4) {
                            Text("most unlocked:")
                            AppName(app: app)
                            Text(p.text)
                        }
                        .font(.fredoka(16, 600))
                        .foregroundStyle(RC.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    } else {
                        Text(p.text)
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("start patterns over") { confirmRestart = true }
                    .font(.fredoka(14, 700))
                    .foregroundStyle(RC.ink2)
                    .frame(minHeight: 44)
                    .buttonStyle(.tap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .youCard(0.075, fill: Color.white.opacity(0.55))
        .alert("start patterns over?", isPresented: $confirmRestart) {
            Button("start over", role: .destructive) { state.restartPatterns() }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("rilo forgets these patterns and looks only at your unlocks from now on.")
        }
    }

    private func toggleScroll(_ id: String) {
        var a = state.about
        var w = a.scrollWhen ?? []
        if w.contains(id) { w.removeAll { $0 == id } } else { w.append(id) }
        a.scrollWhen = w
        state.about = a
    }

    private func chip(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.fredoka(15, 600))
                .foregroundStyle(on ? .white : RC.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 38)
                .background(Capsule().fill(on ? RC.greenDeep : .white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
        }
        .buttonStyle(.tap)
        .accessibilityAddTraits(on ? .isSelected : [])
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
        /* the 5 newest; "see all" shows every one rilo ranks by */
        let sorted = SuggestFeedback.recent(SuggestFeedback.scores)
        let all = allSuggestions ? sorted : Array(sorted.prefix(SuggestFeedback.KEEP))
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
            if sorted.count > SuggestFeedback.KEEP {
                Button(allSuggestions ? "show less" : "see all (\(sorted.count) ideas)") { allSuggestions.toggle() }
                    .font(.fredoka(14, 700))
                    .foregroundStyle(RC.greenDeep)
                    .frame(minHeight: 44)
                    .buttonStyle(.tap)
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

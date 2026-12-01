import SwiftUI

/// Port of app/src/screens/Talk.jsx in mode="chat" (the only mode App.jsx
/// still renders): from Home, tap Rilo's chat badge. Tell him anything new —
/// a hobby, a goal — and he adds it. Typed, with tappable quick answers; the
/// onboarding questions that used to run through here are gone on the web.
///
/// Voice: the mic button shows when `SpeechInput` is available (real
/// on-device speech-to-text; DEBUG `-voice` fakes it). Hold it to talk, the
/// words stream into the field, letting go sends them. No speech (or a "no"
/// to the mic) → typing only, like the web.
///
/// DEBUG launch args (with `-screen talkchat`):
///   -talkpick "soccer,gym"   chips already tapped
///   -talkdraft "and guitar"  text already in the field
///   -talksay "a|b"           send these, one after another, on launch
///   -voice [-listening]      show the mic (and start listening at once)
struct TalkView: View {
    @Environment(AppState.self) var state
    @Environment(\.riloTheme) private var theme

    /* roughly how long one of his lines takes to land */
    static func speakMs(_ line: String) -> Int { min(1600, 450 + line.count * 16) }

    static let ASK = ChatQuestions.OPENER.text
    static let PLACEHOLDER = "type your answer…"

    @State var bubble = TalkView.ASK
    /// the question on screen (its chips are the only quick answers)
    @State var question = ChatQuestions.OPENER
    /// the follow-ups still to ask about what they said
    @State var pending: [ChatQ] = []
    @State var mood = "curious"
    @State var speaking = true
    @State var thinking = false
    @State var draft = ""
    /* quick answers tapped but not sent yet */
    @State var picked: [String] = []
    @State var listening = false
    /* he only pushes back on a shrug once */
    @State var nudged = false
    @State var timers: [Task<Void, Never>] = []
    /* the last few back-and-forths, so his brain can follow along */
    @State var chat: [ChatLine] = []
    @State var speech: SpeechInput = Speech.make(demoLines: ["i want to get into guitar and sleep more"])

    var ready: Bool { !picked.isEmpty || !draft.trimmingCharacters(in: .whitespaces).isEmpty }

    var stageState: RiloStage.StageState {
        listening ? .listening : speaking || thinking ? .talking : .idle
    }

    var body: some View {
        ZStack {
            theme.skyGradient.ignoresSafeArea()
            ThemeDecor()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    topRow
                    bubbleView.padding(.top, 12)
                    RiloStage(skin: state.chosenRilo, mood: mood, size: 210, state: stageState) {
                        if !speaking && !thinking && !listening { riloSays(bubble) }
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, WebLayout.top(54))
                .padding(.horizontal, 22)
                .padding(.bottom, 10)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        .onAppear(perform: appear)
        .onDisappear {
            timers.forEach { $0.cancel() }
            if listening { speech.stop() }
        }
    }

    private var topRow: some View {
        HStack {
            Button(action: finish) {
                Text("done")
                    .font(.fredoka(15, 600))
                    .foregroundStyle(RC.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .capsuleSticker(fill: RC.card, drop: 3)
            }
            .buttonStyle(.tap)
            Spacer()
            Color.clear.frame(width: 64, height: 1)
        }
        .frame(minHeight: 36)
    }

    /* Rilo's line */
    private var bubbleView: some View {
        Group {
            if thinking {
                /* the on-device model is answering (it gives up at 20s and
                   Rilo answers plainly, so this never hangs) */
                RiloLoader(size: 36, text: "rilo's thinking…")
            } else {
                ShrinkToFit {
                    Text(bubble)
                        .accessibilityLabel(bubble)
                        .font(.fredoka(22, 600))
                        .webLineHeight(22, 1.2)
                        .foregroundStyle(RC.ink)
                        .multilineTextAlignment(.center)
                }
            }
        }
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
            .sticker(fill: RC.card, radius: 22, drop: 4)
            .overlay(alignment: .bottom) { BubbleTail().offset(x: 1, y: 8) }
            .frame(maxWidth: 360)   // 320 content-box + padding + border
            .fixedSize(horizontal: false, vertical: true)
            .bubbleIn()
            .id(bubble)
    }

    func finish() { state.go(.home, dir: .back) }

    // MARK: timers

    func later(_ ms: Int, _ fn: @escaping () -> Void) {
        let t = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(ms))
            if !Task.isCancelled { fn() }
        }
        timers.append(t)
    }

    func riloSays(_ line: String, _ m: String? = nil) {
        bubble = line
        if let m { mood = m }
        speaking = true
        later(Self.speakMs(line)) { speaking = false }
    }

    private func appear() {
        /* after today's 🌙 check-in, chat picks up from it */
        if bubble == Self.ASK && UserDefaults.standard.string(forKey: "rilo.dailyQ") == state.dateKey {
            question = ChatQuestions.AFTER_CHECKIN
            bubble = question.text
        }
        /* settles the opening line once, on mount */
        later(1100) { speaking = false }
        /* get the on-device model loaded before they type */
        state.brain.prewarm(context: state.brainContext)
        #if DEBUG
        if let p = DemoSeed.arg("-talkpick") {
            picked = p.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if let d = DemoSeed.arg("-talkdraft") { draft = d }
        if let say = DemoSeed.arg("-talksay") {
            for (i, line) in say.split(separator: "|").enumerated() {
                later(400 + i * 3200) { answer(String(line), asTyped: true) }
            }
        }
        if DemoSeed.flag("-listening") { later(300) { startMic() } }
        #endif
    }

    // MARK: answering

    func choose(_ label: String) {
        /* an answer to a follow-up: one tap answers it */
        if question.saveAs != nil { answer(label, asTyped: true); return }
        if let i = picked.firstIndex(of: label) { picked.remove(at: i) } else { picked.append(label) }
    }

    /* everything they've chosen, in one answer. Picks skip the shrug nudge;
       anything they typed themselves still gets it. */
    func send() {
        guard ready else { return }
        let all = (picked + [draft.trimmingCharacters(in: .whitespaces)]).filter { !$0.isEmpty }
            .joined(separator: ", ")
        answer(all, asTyped: !picked.isEmpty)
    }

    func answer(_ raw: String, asTyped: Bool = false) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        /* one at a time: wait for his answer */
        guard !text.isEmpty, !thinking else { return }
        let asked = question

        /* "idk" to "what are you into?": the same question, easier, once */
        if asked.saveAs == nil && Listen.isNonAnswer(text) && !nudged {
            nudged = true
            draft = ""; picked = []
            ask(ChatQuestions.NUDGE, lead: nil, mood: "coach")
            return
        }

        if RiloSafety.isCrisis(text) {
            draft = ""; picked = []
            riloSays(RiloSafety.REPLY, "coach")
            return
        }

        /* "my dog died" / "i hate this app": a fixed kind line, nothing
           saved (not even what the model "learned"), no hobby question */
        if let line = SadNews.line(for: text) {
            draft = ""; picked = []
            pending = []
            track("talk", "chat: hard news")
            question = ChatQ(text: line)
            riloSays(line, SadNews.mood(for: text))
            return
        }

        /* "not really" to a follow-up: fine, and the rest of that
           hobby's questions are dropped (never "nice. what position…") */
        if asked.saveAs != nil, Listen.isNonAnswer(text),
           !asked.chips.contains(where: { $0.lowercased() == text.lowercased() }) {
            draft = ""; picked = []
            pending = []
            track("talk", "chat: skipped a follow-up")
            ask(ChatQuestions.MORE, lead: "no worries.", mood: "proud")
            return
        }

        /* a follow-up answered with a question, "i quit" or "i don't…"
           (not one of its chips): not an answer, so nothing is saved and
           the same question stays, with an example of what works */
        if asked.saveAs != nil, Self.notAnAnswer(text, to: asked) {
            draft = ""; picked = []
            track("talk", "chat: not an answer")
            question = asked
            riloSays(Self.didntGet(asked), "coach")
            return
        }

        thinking = true
        draft = ""
        picked = []
        track("talk", "chat")

        let context = state.brainContext
        let history = Array(chat.suffix(6))

        /* "how do i stop scrolling?" is a question for Rilo, not a goal:
           nothing is saved; a fixed answer, else the model's, else
           "didn't get that. try …" */
        if asked.saveAs == nil, Listen.isQuestion(text) {
            let task = Task { @MainActor in
                var reply = ChatHelp.answer(text)
                if reply == nil, state.brain.usesModel {
                    let turn = await state.brain.chat(text, history: history, context: context)
                    guard !Task.isCancelled else { return }
                    if !turn.reply.lowercased().hasPrefix("didn't get that") {
                        reply = ChatQuestions.cleanReaction(turn.reply, message: text)
                    }
                }
                let said = reply
                later(220) {
                    thinking = false
                    if let said {
                        chat.append(ChatLine(you: text, rilo: said))
                        if chat.count > 6 { chat.removeFirst(chat.count - 6) }
                        /* (after a kind line there's no question on screen: "what else…") */
                        ask(asked.chips.isEmpty ? ChatQuestions.MORE : asked, lead: said, mood: "coach")
                    } else {
                        question = asked
                        riloSays(ChatQuestions.LOST, "coach")
                    }
                }
            }
            timers.append(task)
            return
        }

        let task = Task { @MainActor in
            /* their answer to a follow-up, saved in THEIR words */
            var learned = ChatQuestions.fact(asked, answer: text).map { [$0] } ?? []
            var hobbies = Listen.hobbiesIn(text)
            var goals = Listen.goalsIn(text)
            var lead: String? = nil
            /* free text Rilo can't place: the on-device model may find a
               hobby or goal in it, and give a short reaction. Anything it
               adds that they didn't say is thrown out. */
            if asked.saveAs == nil && hobbies.isEmpty && goals.isEmpty {
                let turn = await state.brain.chat(text, history: history, context: context)
                guard !Task.isCancelled else { return }
                /* and nothing they said they DON'T do ("i don't play
                   basketball anymore" → not basketball) */
                hobbies = turn.hobbiesToAdd.filter { h in
                    ChatQuestions.onlyWhatTheySaid([h], message: text).count == 1 && !Listen.saysNot(h, in: text)
                }
                goals = turn.goalsToAdd.filter { g in
                    ChatQuestions.onlyWhatTheySaid([g], message: text).count == 1 && !Listen.saysNot(g, in: text)
                }
                learned += ChatQuestions.onlyWhatTheySaid(turn.learned, message: text)
                    .filter { SadNews.line(for: $0) == nil && !Listen.hasNegation($0) }
                lead = ChatQuestions.cleanReaction(turn.reply, message: text)
                /* nothing understood (no hobby, no goal, no real reaction):
                   say so, with an example, never "got it" */
                let lost = turn.reply.lowercased().hasPrefix("didn't get that") || lead == nil
                if hobbies.isEmpty && goals.isEmpty && learned.isEmpty && lost {
                    later(220) {
                        thinking = false
                        question = asked
                        riloSays(ChatQuestions.LOST, "coach")
                    }
                    return
                }
            }
            state.learn(ChatTurn(reply: "", mood: "proud", learned: learned, hobbiesToAdd: hobbies, goalsToAdd: goals))

            /* what to ask next: follow-ups about the NEW thing they said,
               else the rest of the current ones, else "what else?" */
            if asked.saveAs == nil, let h = hobbies.first {
                pending = ChatQuestions.unasked(h, known: state.about.facts + state.about.forgotten)
                lead = "nice, \(h)."
            } else if asked.saveAs == nil, let g = goals.first {
                pending = [ChatQuestions.forGoal(g)]
                lead = lead ?? "love that."
            }
            let next = pending.isEmpty ? ChatQuestions.MORE : pending.removeFirst()
            if next == ChatQuestions.MORE { lead = asked.saveAs != nil ? "got it." : lead }
            chat.append(ChatLine(you: text, rilo: next.text))
            if chat.count > 6 { chat.removeFirst(chat.count - 6) }
            later(220) {
                thinking = false
                ask(next, lead: next == ChatQuestions.MORE && lead == nil ? nil : (lead ?? "nice."), mood: "proud")
            }
        }
        timers.append(task)
    }

    /// a typed answer to a follow-up that isn't one: a question back, "i
    /// quit", "i don't…" (a tapped / typed chip always counts)
    static func notAnAnswer(_ text: String, to q: ChatQ) -> Bool {
        let t = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if q.chips.contains(where: { $0.lowercased() == t }) { return false }
        return t.contains("?") || JS.test("\\b(?:quit|don'?t|didn'?t|hate|stop|stopped)\\b", t.replacingOccurrences(of: "’", with: "'"))
    }

    /// "didn't get that. try “guard” or “forward”." (that question's own chips)
    static func didntGet(_ q: ChatQ) -> String {
        let ex = q.chips.isEmpty ? [q.hint ?? "a few words"] : Array(q.chips.prefix(2))
        return "didn't get that. try " + ex.map { "“\($0)”" }.joined(separator: " or ") + "."
    }

    /// Rilo says it: a short reaction, then the ONE question
    func ask(_ q: ChatQ, lead: String?, mood: String) {
        question = q
        let line = [lead, q.text].compactMap { $0 }.joined(separator: " ")
        riloSays(q == ChatQuestions.MORE && lead == nil ? q.text : line, mood)
    }

    // MARK: voice (only when SpeechInput is available)

    func startMic() {
        guard speech.isAvailable, !listening, !thinking else { return }
        listening = true
        speaking = false
        mood = "coach"
        speech.start(onPartial: { draft = $0 }, onFinal: { heard in
            listening = false
            let said = heard.trimmingCharacters(in: .whitespaces)
            if said.isEmpty { return }
            draft = ""
            answer(said)
        })
    }

    func stopMic() { speech.stop() }
}

/// The little square under the bubble, turned 45° so its right and bottom
/// borders make the point. Web: 16x16 content + 2px right/bottom borders.
struct BubbleTail: View {
    var fill: Color = RC.card
    var line: Color = RC.line

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Rectangle().fill(fill)
            Path { p in
                p.move(to: CGPoint(x: 17, y: 0))
                p.addLine(to: CGPoint(x: 17, y: 17))
                p.addLine(to: CGPoint(x: 0, y: 17))
            }
            .stroke(line, lineWidth: 2)
        }
        .frame(width: 18, height: 18)
        .rotationEffect(.degrees(45))
        .accessibilityHidden(true)
    }
}

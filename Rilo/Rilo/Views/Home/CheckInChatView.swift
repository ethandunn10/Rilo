import SwiftUI

/// The 🌙 check-in: Rilo gets to know them, a few questions at a time.
///   - one question at a time from CheckInBank: never one they've answered,
///     and not the same topic as last time
///   - after an answer, 1–2 follow-ups that use what they said
///     ("basketball" → "do you have a hoop at home?")
///   - chips only when they fit the question (hobbies, the why, scroll
///     times, yes / no); otherwise just the text bar + hold to talk
///   - no repeating their answer back: the next question comes instead
///   - at most 4 questions, then "here's what i got:" and "done"
/// Everything is saved as it's answered (AppState.saveCheckInAnswer).
/// The text bar sits right above the keyboard; Rilo shrinks while typing.
struct CheckInChatView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    /// opened as a sheet (Home's 🌙) or as a screen (a reminder)
    var inSheet = true

    struct Prompt: Equatable {
        var id: String
        var text: String
        var chips: CheckInBank.Chips
        var save: CheckInBank.Save
        /// a bank question (its topic decides the follow-ups); nil = a follow-up
        var bankId: String?
        var topic: String?

        static func == (a: Prompt, b: Prompt) -> Bool { a.id == b.id }
    }

    static let MAX_QUESTIONS = 4

    @State private var prompt: Prompt? = nil
    @State private var queue: [Prompt] = []
    @State private var asked = 0
    @State private var shown: Set<String> = []
    @State private var learned: [String] = []
    @State private var firstTopic: String? = nil
    @State private var done = false
    /// they shared hard news ("my dog died"): his kind line instead of
    /// "here's what i got" (nothing was saved)
    @State private var kindLine: String? = nil
    @State private var text = ""
    @FocusState private var typing: Bool
    @State private var speech: SpeechInput = Speech.make(demoLines: ["basketball and drawing"])
    @State private var listening = false

    var body: some View {
        ZStack {
            SkyView(hills: .low).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        Spacer()
                        Button(done ? "close" : "later") { close(save: false) }
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                            .buttonStyle(.tap)
                    }
                    RiloView(skin: state.chosenRilo, mood: done ? (kindLine == nil ? "proud" : "letdown") : "curious",
                             size: typing ? 64 : 130, talks: !typing)
                        .animation(.easeOut(duration: 0.2), value: typing)
                    if done { summary } else if let prompt { question(prompt) }
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        /* the text bar rides right above the keyboard */
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !done && prompt != nil { inputBar }
        }
        .onAppear {
            start()
            #if DEBUG
            /* -checkinsay "a|b|c": answer in turn (screenshots / restart test);
               -checkinstop N stops after N answers; -checkintype "x" leaves
               the keyboard up with x typed */
            if let say = DemoSeed.arg("-checkinsay") {
                let stop = DemoSeed.arg("-checkinstop").flatMap(Int.init) ?? 99
                for (i, line) in say.split(separator: "|").prefix(stop).enumerated() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2 + Double(i) * 1.6) { answer(String(line)) }
                }
            }
            if let t = DemoSeed.arg("-checkintype") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { text = t; typing = true }
            }
            #endif
        }
    }

    // MARK: the question

    private func question(_ p: Prompt) -> some View {
        VStack(spacing: 14) {
            Text(p.text)
                .font(.fredoka(typing ? 22 : 26, 700))
                .foregroundStyle(RC.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .id(p.id)
                .transition(.opacity)
            chips(p)
            Text("\(min(asked + 1, Self.MAX_QUESTIONS)) of \(Self.MAX_QUESTIONS)")
                .font(.fredoka(13, 600))
                .foregroundStyle(RC.ink2)
        }
    }

    @ViewBuilder
    private func chips(_ p: Prompt) -> some View {
        let options: [String] = {
            switch p.chips {
            case .none: return []
            case .hobby: return AboutModel.TILES.filter { $0.id != "other" }.map(\.label)
            case .sport: return CheckInBank.SPORTS
            case .goal: return AboutModel.WHYS
            case .scroll: return Profile.SCROLL_TIMES.map(\.label)
            case .yesno: return ["yes", "no"]
            }
        }()
        if !options.isEmpty {
            ChipFlow(spacing: 8) {
                ForEach(options, id: \.self) { o in
                    Button { answer(o) } label: {
                        Text(o)
                            .font(.fredoka(17, 600))
                            .foregroundStyle(RC.ink)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(Capsule().fill(Color.white))
                            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                    }
                    .buttonStyle(.tap)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("type it", text: $text, axis: .vertical)
                .font(.fredoka(17, 600))
                .lineLimit(1...3)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit { answer(text) }
                .returnSends($text) { answer(text) }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
            if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                Button { answer(text) } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(RC.greenDeep))
                }
                .buttonStyle(.tap)
                .accessibilityLabel("send")
            } else if speech.isAvailable {
                /* hold to talk: the words land in the bar, letting go sends */
                Image(systemName: listening ? "waveform" : "mic.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(listening ? RC.ink : RC.greenDeep))
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            guard !listening else { return }
                            listening = true
                            speech.start(onPartial: { text = $0 }, onFinal: { heard in
                                listening = false
                                if !heard.isEmpty { answer(heard) }
                            })
                        }
                        .onEnded { _ in speech.stop() })
                    .accessibilityLabel("hold to talk")
            }
            Button("skip") { skip() }
                .font(.fredoka(15, 600))
                .foregroundStyle(RC.ink2)
                .buttonStyle(.tap)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(RC.card.opacity(0.96).ignoresSafeArea(edges: .bottom))
    }

    // MARK: here's what i got

    private var summary: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(kindLine ?? "here's what i got:")
                .font(.fredoka(26, 700))
                .foregroundStyle(RC.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if learned.isEmpty && kindLine == nil {
                Text("nothing new today. that's ok.")
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.ink2)
            }
            ForEach(learned, id: \.self) { l in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(RC.greenDeep)
                    Text(l).font(.fredoka(17, 600)).foregroundStyle(RC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            PillButton(title: "done", fill: RC.greenDeep, textColor: .white) { close(save: true) }
                .padding(.top, 6)
            Text(learned.isEmpty ? "come talk to me anytime." : "change any of it in you ▸ what rilo knows.")
                .font(.fredoka(16, 600))
                .foregroundStyle(RC.ink2)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: the flow

    private func start() {
        guard prompt == nil, !done else { return }
        if let q = CheckInBank.next(about: state.about, avoidTopic: state.about.lastQTopic) {
            firstTopic = q.topic
            show(Prompt(id: q.id, text: q.text, chips: q.chips, save: q.save, bankId: q.id, topic: q.topic))
        } else {
            done = true
        }
    }

    private func show(_ p: Prompt) {
        shown.insert(p.id)
        withAnimation(.easeOut(duration: 0.2)) { prompt = p }
    }

    private func answer(_ raw: String) {
        guard let p = prompt else { return }
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        text = ""
        /* hard news / a complaint: nothing saved, no more questions today,
           just a kind line */
        if let line = SadNews.line(for: t) {
            _ = state.saveCheckInAnswer(t, save: p.save, qid: p.id)
            kindLine = line
            finish()
            return
        }
        /* saved right away (not repeated back): the next question instead */
        learned += state.saveCheckInAnswer(t, save: p.save, qid: p.id)
        /* "not really" / "i don't have any": nothing to follow up on
           (a yes/no question's "no" still moves on the same way) */
        if let id = p.bankId, let q = CheckInBank.ALL.first(where: { $0.id == id }),
           !Listen.isNonAnswer(t) || AppState.isYes(t) {
            var more = CheckInBank.followUps(for: t, about: state.about).map {
                Prompt(id: $0.id, text: $0.text, chips: $0.chips, save: $0.save, bankId: nil, topic: nil)
            }
            if more.isEmpty, let f = CheckInBank.topicFollowUp(q) {
                more = [Prompt(id: f.id, text: f.text, chips: f.chips, save: f.save, bankId: nil, topic: nil)]
            }
            /* never one already answered here, in chat, or deleted */
            queue += more.filter {
                !state.about.answeredQs.contains($0.id) && !shown.contains($0.id) && !CheckInBank.known($0.save, state.about)
            }.prefix(2)
        }
        advance()
    }

    private func skip() {
        text = ""
        if let p = prompt, let id = p.bankId { shown.insert(id) }
        advance()
    }

    private func advance() {
        asked += 1
        guard asked < Self.MAX_QUESTIONS else { finish(); return }
        /* (prompt?.topic is nil on a follow-up: then the check-in's first topic is avoided) */
        if !queue.isEmpty {
            show(queue.removeFirst())
        } else if let q = CheckInBank.next(about: state.about, avoidTopic: prompt?.topic ?? firstTopic, skipping: shown) {
            show(Prompt(id: q.id, text: q.text, chips: q.chips, save: q.save, bankId: q.id, topic: q.topic))
        } else {
            finish()
        }
    }

    private func finish() {
        typing = false
        withAnimation(.easeOut(duration: 0.25)) { done = true; prompt = nil }
    }

    private func close(save: Bool) {
        if save || done { state.finishCheckIn(topic: firstTopic) }
        if inSheet { dismiss() } else { state.go(.home, dir: .back) }
    }
}

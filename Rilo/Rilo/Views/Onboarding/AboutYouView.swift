import SwiftUI

/// Onboarding ▸ about you. Rilo's suggestions only ever come from these
/// (IdeaBank), and from what they add later.
///   1. what would you rather be doing?   12 big tiles, pick 1–5
///   2. a quick follow-up per tile        pick up to 3, then "next" (or
///      "skip" with none picked); sports: which ones, then "can you
///      practice at home?"
///   3. why do you want less screen time? up to 3 tiles (✏️ other → typed)
/// (round 10: "when do you scroll the most?" isn't asked any more; the
/// patterns come from real unlock times instead)
struct AboutYouView: View {
    @Environment(AppState.self) private var state
    @State private var step: Int = {
        #if DEBUG
        /* DEBUG -aboutstep N: open on that step (screenshots) */
        return DemoSeed.arg("-aboutstep").flatMap(Int.init) ?? 0
        #else
        return 0
        #endif
    }()
    /// which follow-up card (index into `followUps`) and, for sports, its
    /// second question
    @State private var card = 0
    @State private var askHome = false
    #if DEBUG
    @State private var typingOther = DemoSeed.arg("-abouttype") == "other"
    @State private var typingWhy = DemoSeed.arg("-abouttype") == "why"
    #else
    @State private var typingOther = false
    @State private var typingWhy = false
    #endif
    @State private var typed = ""
    /// a follow-up's ✏️ other is open (type your own answer)
    @State private var typingDetail = false
    /// emojis Apple's model picked for typed "other" boxes (shown as they come in)
    @State private var emojis: [String: String] = [:]
    @FocusState private var fieldFocused: Bool

    static let MAX_TILES = 5

    private var about: About { state.about }
    /// what they typed under "other", one box each
    private var others: [String] {
        (about.details["other"] ?? []).filter { $0 != "other" }
    }
    /// tiles + typed boxes picked (max 5)
    private var picks: Int { about.tiles.filter { $0 != "other" }.count + others.count }
    private var atMax: Bool { picks >= Self.MAX_TILES }

    private var followUps: [AboutModel.Tile] {
        about.tiles.compactMap(AboutModel.tile).filter { !$0.options.isEmpty }
    }

    var body: some View {
        ZStack {
            SkyView(hills: .low)
            VStack(spacing: 12) {
                BackButton(action: back)
                    .frame(maxWidth: .infinity, alignment: .leading)
                RiloView(skin: AppState.OG_SKIN, mood: "curious", size: step == 0 ? 80 : 110, talks: true)
                /* scrolls, so a typed "other" field is never under the
                   keyboard (it scrolls itself into view when focused) */
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        Group {
                            switch step {
                            case 0: tilesStep
                            case 1: followUpStep
                            default: whyStep
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: fieldFocused) { _, on in
                        guard on else { return }
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(350))
                            withAnimation { proxy.scrollTo("typed-field", anchor: .bottom) }
                        }
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
                if step != 1 {
                    PillButton(title: step == 2 ? "done" : "next", fill: RC.greenDeep, textColor: .white,
                               disabled: !ready, action: next)
                } else if card < followUps.count {
                    /* multi pick: they say when they're done (no timer that
                       can jump a slow tapper); single pick: a way past it */
                    if followUps[card].multi && !askHome && (pickedCount(followUps[card]) > 0 || (typingDetail && hasTyped)) {
                        PillButton(title: "next", fill: RC.greenDeep, textColor: .white, action: { done(followUps[card]) })
                    } else {
                        Button("skip") { advance() }
                            .font(.fredoka(17, 600))
                            .foregroundStyle(RC.ink)
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .buttonStyle(.tap)
                    }
                }
            }
            .padding(.top, WebLayout.top(52))
            .padding(.horizontal, 20)
            .padding(.bottom, WebLayout.bottom(34))
        }
        .onAppear {
            /* back from the plan: open on the "why" step they left from */
            if state.navDirection == .back && !about.whys.isEmpty { step = 2 }
        }
    }

    // MARK: 1. tiles

    private var tilesStep: some View {
        VStack(spacing: 10) {
            title("what would you rather be doing?")
            sub(atMax ? "that's \(Self.MAX_TILES). tap one to unpick it" : "pick up to \(Self.MAX_TILES)")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(AboutModel.TILES, id: \.id) { t in
                    /* ✏️ other never turns green itself: what they type
                       becomes its own box below */
                    tileButton(emoji: t.emoji, label: t.label, on: t.id != "other" && about.tiles.contains(t.id)) {
                        toggleTile(t.id)
                    }
                }
                ForEach(others, id: \.self) { w in
                    tileButton(emoji: emojis[w] ?? HobbyEmoji.get(w), label: w, on: true) { removeOther(w) }
                }
            }
            if typingOther && !atMax {
                textField("what else? e.g. fishing", save: saveOther)
            }
        }
    }

    private func tileButton(emoji: String, label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(emoji).font(.system(size: 30))
                Text(label)
                    .font(.fredoka(15, 600))
                    .foregroundStyle(on ? .white : RC.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, minHeight: 82)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? RC.greenDeep : .white))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// a typed "other" → its own green box (with an emoji), field closes
    private func saveOther(_ w: String) {
        guard !atMax else { typingOther = false; return }
        var a = state.about
        var d = (a.details["other"] ?? []).filter { $0 != "other" }
        if !d.contains(w) { d.append(w) }
        a.details["other"] = d
        if !a.tiles.contains("other") { a.tiles.append("other") }
        state.about = a
        typingOther = false
        fieldFocused = false
        Task { @MainActor in
            if let e = await HobbyEmoji.smart(w) { emojis[w] = e }
        }
    }

    private func removeOther(_ w: String) {
        var a = state.about
        let d = (a.details["other"] ?? []).filter { $0 != "other" && $0 != w }
        if d.isEmpty {
            a.details["other"] = nil
            a.tiles.removeAll { $0 == "other" }
        } else {
            a.details["other"] = d
        }
        state.about = a
    }

    private func saveWhy(_ w: String) {
        var a = state.about
        if a.whys.count < About.MAX_WHYS && !a.whys.contains(w) { a.whys.append(w) }
        state.about = a
        typingWhy = false
    }

    /// typed but not saved with the ✓ yet
    private var hasTyped: Bool { !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func toggleTile(_ id: String) {
        /* ✏️ other: opens / closes the box to type in (if there's room) */
        if id == "other" {
            if typingOther { typingOther = false; typed = "" } else if !atMax { typingOther = true }
            return
        }
        var a = state.about
        if a.tiles.contains(id) {
            a.tiles.removeAll { $0 == id }
            a.details[id] = nil
        } else {
            guard !atMax else { return }
            a.tiles.append(id)
            /* the 5th pick: no "what else?" box left open */
            if picks + 1 >= Self.MAX_TILES { typingOther = false; typed = "" }
        }
        state.about = a
    }

    // MARK: 2. follow-ups (single pick moves on; multi pick has "next")

    @ViewBuilder
    private var followUpStep: some View {
        if card < followUps.count {
            let t = followUps[card]
            VStack(spacing: 14) {
                Text("\(t.emoji) \(t.label)")
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.ink2)
                if askHome {
                    title("can you practice at home?")
                    OptionTiles(options: [.init(id: "yes", label: "yes", emoji: "👍"), .init(id: "no", label: "no", emoji: "👎")],
                                picked: { _ in false }, onTap: { setHome($0 == "yes") })
                } else {
                    title(t.ask)
                    if t.multi && t.options.count > AboutModel.MAX_PICKS { sub(pickedCount(t) >= AboutModel.MAX_PICKS ? "that's 3. tap one to unpick it" : "pick up to \(AboutModel.MAX_PICKS)") }
                    let customs = customDetails(t)
                    let total = t.options.count + customs.count
                    OptionTiles(options: t.options.map { .init(id: $0, label: $0, emoji: OptionTiles.emoji($0)) }
                                    + customs.map { .init(id: $0, label: $0, emoji: emojis[$0] ?? HobbyEmoji.get($0)) },
                                columns: total <= 3 ? total : (total == 4 ? 2 : 3),
                                picked: { $0 == "other" ? typingDetail : (about.details[t.id] ?? []).contains($0) },
                                onTap: { pick($0, in: t) })
                    if typingDetail && pickedCount(t) < AboutModel.MAX_PICKS {
                        textField("type your own", save: { saveDetail($0, in: t) })
                    }
                }
                Text("\(card + 1) of \(followUps.count)")
                    .font(.fredoka(14, 600))
                    .foregroundStyle(RC.ink2)
            }
            .id("\(t.id)-\(askHome)")
            .transition(.opacity)
        }
    }

    /// what they typed on this follow-up (their own boxes, next to the options)
    private func customDetails(_ t: AboutModel.Tile) -> [String] {
        (about.details[t.id] ?? []).filter { !t.options.contains($0) && $0 != AboutModel.HOME_PRACTICE }
    }

    /// their own answer: added next to what they picked (never replaces
    /// it). The same thing as an option ("running") just picks that option.
    private func saveDetail(_ w: String, in t: AboutModel.Tile) {
        var a = state.about
        var d = (a.details[t.id] ?? []).filter { $0 != "other" }
        var word = w
        if let hit = AboutModel.WORDS[w], hit.0 == t.id, let same = hit.1 { word = same }
        if !d.contains(word) {
            guard pickedCount(t) < AboutModel.MAX_PICKS else { typingDetail = false; return }
            if t.id == "videos" && word == "both" { d.removeAll { $0 == "filming" || $0 == "editing" } }
            d.append(word)
        }
        a.details[t.id] = d
        state.about = a
        typingDetail = false
        fieldFocused = false
        if !t.options.contains(word) {
            Task { @MainActor in
                if let e = await HobbyEmoji.smart(word) { emojis[word] = e }
            }
        }
    }

    private func pick(_ option: String, in t: AboutModel.Tile) {
        /* ✏️ other: open / close the box to type in */
        if option == "other" {
            withAnimation(.easeOut(duration: 0.2)) { typingDetail.toggle() }
            if !typingDetail { typed = "" }
            return
        }
        /* one of their own: tap to take it off */
        if !t.options.contains(option) {
            var a = state.about
            a.details[t.id]?.removeAll { $0 == option }
            state.about = a
            return
        }
        var a = state.about
        var d = a.details[t.id] ?? []
        if t.multi {
            /* videos: "both" OR filming / editing, never both kinds at once */
            if t.id == "videos" && !d.contains(option) {
                if option == "both" { d.removeAll { $0 == "filming" || $0 == "editing" } } else { d.removeAll { $0 == "both" } }
            }
            if d.contains(option) { d.removeAll { $0 == option } }
            else if pickedCount(t) < AboutModel.MAX_PICKS { d.append(option) }
            else { return }
            a.details[t.id] = d
            state.about = a
            return
        }
        /* one answer per tile (sports keeps its "practice at home") */
        d.removeAll { t.options.contains($0) }
        d.append(option)
        a.details[t.id] = d
        state.about = a
        if t.id == "sports" { withAnimation(.easeOut(duration: 0.2)) { askHome = true } } else { advance() }
    }

    /// how many of this tile's options they picked (not "practice at home")
    private func pickedCount(_ t: AboutModel.Tile) -> Int {
        (about.details[t.id] ?? []).filter { $0 != AboutModel.HOME_PRACTICE && $0 != "other" }.count
    }

    /// "next" on a multi pick: sports asks "practice at home?" first
    private func done(_ t: AboutModel.Tile) {
        /* typed but not ✓'d yet still counts */
        if typingDetail && hasTyped { commit { saveDetail($0, in: t) } }
        if t.id == "sports" { withAnimation(.easeOut(duration: 0.2)) { askHome = true } } else { advance() }
    }

    private func setHome(_ yes: Bool) {
        var a = state.about
        var d = a.details["sports"] ?? []
        d.removeAll { $0 == AboutModel.HOME_PRACTICE }
        if yes { d.append(AboutModel.HOME_PRACTICE) }
        a.details["sports"] = d
        state.about = a
        advance()
    }

    private func advance() {
        typingDetail = false
        typed = ""
        withAnimation(.easeOut(duration: 0.2)) {
            askHome = false
            if card + 1 < followUps.count { card += 1 } else { card = 0; step = 2 }
        }
    }

    // MARK: 3. why (up to 3, tiles like the hobbies)

    private var whyStep: some View {
        VStack(spacing: 10) {
            title("why do you want less screen time?")
            sub("pick up to 3")
            WhyTiles(columns: 3, onOther: { withAnimation(.easeOut(duration: 0.2)) { typingWhy.toggle() } })
            if typingWhy {
                /* no outer .id here: it would replace textField's own
                   "typed-field" id and break the scroll above the keyboard */
                textField("your own reason", save: saveWhy)
            }
        }
    }

    // MARK: moving

    private var ready: Bool {
        switch step {
        case 0: return picks > 0 || (typingOther && hasTyped)
        case 2: return !about.whys.isEmpty || (typingWhy && hasTyped)
        default: return true
        }
    }

    private func next() {
        /* text in the "other" field they didn't ✓ yet still counts */
        if step == 0 && typingOther && hasTyped { commit(saveOther) }
        if step == 2 && typingWhy && hasTyped { commit(saveWhy) }
        switch step {
        case 0:
            card = 0
            askHome = false
            withAnimation(.easeOut(duration: 0.2)) { step = followUps.isEmpty ? 2 : 1 }
        case 2: state.aboutDone()
        default: withAnimation(.easeOut(duration: 0.2)) { step += 1 }
        }
    }

    private func back() {
        withAnimation(.easeOut(duration: 0.2)) {
            switch step {
            case 0: state.goTo(.connect, dir: .back)
            case 1:
                typingDetail = false
                typed = ""
                if askHome { askHome = false } else if card > 0 { card -= 1 } else { step = 0 }
            case 2:
                if followUps.isEmpty { step = 0 } else { card = followUps.count - 1; step = 1 }
            default: step -= 1
            }
        }
    }

    // MARK: pieces

    private func title(_ s: String) -> some View {
        Text(s)
            .font(.fredoka(26, 700))
            .foregroundStyle(RC.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func sub(_ s: String) -> some View {
        Text(s).font(.fredoka(16, 600)).foregroundStyle(RC.ink2)
    }

    private func textField(_ placeholder: String, save: @escaping (String) -> Void) -> some View {
        HStack(spacing: 8) {
            TextField(placeholder, text: $typed)
                .focused($fieldFocused)
                .font(.fredoka(17, 600))
                .submitLabel(.done)
                .onSubmit { commit(save) }
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                Button { commit(save) } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(RC.greenDeep))
                }
                .buttonStyle(.tap)
                .accessibilityLabel("save")
            }
        }
        .id("typed-field")
        .onAppear { fieldFocused = true }
    }

    private func commit(_ save: (String) -> Void) {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !t.isEmpty else { return }
        save(t)
        typed = ""
    }
}

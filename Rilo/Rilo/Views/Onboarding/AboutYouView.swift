import SwiftUI

/// Onboarding ▸ about you. Rilo's suggestions only ever come from these
/// (IdeaBank), and from what they add later.
///   1. what would you rather be doing?   12 big tiles, pick 1–5
///   2. a quick follow-up per tile        1–2 taps each, moves on by itself
///      (sports → which, then "can you practice at home?")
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
    @FocusState private var fieldFocused: Bool
    /// multi-pick follow-ups move on after a short pause with no new tap
    @State private var multiTick = 0

    static let MAX_TILES = 5

    private var about: About { state.about }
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
                }
            }
            .padding(.top, WebLayout.top(52))
            .padding(.horizontal, 20)
            .padding(.bottom, WebLayout.bottom(34))
        }
    }

    // MARK: 1. tiles

    private var tilesStep: some View {
        VStack(spacing: 10) {
            title("what would you rather be doing?")
            sub("pick up to \(Self.MAX_TILES)")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(AboutModel.TILES, id: \.id) { t in
                    let on = about.tiles.contains(t.id)
                    Button { toggleTile(t.id) } label: {
                        VStack(spacing: 4) {
                            Text(t.emoji).font(.system(size: 30))
                            Text(t.label)
                                .font(.fredoka(15, 600))
                                .foregroundStyle(on ? .white : RC.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 82)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(on ? RC.greenDeep : .white))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel(t.label)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            if typingOther || about.tiles.contains("other") {
                textField("what else? e.g. fishing") {
                    var a = state.about
                    a.details["other"] = [$0]
                    AboutModel.add(&a, tile: "other", detail: nil)
                    state.about = a
                }
            }
        }
    }

    private func toggleTile(_ id: String) {
        var a = state.about
        if a.tiles.contains(id) {
            a.tiles.removeAll { $0 == id }
            a.details[id] = nil
            if id == "other" { typingOther = false; typed = "" }
        } else {
            if id == "other" && typingOther { typingOther = false; typed = ""; return }
            guard a.tiles.count < Self.MAX_TILES else { return }
            if id == "other" { typingOther = true; return }
            a.tiles.append(id)
        }
        state.about = a
    }

    // MARK: 2. follow-ups (no confirm buttons: they move on by themselves)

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
                    HStack(spacing: 10) {
                        chip("yes", on: false) { setHome(true) }
                        chip("no", on: false) { setHome(false) }
                    }
                } else {
                    title(t.ask)
                    if t.multi { sub("pick any") }
                    ChipFlow(spacing: 8) {
                        ForEach(t.options, id: \.self) { o in
                            chip(o, on: (about.details[t.id] ?? []).contains(o)) { pick(o, in: t) }
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                Text("\(card + 1) of \(followUps.count)")
                    .font(.fredoka(14, 600))
                    .foregroundStyle(RC.ink2)
            }
            .id("\(t.id)-\(askHome)")
            .transition(.opacity)
            .task(id: multiTick) {
                guard t.multi, multiTick > 0 else { return }
                try? await Task.sleep(for: .seconds(1.3))
                if !Task.isCancelled { advance() }
            }
        }
    }

    private func pick(_ option: String, in t: AboutModel.Tile) {
        var a = state.about
        var d = a.details[t.id] ?? []
        if t.multi {
            if d.contains(option) { d.removeAll { $0 == option } } else { d.append(option) }
            a.details[t.id] = d
            state.about = a
            multiTick += 1
            return
        }
        /* one answer per tile (sports keeps its "practice at home") */
        d.removeAll { t.options.contains($0) }
        d.append(option)
        a.details[t.id] = d
        state.about = a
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
        withAnimation(.easeOut(duration: 0.2)) {
            askHome = false
            multiTick = 0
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
                textField("your own reason") { w in
                    var a = state.about
                    if a.whys.count < About.MAX_WHYS && !a.whys.contains(w) { a.whys.append(w) }
                    state.about = a
                    typingWhy = false
                }
                .id("why-field")
            }
        }
    }

    // MARK: moving

    private var ready: Bool {
        switch step {
        case 0: return !about.tiles.isEmpty
        case 2: return !about.whys.isEmpty
        default: return true
        }
    }

    private func next() {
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

    private func chip(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.fredoka(18, 600))
                .foregroundStyle(on ? .white : RC.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .background(Capsule().fill(on ? RC.greenDeep : .white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityAddTraits(on ? .isSelected : [])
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

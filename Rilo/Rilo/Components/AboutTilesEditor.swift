import SwiftUI

/// What Rilo knows, in the onboarding's tile style, all editable: the 12
/// tiles (tap to turn on / off), each picked tile's details (tap to turn
/// on / off; "other" ones have ×), "practice at home" for sports, and the
/// one "why" (or their own). Used on You ▸ what rilo knows about you.
struct AboutTilesEditor: View {
    @Environment(AppState.self) private var state
    @State private var typed = ""
    @State private var typedWhy = ""
    /// the tile whose "other" field is open (sports, music, building)
    @State private var otherFor: String? = nil
    @State private var typedDetail = ""

    var body: some View {
        let a = state.about
        VStack(alignment: .leading, spacing: 14) {
            Text("what you'd rather be doing").font(.fredoka(17, 600))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(AboutModel.TILES, id: \.id) { t in
                    let on = a.tiles.contains(t.id)
                    Button { toggleTile(t.id) } label: {
                        VStack(spacing: 2) {
                            Text(t.emoji).font(.system(size: 22))
                            Text(t.label).font(.fredoka(12, 600)).foregroundStyle(on ? .white : RC.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(on ? RC.greenDeep : .white))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(RC.line, lineWidth: 1.5))
                    }
                    .buttonStyle(.tap)
                    .accessibilityLabel(t.label)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            ForEach(a.tiles, id: \.self) { id in
                if let t = AboutModel.tile(id) { details(t, a) }
            }
            Text("why less screen time").font(.fredoka(17, 600)).padding(.top, 4)
            Text(state.about.whys.count >= About.MAX_WHYS ? "that's 3. tap one off to add your own."
                 : "up to 3").font(.fredoka(13, 500)).foregroundStyle(RC.ink2)
            WhyTiles(columns: 3, compact: true)
            /* full: the field says so instead of throwing away what they type */
            let full = a.whys.count >= About.MAX_WHYS
            field(full ? "tap one off to add your own" : "your own reason", text: $typedWhy) { w in
                var n = state.about
                if n.whys.count < About.MAX_WHYS && !n.whys.contains(w) { n.whys.append(w) }
                state.about = n
            }
            .disabled(full)
            .opacity(full ? 0.6 : 1)
            /* reasons they told rilo past the 3 (chat, older saves): shown,
               so nothing rilo uses is hidden from them */
            if !a.extra.goal.isEmpty {
                Text("more reasons you told rilo").font(.fredoka(15, 600)).foregroundStyle(RC.ink2)
                ChipFlow(spacing: 7) {
                    ForEach(a.extra.goal, id: \.self) { g in
                        removable(g) {
                            var n = state.about
                            n.extra.goal.removeAll { $0 == g }
                            state.about = n
                        }
                    }
                }
            }
        }
        .youCard(0.05, fill: Color.white.opacity(0.55))
    }

    /// a chip with ×: tap to delete it
    private func removable(_ x: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(x).font(.fredoka(15, 600))
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(RC.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
        }
        .buttonStyle(.tap)
        .accessibilityLabel("delete \(x)")
    }

    @ViewBuilder
    private func details(_ t: AboutModel.Tile, _ a: About) -> some View {
        let d = a.details[t.id] ?? []
        if t.id == "other" {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(t.emoji) your own").font(.fredoka(15, 600)).foregroundStyle(RC.ink2)
                ChipFlow(spacing: 7) {
                    ForEach(d, id: \.self) { x in
                        Button { remove(x, from: "other") } label: {
                            HStack(spacing: 6) {
                                Text(x).font(.fredoka(15, 600))
                                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(RC.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 38)
                            .background(Capsule().fill(Color.white))
                            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
                        }
                        .buttonStyle(.tap)
                        .accessibilityLabel("delete \(x)")
                    }
                }
                field("add your own", text: $typed) { x in
                    var n = state.about
                    AboutModel.add(&n, tile: "other", detail: x)
                    state.about = n
                }
            }
        } else if !t.options.isEmpty {
            let opts = t.options + (t.id == "sports" ? [AboutModel.HOME_PRACTICE] : [])
            /* what they typed under "other" (their own sport, instrument...) */
            let own = d.filter { !opts.contains($0) }
            VStack(alignment: .leading, spacing: 6) {
                Text("\(t.emoji) \(t.label)").font(.fredoka(15, 600)).foregroundStyle(RC.ink2)
                ChipFlow(spacing: 7) {
                    ForEach(opts, id: \.self) { o in
                        if o == "other" {
                            /* "other" opens a field for their own word (the
                               word is saved, never the word "other") */
                            chip(o, on: otherFor == t.id) {
                                otherFor = otherFor == t.id ? nil : t.id
                                typedDetail = ""
                            }
                        } else {
                            chip(o, on: d.contains(o)) {
                                if d.contains(o) { remove(o, from: t.id) } else {
                                    var n = state.about
                                    AboutModel.add(&n, tile: t.id, detail: o)
                                    state.about = n
                                }
                            }
                        }
                    }
                    ForEach(own, id: \.self) { x in
                        removable(x) { remove(x, from: t.id) }
                    }
                }
                if otherFor == t.id {
                    field("add your own", text: $typedDetail) { x in
                        var n = state.about
                        AboutModel.add(&n, tile: t.id, detail: x)
                        state.about = n
                        otherFor = nil
                    }
                }
            }
        }
    }

    private func toggleTile(_ id: String) {
        var a = state.about
        if a.tiles.contains(id) { a.tiles.removeAll { $0 == id }; a.details[id] = nil } else { a.tiles.append(id) }
        state.about = a
    }

    private func remove(_ x: String, from tile: String) {
        var a = state.about
        a.details[tile]?.removeAll { $0 == x }
        if tile == "other" && (a.details[tile] ?? []).isEmpty { a.tiles.removeAll { $0 == "other" } }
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

    private func field(_ placeholder: String, text: Binding<String>, save: @escaping (String) -> Void) -> some View {
        TextField(placeholder, text: text)
            .font(.fredoka(15, 600))
            .submitLabel(.done)
            .onSubmit {
                let t = text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !t.isEmpty { save(t) }
                text.wrappedValue = ""
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
    }
}

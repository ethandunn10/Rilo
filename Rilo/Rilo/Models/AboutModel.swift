import Foundation

/// The "about you" picks: 12 tiles, their follow-up details, and one "why".
/// Everything that reads hobbies / goals reads them from here.
nonisolated enum AboutModel {
    struct Tile: Sendable {
        let id: String
        let emoji: String
        let label: String
        /// the follow-up: question + options (empty = none)
        let ask: String
        let options: [String]
        let multi: Bool
    }

    static let TILES: [Tile] = [
        Tile(id: "sports", emoji: "🏀", label: "sports", ask: "which sport?",
             options: ["basketball", "soccer", "football", "golf", "baseball", "tennis", "other"], multi: false),
        Tile(id: "workout", emoji: "💪", label: "workout", ask: "what kind?",
             options: ["gym", "running", "home workouts"], multi: true),
        Tile(id: "music", emoji: "🎸", label: "music", ask: "what do you play?",
             options: ["guitar", "piano", "singing", "making beats", "other"], multi: false),
        Tile(id: "art", emoji: "🎨", label: "art", ask: "what kind?", options: ["drawing", "painting", "photography"], multi: false),
        Tile(id: "reading", emoji: "📚", label: "reading", ask: "", options: [], multi: false),
        Tile(id: "gaming", emoji: "🎮", label: "gaming", ask: "", options: [], multi: false),
        Tile(id: "videos", emoji: "🎬", label: "videos", ask: "filming or editing?", options: ["filming", "editing", "both"], multi: false),
        Tile(id: "cooking", emoji: "🍳", label: "cooking", ask: "", options: [], multi: false),
        Tile(id: "outside", emoji: "🌳", label: "outside", ask: "", options: [], multi: false),
        Tile(id: "friends", emoji: "👯", label: "friends", ask: "", options: [], multi: false),
        Tile(id: "building", emoji: "💻", label: "building", ask: "what do you build?",
             options: ["coding", "lego/models", "other"], multi: false),
        Tile(id: "other", emoji: "✏️", label: "other", ask: "", options: [], multi: false),
    ]

    static func tile(_ id: String) -> Tile? { TILES.first { $0.id == id } }

    /// sports' second question
    static let HOME_PRACTICE = "practice at home"

    static let WHYS = ["better grades", "get better at my thing", "sleep more", "more time with people",
                       "build something", "just feel better"]
    /// the why tiles (same look as the hobby tiles)
    static let WHY_EMOJI: [String: String] = [
        "better grades": "📚", "get better at my thing": "🏆", "sleep more": "😴",
        "more time with people": "👯", "build something": "🛠️", "just feel better": "🙂",
    ]

    /// tap a why tile: on / off, up to 3
    static func toggleWhy(_ a: inout About, _ w: String) {
        if a.whys.contains(w) { a.whys.removeAll { $0 == w } }
        else if a.whys.count < About.MAX_WHYS { a.whys.append(w) }
    }

    // MARK: reading them back (for the brain, memory, suggestions)

    /// every hobby as words: details, or the tile itself ("reading")
    static func hobbies(_ a: About) -> [String] {
        var out: [String] = []
        for t in a.tiles {
            let d = (a.details[t] ?? []).filter { $0 != HOME_PRACTICE && $0 != "other" && $0 != "both" }
            if t == "videos" && (a.details[t] ?? []).contains("both") { out += ["filming", "editing"] }
            else if t == "other" { out += d }
            else if d.isEmpty { out.append(t == "videos" ? "making videos" : t == "building" ? "building stuff" : t) }
            else { out += d }
        }
        var seen = Set<String>()
        return out.filter { seen.insert($0).inserted }
    }

    static func goals(_ a: About) -> [String] {
        (a.whys + a.extra.goal).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    // MARK: words → tiles ("basketball" turns sports on)

    /// a word (or typed phrase) → (tile, detail)
    static let WORDS: [String: (String, String?)] = [
        "basketball": ("sports", "basketball"), "hoops": ("sports", "basketball"), "soccer": ("sports", "soccer"),
        "football": ("sports", "football"), "golf": ("sports", "golf"), "baseball": ("sports", "baseball"),
        "softball": ("sports", "baseball"), "tennis": ("sports", "tennis"), "sports": ("sports", nil),
        "skating": ("sports", "skating"), "skateboarding": ("sports", "skating"), "swimming": ("workout", "swimming"),
        "gym": ("workout", "gym"), "lifting": ("workout", "gym"), "running": ("workout", "running"),
        "run": ("workout", "running"), "workout": ("workout", nil), "working out": ("workout", nil),
        "home workouts": ("workout", "home workouts"), "music": ("music", nil), "guitar": ("music", "guitar"),
        "piano": ("music", "piano"), "singing": ("music", "singing"), "beats": ("music", "making beats"),
        "making beats": ("music", "making beats"), "art": ("art", nil), "drawing": ("art", "drawing"),
        "painting": ("art", "painting"), "photography": ("art", "photography"), "photos": ("art", "photography"),
        "reading": ("reading", nil), "books": ("reading", nil), "gaming": ("gaming", nil), "games": ("gaming", nil),
        "making videos": ("videos", "both"), "filming": ("videos", "filming"), "editing": ("videos", "editing"),
        "videos": ("videos", nil), "cooking": ("cooking", nil), "baking": ("cooking", nil), "outside": ("outside", nil),
        "hiking": ("outside", nil), "walking": ("outside", nil), "friends": ("friends", nil),
        "hanging with friends": ("friends", nil), "coding": ("building", "coding"), "lego": ("building", "lego/models"),
        "models": ("building", "lego/models"), "building stuff": ("building", nil), "building": ("building", nil), "writing": ("other", "writing"),
    ]

    /// old goal chips → the new "why"
    static let OLD_GOALS: [String: String] = [
        "better grades": "better grades", "get fit": "just feel better", "grow my content": "get better at my thing",
        "build something": "build something", "sleep more": "sleep more", "read more": "just feel better",
        "learn an instrument": "get better at my thing", "make a team": "get better at my thing",
        "less phone": "just feel better", "learn to code": "build something",
        "spend time with family": "more time with people",
    ]

    /// turn a tile (and a detail) on
    static func add(_ a: inout About, tile: String, detail: String?) {
        if !a.tiles.contains(tile) { a.tiles.append(tile) }
        if let detail, !detail.isEmpty {
            var d = a.details[tile] ?? []
            if !d.contains(detail) { d.append(detail) }
            a.details[tile] = d
        }
    }

    /// something they said or typed ("basketball", "fishing"): its tile, or "other"
    static func addWords(_ a: inout About, _ raw: String) {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !t.isEmpty else { return }
        if let hit = WORDS[t] { add(&a, tile: hit.0, detail: hit.1) } else { add(&a, tile: "other", detail: t) }
    }

    /// a goal they said or typed: a new "why" if it matches one, else kept as typed
    static func addGoal(_ a: inout About, _ raw: String) {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !t.isEmpty else { return }
        let w = WHYS.first(where: { $0 == t }) ?? OLD_GOALS[t] ?? t
        if a.whys.contains(w) { return }
        if a.whys.count < About.MAX_WHYS { a.whys.append(w) } else if !a.extra.goal.contains(w) { a.extra.goal.append(w) }
    }

    /// Old saves: the old hobby chips + typed extras → tiles/details, old
    /// goals → the closest "why" (or kept as typed). Once.
    static func migrate(_ old: About) -> About {
        guard !old.migrated else { return old }
        var a = old
        a.migrated = true
        guard a.tiles.isEmpty else { return a }
        let oldHobbies = Profile.HOBBIES.filter { old.on[$0] == true }
        for h in oldHobbies { addWords(&a, h) }
        for h in old.extra.hobby { add(&a, tile: "other", detail: h.lowercased()) }
        let oldGoals = Profile.GOALS.filter { old.on[$0] == true } + old.extra.goal
        a.extra.goal = []
        for g in oldGoals {
            if let w = OLD_GOALS[g] { if a.why == nil { a.why = w } } else { addGoal(&a, g) }
        }
        return a
    }
}

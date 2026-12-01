import Foundation

/// Rilo's questions in the chat (You ▸ chat / Home's chat badge).
///
/// The rules (Ethan, Nov 29):
///   - every line from Rilo ends with ONE clear, specific question a
///     13-year-old gets instantly, about the thing they just said
///   - Rilo never adds a fact they didn't say: he only repeats back their
///     own words (or nothing)
///   - quick-reply chips only when they ARE answers to the question on
///     screen; open questions have none
///
/// So the questions are written here, not by the model: "soccer" → "nice.
/// do you play on a team or just for fun?" → "what position do you play?"
/// → "how often do you play?" → "what else are you into?"
nonisolated struct ChatQ: Equatable, Sendable {
    var text: String
    /// tappable answers to THIS question ([] = type it)
    var chips: [String] = []
    /// what their answer gets saved as ("soccer: %@" → "soccer: on a team")
    var saveAs: String? = nil
    /// an example answer for "didn't get that. try …" on an open question
    var hint: String? = nil
}

nonisolated enum ChatQuestions {
    /// the hobbies Rilo can ask about, as chips (only under a question that
    /// asks for a hobby)
    static let HOBBY_CHIPS = ["basketball", "soccer", "gym", "gaming", "drawing", "music", "coding", "reading"]

    static let OPENER = ChatQ(text: "what's something you're into right now?", chips: HOBBY_CHIPS)
    static let AFTER_CHECKIN = ChatQ(text: "what else are you into lately?", chips: HOBBY_CHIPS)
    /// a shrug ("idk", "nothing"): the same question, easier
    static let NUDGE = ChatQ(text: "what do you do when you're not on your phone?", chips: HOBBY_CHIPS)
    /// a chain finished, or nothing to follow up on
    static let MORE = ChatQ(text: "what else are you into?", chips: HOBBY_CHIPS)
    /// nothing in what they said that Rilo understood (never "got it.")
    static let LOST = "didn't get that. try “i play soccer” or “i want to sleep more”."

    private static let OFTEN = ["once a week", "a few times a week", "every day"]

    /// the follow-ups for one hobby they haven't answered yet: a question
    /// whose answer is already saved (or was deleted) in `known` is skipped,
    /// so chat never asks the same thing twice. Pass
    /// `state.about.facts + state.about.forgotten`.
    static func unasked(_ hobby: String, known: [String]) -> [ChatQ] {
        chain(hobby).filter { q in
            guard let f = q.saveAs, let r = f.range(of: "%@") else { return true }
            let prefix = String(f[..<r.lowerBound])
            return prefix.isEmpty || !known.contains { $0.hasPrefix(prefix) }
        }
    }

    /// the follow-ups for one hobby, in order
    static func chain(_ hobby: String) -> [ChatQ] {
        let h = hobby.lowercased()
        let positions: [String: [String]] = [
            "soccer": ["goalie", "defense", "midfield", "striker"],
            "basketball": ["guard", "forward", "center"],
            "football": ["quarterback", "receiver", "line", "defense"],
            "baseball": ["pitcher", "catcher", "infield", "outfield"],
            "volleyball": ["setter", "hitter", "libero"],
            "hockey": ["goalie", "defense", "forward"],
        ]
        if let pos = positions[h] {
            return [
                ChatQ(text: "do you play on a team or just for fun?", chips: ["on a team", "just for fun"], saveAs: "\(h): %@"),
                ChatQ(text: "what position do you play?", chips: pos, saveAs: "\(h) position: %@"),
                ChatQ(text: "how often do you play?", chips: OFTEN, saveAs: "plays \(h) %@"),
            ]
        }
        switch h {
        case "guitar", "piano", "drums", "music", "singing":
            /* "how long have you been playing guitar?", never "doing singing" */
            let doing = h == "singing" ? "singing" : h == "music" ? "making music" : "playing \(h)"
            return [
                ChatQ(text: "how long have you been \(doing)?", chips: ["just started", "a few months", "a year or more"],
                      saveAs: "been \(doing): %@"),
                ChatQ(text: "do you learn songs or make your own?", chips: ["learn songs", "make my own", "both"], saveAs: "\(h): %@"),
            ]
        case "drawing", "painting", "art":
            let verb = h == "painting" ? "paint" : "draw"
            return [
                ChatQ(text: "do you \(verb) on paper or on a tablet?", chips: ["paper", "tablet", "both"], saveAs: "\(verb)s on %@"),
                ChatQ(text: "what do you like to \(verb) most?", saveAs: "likes to \(verb) %@", hint: "animals"),
            ]
        case "gym", "running", "workout", "lifting":
            /* saved as "gym: 3–4 days a week" (the chip already says "days") */
            return [
                ChatQ(text: "how many days a week do you go?", chips: ["1–2 days", "3–4 days", "5+ days"], saveAs: "\(h): %@ a week"),
                ChatQ(text: "are you training for something?", chips: ["a sport", "to get fit", "not really"], saveAs: "\(h), training for: %@"),
            ]
        case "coding":
            return [
                ChatQ(text: "anything you're building right now?", saveAs: "building %@", hint: "a soccer app"),
                ChatQ(text: "what language do you code in?", chips: ["python", "swift", "javascript", "something else"], saveAs: "codes in %@"),
            ]
        case "reading":
            return [ChatQ(text: "what kind of books do you like?", chips: ["fantasy", "mystery", "true stories", "comics"], saveAs: "reads %@")]
        case "gaming":
            return [ChatQ(text: "what game are you playing the most?", saveAs: "plays %@", hint: "chess")]
        case "making videos":
            return [ChatQ(text: "what kind of videos do you make?", saveAs: "makes %@ videos", hint: "comedy")]
        default:
            return [ChatQ(text: "how often do you get to do \(h)?", chips: OFTEN, saveAs: "\(h) %@")]
        }
    }

    /// a goal they said: one plain question about it
    /// ("to get fit", "for better grades": never "for get fit")
    static func forGoal(_ goal: String) -> ChatQ {
        ChatQ(text: "what's one small thing you could do today \(goalPhrase(goal))?", saveAs: "for \(goal): %@",
              hint: "go to bed by 10")
    }

    /// a goal as the end of a sentence: verbs get "to", things get "for"
    static func goalPhrase(_ goal: String) -> String {
        let g = goal.lowercased()
        let fixed = ["less phone": "to use your phone less", "make a team": "to make the team",
                     "grow my content": "to grow your content"]
        if let f = fixed[g] { return f }
        let verbs: Set<String> = ["get", "grow", "build", "sleep", "read", "learn", "make", "save", "spend",
                                  "be", "stop", "go", "play", "eat", "finish", "start", "use", "practice"]
        let first = g.split(separator: " ").first.map(String.init) ?? ""
        return verbs.contains(first) ? "to \(g)" : "for \(g)"
    }

    /// their answer, saved in THEIR words only ("soccer: on a team")
    static func fact(_ q: ChatQ, answer: String) -> String? {
        let a = answer.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let f = q.saveAs, !a.isEmpty, a.count <= 60, !Listen.isNonAnswer(a) else { return nil }
        return f.replacingOccurrences(of: "%@", with: a)
    }

    /// Facts the model "learned" that use words they never said are made
    /// up ("plays soccer on tuesdays" when they said "soccer"): dropped.
    static func onlyWhatTheySaid(_ facts: [String], message: String) -> [String] {
        let said = Set(words(message))
        let filler: Set<String> = ["plays", "play", "likes", "like", "into", "wants", "want", "goal", "has", "have",
                                   "is", "are", "the", "a", "an", "to", "and", "more", "of", "on", "in", "for", "their", "they"]
        return facts.filter { f in words(f).allSatisfy { filler.contains($0) || said.contains($0) } }
    }

    /// the model's reaction, kept only if it adds nothing they didn't say
    /// (no days, times, places or people they never mentioned) and has no
    /// question in it (Rilo's question is the written one). nil = nothing
    /// usable: if Rilo found nothing else either, he says LOST ("didn't
    /// get that. try …"), never a made-up "nice."
    static func cleanReaction(_ reply: String, message: String) -> String? {
        let first = reply.split(whereSeparator: { ".!?".contains($0) }).first.map(String.init)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        guard !first.isEmpty, first.count <= 60, !reply.hasPrefix(first + "?") else { return nil }
        let said = Set(words(message))
        let risky = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "mondays",
                     "tuesdays", "wednesdays", "thursdays", "fridays", "saturdays", "sundays", "tonight", "tomorrow",
                     "morning", "weekend", "week", "coach", "team", "friend", "friends", "mom", "dad", "school"]
        if words(first).contains(where: { risky.contains($0) && !said.contains($0) }) { return nil }
        if first.rangeOfCharacter(from: .decimalDigits) != nil && message.rangeOfCharacter(from: .decimalDigits) == nil { return nil }
        return first + "."
    }

    static func words(_ s: String) -> [String] {
        s.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }
}

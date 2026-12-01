import Foundation

/// Port of app/src/lib/profile.js — the onboarding lists, and turning the
/// picked hobbies into Rilo's "do this instead" suggestion.

nonisolated struct Suggestion: Equatable, Sendable {
    var hobby: String?
    var bubble: String
    var task: String
    var meta: String
}

nonisolated struct CreatorAnswer: Equatable, Sendable {
    var id: String
    var label: String
    var sub: String
}

nonisolated enum Profile {
    static let HOBBIES = [
        "basketball", "soccer", "football", "golf", "gym", "running", "skating", "swimming",
        "gaming", "making videos",
        /* --- behind "show more" --- */
        "photography", "drawing", "music", "guitar", "piano", "reading", "writing", "coding",
        "cooking", "hanging with friends",
    ]

    static let GOALS = [
        "better grades", "get fit", "grow my content", "build something", "sleep more",
        "read more", "learn an instrument", "make a team", "less phone", "save money",
        /* --- behind "show more" --- */
        "learn to code", "spend time with family",
    ]

    static let HOBBIES_SHOWN = 10
    static let GOALS_SHOWN = 10

    /// (bubble, task, meta)


    /// first hobby they left switched on, in the order shown
    static func pickedHobby(_ about: About?) -> String? { pickedHobbies(about).first }

    /// every hobby they ticked, in order
    static func pickedHobbies(_ about: About?) -> [String] {
        about.map(AboutModel.hobbies) ?? []
    }

    /// `app` is the app they were about to open, so Rilo names the right one.
    /// The old "i'm bored" card (demo intercept screens): the same idea
    /// bank pick, never a made-up hobby.
    /// `xp`: only promise "+10 xp" when today's win xp isn't used up
    /// (AppState.winXpLeft)
    static func suggestion(_ about: About?, app: String = "the feed", nth: Int = 0, xp: Bool = true) -> Suggestion {
        guard let about, let idea = IdeaBank.ranked(about).dropFirst(max(0, nth)).first ?? IdeaBank.ranked(about).first else {
            return Suggestion(hobby: nil, bubble: "what's something you'd rather be doing?",
                              task: "tell rilo what you're into", meta: "")
        }
        /* the text already says how long ("for 10 min", "1 hour"): no second time */
        let saysTime = JS.test("\\d+ (?:min|sec|hour)", idea.text)
        let meta = [saysTime ? nil : "about \(idea.minutes) min", xp ? "+10 xp" : nil].compactMap { $0 }
            .joined(separator: " · ")
        return Suggestion(hobby: idea.detail ?? idea.tile, bubble: "bored? here's one. \(app) will still be here.",
                          task: idea.text, meta: meta)
    }


    /// when they scroll the most (onboarding and You ▸ what rilo knows)
    static let SCROLL_TIMES: [(id: String, label: String)] = [
        ("morning", "morning"), ("afterschool", "after school"), ("bedtime", "bedtime"), ("latenight", "late night"),
    ]

    /// everything they picked or typed that Rilo can suggest from
    static func pickedGoals(_ about: About?) -> [String] {
        about.map(AboutModel.goals) ?? []
    }


    /// The unlock flow's / Home's one thing to do instead, from the idea
    /// bank (IdeaBank): ONLY ideas for the tiles, details and "why" they
    /// picked, fitting the time of day (and their calendar), 👍'd first,
    /// 👎'd ones away for a week, never the same one twice in a row.
    /// nil = Rilo doesn't know enough: he asks "what's something you'd
    /// rather be doing?".
    static func quickInstead(_ about: About?, nth: Int = 0) -> String? {
        guard let about else { return nil }
        let ideas = IdeaBank.ranked(about)
        guard !ideas.isEmpty else { return nil }
        return ideas[((nth % ideas.count) + ideas.count) % ideas.count].text
    }

    static let CREATOR_ANSWERS = [
        CreatorAnswer(id: "yes", label: "yes, all the time", sub: "posting is the point"),
        CreatorAnswer(id: "sometimes", label: "sometimes", sub: "a few times a month"),
        CreatorAnswer(id: "no", label: "no, i just watch", sub: "be honest, it helps"),
    ]

    static func postsContent(_ about: About?) -> Bool {
        about?.creator == "yes" || about?.creator == "sometimes"
    }

    /// String.prototype.replace with a string pattern: first occurrence only
    static func replaceFirst(_ s: String, _ target: String, _ with: String) -> String {
        guard let r = s.range(of: target) else { return s }
        return s.replacingCharacters(in: r, with: with)
    }
}

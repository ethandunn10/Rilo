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
    private static let SUGGESTIONS: [String: (String, String, String)] = [
        "basketball": ("bored? perfect time for those free throws. {app} will still be here.", "shoot 50 free throws", "about 20 min · +10 xp"),
        "soccer": ("bored? perfect time to go take some shots. {app} will still be here.", "take 50 shots on goal", "about 25 min · +10 xp"),
        "football": ("bored? perfect time to go throw some routes. {app} will still be here.", "throw some routes", "about 30 min · +10 xp"),
        "golf": ("bored? perfect time to work on your swing. {app} will still be here.", "hit a bucket of balls", "about 30 min · +10 xp"),
        "gym": ("bored? perfect time to get a session in. {app} will still be here.", "go get your session in", "about 45 min · +10 xp"),
        "running": ("bored? perfect time to get a couple miles in. {app} will still be here.", "run a couple miles", "about 25 min · +10 xp"),
        "skating": ("bored? perfect time to go land that trick. {app} will still be here.", "go land that trick", "about 30 min · +10 xp"),
        "swimming": ("bored? perfect time to swim some laps. {app} will still be here.", "swim 20 laps", "about 30 min · +10 xp"),
        "gaming": ("bored? play something you actually choose. the feed picks for you.", "play an actual game", "about 30 min · +10 xp"),
        "making videos": ("bored? perfect time to film something. {app} will still be here.", "film 2 videos", "about 30 min · +10 xp"),
        "photography": ("bored? perfect time to go shoot something. {app} will still be here.", "go shoot 20 frames", "about 30 min · +10 xp"),
        "drawing": ("bored? perfect time to fill a page. {app} will still be here.", "fill one page", "about 25 min · +10 xp"),
        "music": ("bored? perfect time to practice. {app} will still be here.", "practice for 20 minutes", "about 20 min · +10 xp"),
        "guitar": ("bored? perfect time to run your scales. {app} will still be here.", "run your scales", "about 20 min · +10 xp"),
        "piano": ("bored? perfect time to run your scales. {app} will still be here.", "run your scales", "about 20 min · +10 xp"),
        "reading": ("bored? perfect time for those 20 pages. {app} will still be here.", "read 20 pages", "about 25 min · +10 xp"),
        "writing": ("bored? perfect time to get some words down. {app} will still be here.", "write 300 words", "about 25 min · +10 xp"),
        "coding": ("bored? perfect time to ship something small. {app} will still be here.", "ship one small thing", "about 30 min · +10 xp"),
        "cooking": ("bored? perfect time to cook something real. {app} will still be here.", "cook something real", "about 30 min · +10 xp"),
        "hanging with friends": ("bored? text someone and actually go do something. the feed can wait.", "text someone, go outside", "about an hour · +10 xp"),
    ]

    /// first hobby they left switched on, in the order shown
    static func pickedHobby(_ about: About?) -> String? { pickedHobbies(about).first }

    /// every hobby they ticked, in order
    static func pickedHobbies(_ about: About?) -> [String] {
        let all = HOBBIES + (about?.extra.hobby ?? [])
        return all.filter { about?.on[$0] == true }
    }

    /// `app` is the app they were about to open, so Rilo names the right one.
    static func suggestion(_ about: About?, app: String = "the feed", nth: Int = 0) -> Suggestion {
        func fill(_ s: String) -> String { replaceFirst(s, "{app}", app) }
        let picks = pickedHobbies(about)
        let hobby: String? = picks.isEmpty ? nil : picks[((nth % picks.count) + picks.count) % picks.count]

        guard let hobby else {
            return Suggestion(hobby: nil,
                              bubble: fill("bored? anything beats the feed right now. {app} will still be here."),
                              task: "get outside for 20 min", meta: "about 20 min · +10 xp")
        }
        if let known = SUGGESTIONS[hobby] {
            return Suggestion(hobby: hobby, bubble: fill(known.0), task: known.1, meta: known.2)
        }
        return Suggestion(hobby: hobby,
                          bubble: fill("bored? perfect time for \(hobby). {app} will still be here."),
                          task: "20 minutes of \(hobby)", meta: "about 20 min · +10 xp")
    }

    /// The check-in's one "do this instead", short enough to just go do:
    /// "go shoot around for 10 min?". From their hobbies first, then their
    /// goals, then something anyone can do. `nth` walks through them.
    static let QUICK_INSTEAD: [String: String] = [
        "basketball": "go shoot around for 10 min?",
        "soccer": "go take some shots for 10 min?",
        "football": "go throw the ball around for 10 min?",
        "golf": "go work on your swing for 10 min?",
        "gym": "knock out a quick 10 min workout?",
        "running": "go for a quick 10 min run?",
        "skating": "go skate for 10 min?",
        "swimming": "go get some laps in?",
        "gaming": "play an actual game instead? one you pick.",
        "making videos": "go film one clip for your next video?",
        "photography": "go take 10 photos outside?",
        "drawing": "draw something for 10 min?",
        "music": "play some music for 10 min?",
        "guitar": "grab the guitar for 10 min?",
        "piano": "go play piano for 10 min?",
        "reading": "read 10 pages instead?",
        "writing": "write for 10 min?",
        "coding": "go build something small for 10 min?",
        "cooking": "go make yourself a snack?",
        "hanging with friends": "text a friend and go do something?",
        "better grades": "knock out 10 min of homework?",
        "get fit": "do 20 pushups and a quick walk?",
        "grow my content": "go make something instead of watching it?",
        "build something": "work on your project for 10 min?",
        "sleep more": "put the phone down and get some rest?",
        "read more": "read 10 pages instead?",
        "learn an instrument": "practice for 10 min?",
        "make a team": "go get some reps in?",
        "less phone": "put it down and go outside for 10 min?",
        "save money": "skip the ads. go do something free outside?",
        "learn to code": "do 10 min of coding practice?",
        "spend time with family": "go hang with your family for a bit?",
    ]

    /// when they scroll the most (onboarding and You ▸ what rilo knows)
    static let SCROLL_TIMES: [(id: String, label: String)] = [
        ("morning", "morning"), ("afterschool", "after school"), ("bedtime", "bedtime"), ("latenight", "late night"),
    ]

    /// everything they picked or typed that Rilo can suggest from
    static func pickedGoals(_ about: About?) -> [String] {
        (GOALS + (about?.extra.goal ?? [])).filter { about?.on[$0] == true }
    }

    /// "go shoot around for 10 min?" for one of their own hobbies / goals
    static func instead(for pick: String) -> String {
        QUICK_INSTEAD[pick] ?? "go do some \(pick.lowercased()) for 10 min?"
    }

    /// The unlock flow's / Home's one thing to do instead. ONLY from their
    /// own hobbies and goals, the ones they liked or did ranked first and
    /// the ones they skipped last (SuggestFeedback). nil = Rilo doesn't know
    /// enough: he asks "what's something you'd rather be doing?".
    static func quickInstead(_ about: About?, nth: Int = 0) -> String? {
        let picks = pickedHobbies(about) + pickedGoals(about)
        guard !picks.isEmpty else { return nil }
        let ideas = picks.map(instead(for:))
        let ranked = ideas.enumerated()
            .sorted { a, b in
                let sa = SuggestFeedback.score(a.element), sb = SuggestFeedback.score(b.element)
                return sa != sb ? sa > sb : a.offset < b.offset
            }
            .map(\.element)
        return ranked[((nth % ranked.count) + ranked.count) % ranked.count]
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

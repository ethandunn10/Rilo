import Foundation

/// The 🌙 check-in's questions. Short, one at a time, grouped by topic.
/// An answered question is never asked again, and a check-in never opens on
/// the same topic as the last one. Chips only on questions they fit.
nonisolated enum CheckInBank {
    enum Chips: Sendable { case none, hobby, sport, goal, scroll, yesno }
    /// the answers to "what sport or workout do you like?"
    static let SPORTS = ["basketball", "soccer", "football", "baseball", "tennis", "gym", "running"]

    /// where an answer goes
    enum Save: Sendable {
        /// each thing they name turns its tile on (or lands in "other")
        case hobbies
        /// their one reason for less screen time
        case why
        /// when they scroll (matched to the scroll times)
        case scroll
        /// a short fact, "<prefix>: <answer>"
        case fact(String)
        /// yes / no → a fact either way
        case yesNo(yes: String, no: String)
        /// yes → "practice at home" for sports
        case homePractice
    }

    struct Question: Sendable {
        let id: String
        let topic: String
        let text: String
        let chips: Chips
        let save: Save
    }

    static let ALL: [Question] = [
        /* hobbies */
        Question(id: "h-free", topic: "hobbies", text: "what do you like doing when you're not on your phone?", chips: .hobby, save: .hobbies),
        Question(id: "h-new", topic: "hobbies", text: "what's a new hobby you want to try?", chips: .none, save: .fact("wants to try")),
        Question(id: "h-good", topic: "hobbies", text: "what's something you're really good at?", chips: .none, save: .fact("good at")),
        Question(id: "h-kid", topic: "hobbies", text: "what did you love doing as a kid?", chips: .none, save: .fact("loved as a kid")),
        Question(id: "h-saturday", topic: "hobbies", text: "what would you do with a totally free saturday?", chips: .hobby, save: .hobbies),
        /* goals */
        Question(id: "g-week", topic: "goals", text: "what's one thing you want to get done this week?", chips: .none, save: .fact("this week's goal")),
        Question(id: "g-year", topic: "goals", text: "what do you want to get better at this year?", chips: .none, save: .fact("wants to get better at")),
        Question(id: "g-why", topic: "goals", text: "why do you want less screen time?", chips: .goal, save: .why),
        Question(id: "g-putoff", topic: "goals", text: "what's one thing you keep putting off?", chips: .none, save: .fact("keeps putting off")),
        /* school */
        Question(id: "s-grade", topic: "school", text: "what grade are you in?", chips: .none, save: .fact("grade")),
        Question(id: "s-hard", topic: "school", text: "what's your hardest class right now?", chips: .none, save: .fact("hardest class")),
        Question(id: "s-coming", topic: "school", text: "any test or project coming up?", chips: .none, save: .fact("coming up at school")),
        Question(id: "s-homework", topic: "school", text: "when do you usually do homework?", chips: .none, save: .fact("does homework")),
        /* sports / practice */
        Question(id: "p-team", topic: "practice", text: "do you play on a team?", chips: .yesno, save: .yesNo(yes: "plays on a team", no: "not on a team")),
        Question(id: "p-days", topic: "practice", text: "which days do you have practice or lessons, if any?", chips: .none, save: .fact("practice / lessons")),
        Question(id: "p-move", topic: "practice", text: "what sport or workout do you like?", chips: .sport, save: .hobbies),
        /* friends / family */
        Question(id: "f-who", topic: "people", text: "who do you like hanging out with most?", chips: .none, save: .fact("likes hanging out with")),
        Question(id: "f-when", topic: "people", text: "when do you usually see your friends?", chips: .none, save: .fact("sees friends")),
        Question(id: "f-family", topic: "people", text: "what do you like doing with your family?", chips: .none, save: .fact("with family")),
        /* when and why they scroll */
        Question(id: "c-when", topic: "scrolling", text: "when do you scroll the most?", chips: .scroll, save: .scroll),
        Question(id: "c-why", topic: "scrolling", text: "what usually makes you pick up your phone?", chips: .none, save: .fact("picks up the phone when")),
        Question(id: "c-app", topic: "scrolling", text: "which app is the hardest to put down?", chips: .none, save: .fact("hardest app to put down")),
        Question(id: "c-feel", topic: "scrolling", text: "how do you feel after scrolling for a long time?", chips: .none, save: .fact("after a long scroll")),
        /* sleep */
        Question(id: "z-asleep", topic: "sleep", text: "what time do you usually fall asleep?", chips: .none, save: .fact("usually asleep by")),
        Question(id: "z-bed", topic: "sleep", text: "do you scroll in bed?", chips: .yesno, save: .yesNo(yes: "scrolls in bed", no: "doesn't scroll in bed")),
        Question(id: "z-hours", topic: "sleep", text: "how many hours of sleep do you usually get?", chips: .none, save: .fact("sleeps about")),
        /* what they want more time for */
        Question(id: "m-wish", topic: "more time", text: "what do you wish you had more time for?", chips: .hobby, save: .hobbies),
        Question(id: "m-hour", topic: "more time", text: "if you got an extra hour today, what would you do?", chips: .none, save: .fact("with an extra hour")),
        Question(id: "m-miss", topic: "more time", text: "what's something you used to do and miss?", chips: .none, save: .fact("misses")),
        Question(id: "m-learn", topic: "more time", text: "what's something you want to learn?", chips: .none, save: .fact("wants to learn")),
    ]

    /// a follow-up, made from what they just said
    struct FollowUp: Sendable {
        let id: String
        let text: String
        let chips: Chips
        let save: Save
    }

    /// 1–2 follow-ups for the first tile / detail their answer names
    /// ("basketball" → "do you have a hoop at home?" → "what do you want to
    /// get better at?"). Only things that use their own words.
    static func followUps(for answer: String, about a: About) -> [FollowUp] {
        /* whole words only ("party" isn't "art") */
        let t = " " + answer.lowercased().replacingOccurrences(of: ",", with: " ").replacingOccurrences(of: ".", with: " ") + " "
        guard let hit = AboutModel.WORDS.keys.sorted(by: { $0.count > $1.count }).first(where: { t.contains(" \($0) ") }),
              let (tile, detail) = AboutModel.WORDS[hit] else { return [] }
        let thing = detail ?? hit
        var out: [FollowUp] = []
        if tile == "sports" && !(a.details["sports"] ?? []).contains(AboutModel.HOME_PRACTICE) {
            out.append(FollowUp(id: "fu-home-\(thing)", text: thing == "basketball" ? "do you have a hoop at home?" : "can you practice \(thing) at home?",
                                chips: .yesno, save: .homePractice))
        }
        switch tile {
        case "sports": out.append(FollowUp(id: "fu-better-\(thing)", text: "what do you want to get better at in \(thing)?", chips: .none, save: .fact("working on in \(thing)")))
        case "music": out.append(FollowUp(id: "fu-learning-\(thing)", text: thing == "music" ? "any song you're learning right now?" : "anything you're learning on \(thing) right now?", chips: .none, save: .fact("learning on \(thing)")))
        case "workout": out.append(FollowUp(id: "fu-days-\(thing)", text: "how many days a week do you do \(thing)?", chips: .none, save: .fact("\(thing), days a week")))
        case "art": out.append(FollowUp(id: "fu-art-\(thing)", text: "what do you like to make the most?", chips: .none, save: .fact("likes making")))
        case "reading": out.append(FollowUp(id: "fu-reading", text: "anything you're reading right now?", chips: .none, save: .fact("reading")))
        case "videos": out.append(FollowUp(id: "fu-videos", text: "what kind of videos do you make?", chips: .none, save: .fact("makes videos about")))
        case "building": out.append(FollowUp(id: "fu-build-\(thing)", text: "anything you're building right now?", chips: .none, save: .fact("building")))
        case "gaming": out.append(FollowUp(id: "fu-games", text: "what's your favorite game right now?", chips: .none, save: .fact("favorite game")))
        case "cooking": out.append(FollowUp(id: "fu-cook", text: "what's the best thing you can cook?", chips: .none, save: .fact("best thing to cook")))
        default: out.append(FollowUp(id: "fu-often-\(thing)", text: "how often do you get to do \(thing)?", chips: .none, save: .fact("how often \(thing)")))
        }
        return Array(out.prefix(2))
    }

    /// the follow-up for goal / scroll / sleep answers (no tile in them)
    static func topicFollowUp(_ q: Question) -> FollowUp? {
        switch q.id {
        case "g-week", "g-year", "g-why":
            return FollowUp(id: "fu-step-\(q.id)", text: "what's one small thing you could do for that this week?", chips: .none, save: .fact("next small step"))
        case "c-when":
            return FollowUp(id: "fu-trigger", text: "what usually makes you pick up your phone then?", chips: .none, save: .fact("picks up the phone when"))
        case "z-asleep":
            return FollowUp(id: "fu-sleepby", text: "what time do you want to be asleep by?", chips: .none, save: .fact("wants to be asleep by"))
        case "s-hard":
            return FollowUp(id: "fu-class", text: "what would make that class easier?", chips: .none, save: .fact("would help with that class"))
        default: return nil
        }
    }

    /// the next question: never one they've answered, and not the same
    /// topic as the last check-in (unless that's all that's left)
    static func next(about a: About, avoidTopic: String?, skipping: Set<String> = []) -> Question? {
        let open = ALL.filter { !a.answeredQs.contains($0.id) && !skipping.contains($0.id) && !answeredElsewhere($0, a) }
        return open.first { $0.topic != avoidTopic } ?? open.first
    }

    /// already known from onboarding / settings, so not asked
    static func answeredElsewhere(_ q: Question, _ a: About) -> Bool {
        switch q.id {
        case "g-why": return a.why != nil
        case "c-when": return !(a.scrollWhen ?? []).isEmpty
        default: return false
        }
    }
}

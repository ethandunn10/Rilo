import Foundation

/// Sad or hard news ("my dog died", "my parents are getting a divorce")
/// and complaints ("i hate this app"). Shared by the Talk chat, the night
/// check-in and the 🌙 check-in:
///   - Rilo says a fixed, kind line (never the model's, never "got it.")
///   - nothing is saved (not a hobby, not a goal, not a fact)
///   - no hobby question right after it
/// (Crisis words are RiloSafety's job; that check always runs first.)
nonisolated enum SadNews {
    static let REPLY = "that's really rough, i'm sorry."
    static let COMPLAINT_REPLY = "sorry it's bugging you. thanks for telling me."

    /// whole words only ("sick" only about being sick: "that's sick" is a compliment)
    private static let SAD = [
        /* a death or loss of someone/a pet, never "my phone died" or "lost my game" */
        "\\b(?:mom|dad|mum|mother|father|grandma|grandpa|grandmother|grandfather|nana|papa|brother|sister|dog|cat|pet|puppy|friend|best friend|aunt|uncle|cousin|bird|fish|hamster|bunny|rabbit|horse) (?:just |has |had |)(?:died|passed away|passed|is dying)\\b",
        "\\blost my (?:mom|dad|mum|mother|father|grandma|grandpa|grandmother|grandfather|nana|papa|brother|sister|dog|cat|pet|puppy|friend|best friend|aunt|uncle|cousin)\\b",
        "\\b(?:funeral|cancer|broke up|breaking up|broken up|break up with|divorce|divorced|divorcing)\\b",
        "\\b(?:in|at|to) the hospital\\b.*\\b(?:i'?m|im|mom|dad|grandma|grandpa|brother|sister|friend)\\b|\\b(?:i'?m|im|mom|dad|grandma|grandpa|brother|sister|friend|is|was) (?:in|at) the hospital\\b",
        "\\b(?:hate|hated) my life\\b|\\bmy life sucks\\b",
        /* being sick, not "sick at skating" */
        "\\b(?:i'?m|im|i am|i was|i got|i'?ve been|ive been|getting|i feel|feeling) (?:really |so |super |very )?sick\\b(?! (?:at|of|with that|move|trick))",
        "\\b(?:mom|dad|mum|grandma|grandpa|grandmother|grandfather|brother|sister|dog|cat|friend|aunt|uncle|cousin|parents?) (?:is|was|got|has been|are) (?:really |so |very )?sick\\b",
        "\\b(?:got|get|getting) (?:hurt|injured)\\b",
    ]

    /// about the app (or Rilo) itself, not "i hate the gym"
    private static let COMPLAINT = [
        "\\b(?:hate|hates|don'?t like|dont like) (?:this|the|your|ur) app\\b",
        "\\bhate (?:you|rilo|u)\\b",
        "\\b(?:this|the|your|ur) app (?:sucks|is (?:so |really )?(?:dumb|stupid|trash|annoying|bad|useless|boring))\\b",
        "\\b(?:you'?re|you are|ur|u r) (?:so |really )?(?:dumb|stupid|annoying|useless|trash)\\b",
        "\\brilo (?:sucks|is (?:so |really )?(?:dumb|stupid|annoying|useless|trash))\\b",
        "\\b(?:worst|dumbest|stupidest) app\\b|\\bdelete (?:this|the) app\\b",
    ]

    private static func norm(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
    }

    static func isSad(_ text: String) -> Bool {
        let t = norm(text)
        return SAD.contains { JS.test($0, t) }
    }

    static func isComplaint(_ text: String) -> Bool {
        let t = norm(text)
        return COMPLAINT.contains { JS.test($0, t) }
    }

    /// the fixed line for it, or nil when it's neither
    static func line(for text: String) -> String? {
        if isSad(text) { return REPLY }
        if isComplaint(text) { return COMPLAINT_REPLY }
        return nil
    }

    /// how Rilo looks while he says it
    static func mood(for text: String) -> String { isSad(text) ? "letdown" : "coach" }
}

/// A question to Rilo in the chat ("how do i stop scrolling?"): never
/// saved as a hobby or goal. A few common ones get a fixed, specific
/// answer (Rules §2: an action + a thing + a time); anything else is the
/// model's answer, or "didn't get that. try …".
nonisolated enum ChatHelp {
    private static let ANSWERS: [(re: String, line: String)] = [
        ("scroll|phone|screen ?time|addict|tiktok|instagram|insta|youtube|snapchat|put (?:it|my phone) down",
         "put your phone in another room for 30 min, starting now."),
        ("sleep|fall asleep|bed ?time|tired",
         "tonight, plug your phone in across the room 30 min before bed."),
        ("focus|homework|study|studying|grades|test",
         "phone in another room, then 25 min on one assignment."),
        ("bored|what (?:should|can) i do",
         "walk around the block for 15 min, no phone."),
        ("what (?:are|do) you|who are you|what is rilo|what's rilo|whats rilo",
         "i help you swap scrolling for stuff you actually care about."),
    ]

    /// the fixed answer to a question, or nil
    static func answer(_ question: String) -> String? {
        let t = question.lowercased().replacingOccurrences(of: "’", with: "'")
        return ANSWERS.first { JS.test("\\b(?:" + $0.re + ")", t) }?.line
    }
}

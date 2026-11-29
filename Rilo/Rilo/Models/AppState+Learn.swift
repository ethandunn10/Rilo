import Foundation

/// What Rilo learns about them, all on the phone (UserDefaults / the saved
/// state), never a server:
///   - their hobbies, goals and scroll times (onboarding, You ▸ what rilo
///     knows, the daily question)
///   - how his suggestions went: 👍 did it / 👎 didn't, asked once, the next
///     time they open Rilo after saying "ok, i'll do that" (SuggestFeedback)
///   - when they reach for their apps and why (the unlock reasons + times),
///     to put a suggestion on Home before that time (scrollPattern)
nonisolated enum SuggestFeedback {
    nonisolated struct Score: Codable, Equatable, Sendable {
        var done = 0
        var skipped = 0
    }

    /// a suggestion they said "ok" to, waiting for "did you do it?"
    nonisolated struct Pending: Codable, Equatable, Sendable {
        var text: String
        var at: Double
    }

    private static let SCORES = "rilo.suggestScores"
    private static let PENDING = "rilo.suggestPending"
    private static let SKIPPED_AT = "rilo.suggestSkippedAt"
    private static let LAST = "rilo.suggestLast"
    /// a 👎 idea stays away this long
    static let HIDE_MS: Double = 7 * 86_400_000

    /// when each idea was last 👎'd (ms)
    static var skippedAt: [String: Double] {
        get { (UserDefaults.standard.dictionary(forKey: SKIPPED_AT) as? [String: Double]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: SKIPPED_AT) }
    }

    /// the last idea they acted on (never suggested twice in a row)
    static var lastShown: String? {
        get { UserDefaults.standard.string(forKey: LAST) }
        set { UserDefaults.standard.set(newValue, forKey: LAST) }
    }

    static func hiddenUntilLater(_ text: String, now: Double) -> Bool {
        guard let at = skippedAt[text] else { return false }
        return now - at < HIDE_MS
    }
    /// ask "did you do it?" only once it's had time to happen
    static let ASK_AFTER_MS: Double = 15 * 60 * 1000

    static var scores: [String: Score] {
        get {
            guard let d = UserDefaults.standard.data(forKey: SCORES),
                  let s = try? JSONDecoder().decode([String: Score].self, from: d) else { return [:] }
            return s
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: SCORES) }
    }

    static var pending: Pending? {
        get {
            guard let d = UserDefaults.standard.data(forKey: PENDING) else { return nil }
            return try? JSONDecoder().decode(Pending.self, from: d)
        }
        set {
            if let newValue { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: PENDING) }
            else { UserDefaults.standard.removeObject(forKey: PENDING) }
        }
    }

    /// liked / done ones higher, skipped ones lower
    static func score(_ text: String) -> Int {
        let s = scores[text] ?? Score()
        return s.done * 2 - s.skipped
    }

    static func record(_ text: String, done: Bool) {
        var all = scores
        var s = all[text] ?? Score()
        if done { s.done += 1 } else { s.skipped += 1 }
        all[text] = s
        scores = all
        if !done {
            var at = skippedAt
            at[text] = Date().timeIntervalSince1970 * 1000
            skippedAt = at
        }
    }

    static func forget(_ text: String) {
        var all = scores
        all.removeValue(forKey: text)
        scores = all
    }

    static func clearAll() {
        UserDefaults.standard.removeObject(forKey: SCORES)
        UserDefaults.standard.removeObject(forKey: PENDING)
        UserDefaults.standard.removeObject(forKey: SKIPPED_AT)
        UserDefaults.standard.removeObject(forKey: LAST)
    }
}

extension AppState {
    // MARK: suggestions

    /// "ok, i'll do that": ask how it went next time
    func suggestionAccepted(_ text: String) {
        SuggestFeedback.pending = SuggestFeedback.Pending(text: text, at: JS.nowMs)
        SuggestFeedback.lastShown = text
    }

    /// "i still need it" passed on it: a little lower next time
    func suggestionPassed(_ text: String) {
        SuggestFeedback.record(text, done: false)
        SuggestFeedback.lastShown = text
    }

    /// the "did you do it?" waiting on Home, once it's had time
    func followUpDue(now: Double = JS.nowMs) -> SuggestFeedback.Pending? {
        guard let p = SuggestFeedback.pending, now - p.at >= SuggestFeedback.ASK_AFTER_MS else { return nil }
        return p
    }

    func answerFollowUp(did: Bool) {
        guard let p = SuggestFeedback.pending else { return }
        SuggestFeedback.record(p.text, done: did)
        SuggestFeedback.pending = nil
        if did { awardXp(10) }
        track("suggest", did ? "did it" : "didn't")
        followUpTick += 1
    }

    /// "what's something you'd rather be doing?": their own words become a
    /// hobby Rilo can suggest
    func addHobby(_ text: String) {
        addAbout(text, goal: false)
    }

    /// something they said / typed: a hobby turns its tile on ("basketball"
    /// → sports, basketball) or lands in "other"; a goal becomes their why
    func addAbout(_ raw: String, goal: Bool) {
        var a = about
        if goal { AboutModel.addGoal(&a, raw) } else { AboutModel.addWords(&a, raw) }
        about = a
        track("about", "added \(goal ? "goal" : "hobby")")
    }

    // MARK: the daily question (🌙 on Home)

    static let DAILY_QUESTIONS: [(q: String, goal: Bool)] = [
        ("what'd you get into today?", false),
        ("anything new you want to try?", false),
        ("what's your goal this week?", true),
    ]

    /// today's one question (rotates by day)
    var dailyQuestion: (q: String, goal: Bool) {
        let day = Int(Date().timeIntervalSince1970 / 86_400)
        return Self.DAILY_QUESTIONS[day % Self.DAILY_QUESTIONS.count]
    }

    var dailyQuestionDone: Bool { UserDefaults.standard.string(forKey: "rilo.dailyQ") == dateKey }
    /// the 🌙 shows (redraws when it's answered: followUpTick)
    var dailyQuestionOpen: Bool { _ = followUpTick; return !dailyQuestionDone }

    /// their answer: each thing they name (split on commas / "and") goes
    /// into their hobbies or goals
    func answerDailyQuestion(_ text: String) {
        let goal = dailyQuestion.goal
        let parts = text.lowercased()
            .replacingOccurrences(of: " and ", with: ",")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0.count <= 40 }
        for p in parts { addAbout(p, goal: goal) }
        UserDefaults.standard.set(dateKey, forKey: "rilo.dailyQ")
        awardXp(5)
        followUpTick += 1
    }

    // MARK: patterns from the unlock reasons + times

    /// when they usually reach for their apps (from the last 14 days of
    /// unlock reasons): the hour it starts and the reason they give most.
    /// Needs at least 3 unlocks in the same part of the day.
    var scrollPattern: (fromHour: Int, label: String, reason: String, count: Int)? {
        let cutoff = JS.nowMs - 14 * 86_400_000
        let recent = checkins.filter { $0.at >= cutoff }
        let parts: [(from: Int, to: Int, label: String)] = [
            (6, 12, "in the morning"), (14, 18, "after school"), (18, 21, "in the evening"), (21, 24, "at night"),
        ]
        var best: (Int, String, String, Int)? = nil
        for part in parts {
            let inPart = recent.filter {
                let h = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: $0.at / 1000))
                return h >= part.from && h < part.to
            }
            guard inPart.count >= 3 else { continue }
            let reasons = Dictionary(grouping: inPart, by: { $0.why.isEmpty ? $0.reason : $0.why })
            let top = reasons.max { $0.value.count < $1.value.count }?.key ?? "something"
            if best == nil || inPart.count > best!.3 { best = (part.from, part.label, top, inPart.count) }
        }
        return best.map { (fromHour: $0.0, label: $0.1, reason: $0.2, count: $0.3) }
    }

    /// show the pattern's suggestion on Home in the 2 hours before it starts
    func patternDue(now: Date = Date()) -> (fromHour: Int, label: String, reason: String, count: Int)? {
        guard let p = scrollPattern else { return nil }
        let h = Calendar.current.component(.hour, from: now)
        return h >= p.fromHour - 2 && h < p.fromHour ? p : nil
    }
}

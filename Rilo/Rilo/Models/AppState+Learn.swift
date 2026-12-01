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
        /// when it was last answered (ms); nil = saved before this existed
        var at: Double? = nil
    }

    /// "how rilo's suggestions went" keeps only this many, newest first
    static let KEEP = 5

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
        let now = Date().timeIntervalSince1970 * 1000
        if done { s.done += 1 } else { s.skipped += 1 }
        s.at = now
        all[text] = s
        scores = trimmed(all)
        if !done {
            /* the 👎 week lives here, apart from the list, so it still
               works after the list drops the idea */
            var at = skippedAt
            at[text] = now
            skippedAt = at.filter { now - $0.value < HIDE_MS }
        }
    }

    /// the KEEP newest (older ones are dropped from storage too)
    static func trimmed(_ all: [String: Score]) -> [String: Score] {
        guard all.count > KEEP else { return all }
        let keep = recent(all).prefix(KEEP).map(\.key)
        return all.filter { keep.contains($0.key) }
    }

    /// newest first
    static func recent(_ all: [String: Score]) -> [(key: String, value: Score)] {
        all.sorted { ($0.value.at ?? 0, $0.key) > ($1.value.at ?? 0, $1.key) }
    }

    static func forget(_ text: String) {
        var all = scores
        all.removeValue(forKey: text)
        scores = all
        /* and its 👎 hide, so forgetting really forgets */
        var at = skippedAt
        at.removeValue(forKey: text)
        skippedAt = at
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
        followUpTick += 1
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

    var dailyQuestionDone: Bool { UserDefaults.standard.string(forKey: "rilo.dailyQ") == dateKey }
    /// the 🌙 shows (redraws when it's answered: followUpTick)
    var dailyQuestionOpen: Bool { _ = followUpTick; return !dailyQuestionDone }

    // MARK: patterns from the unlock reasons + times

    /// when they usually reach for their apps (from the last 14 days of
    /// unlock reasons): the hour it starts and the reason they give most.
    /// Needs at least 3 unlocks in the same part of the day.
    var scrollPattern: (fromHour: Int, label: String, reason: String, count: Int)? {
        let cutoff = JS.nowMs - 14 * 86_400_000
        let recent = checkins.filter { $0.at >= cutoff }
        /* every hour belongs somewhere; "after school" only when they have school */
        let parts: [(from: Int, to: Int, label: String)] = [
            (6, 12, "in the morning"), (12, 14, "around lunch"),
            (14, 18, school.on ? "after school" : "in the afternoon"), (18, 21, "in the evening"),
            (21, 24, "at night"), (0, 6, "late at night"),
        ]
        var best: (Int, String, String, Int)? = nil
        for part in parts {
            let inPart = recent.filter {
                let h = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: $0.at / 1000))
                return h >= part.from && h < part.to
            }
            guard inPart.count >= 3 else { continue }
            /* group by the reason they tapped, said in its own words */
            let reasons = Dictionary(grouping: inPart, by: { $0.reason })
            let topId = reasons.max { $0.value.count < $1.value.count }?.key ?? ""
            let top = (CheckInView.REASONS + Addons.CHECKIN_REASONS).first { $0.id == topId }?.label ?? "something"
            if best == nil || inPart.count > best!.3 { best = (part.from, part.label, top, inPart.count) }
        }
        return best.map { (fromHour: $0.0, label: $0.1, reason: $0.2, count: $0.3) }
    }

    /// what rilo knows ▸ from your calendar: things that come back every
    /// week ("basketball practice mon + wed", "church sun"), minus the ones
    /// they deleted
    var calendarRegulars: [(title: String, line: String)] {
        guard calendar.on else { return [] }
        let order = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
        let byTitle = Dictionary(grouping: calendarEvents, by: \.title)
        return byTitle.compactMap { title, evs -> (title: String, line: String)? in
            guard !about.hiddenCal.contains(title) else { return nil }
            let days = Array(Set(evs.map(\.day))).sorted { (order.firstIndex(of: $0) ?? 9) < (order.firstIndex(of: $1) ?? 9) }
            guard days.count >= 2 || evs.contains(where: \.repeats) else { return nil }
            return (title, "\(title) \(days.joined(separator: " + "))")
        }
        .sorted { $0.line < $1.line }
    }

    /// deleted from what rilo knows: never shown again
    func hideCalendarRegular(_ title: String) {
        if !about.hiddenCal.contains(title) { about.hiddenCal.append(title) }
    }

    /// what rilo knows ▸ patterns, in words (nil until there's enough)
    var patternLine: String? {
        guard let p = scrollPattern else { return nil }
        let why: String
        switch p.reason {
        case "bored", "i'm bored": why = "when you're bored"
        case "need it": why = "when you need it"
        case "a break": why = "for a break"
        case "something", "something else", "no reason given": why = "for different reasons"
        default: why = "for \(p.reason)"
        }
        return "you usually reach for your apps \(p.label), mostly \(why)."
    }

    /// show the pattern's suggestion on Home in the 2 hours before it starts
    func patternDue(now: Date = Date()) -> (fromHour: Int, label: String, reason: String, count: Int)? {
        guard let p = scrollPattern else { return nil }
        let h = Calendar.current.component(.hour, from: now)
        return h >= p.fromHour - 2 && h < p.fromHour ? p : nil
    }
}

// MARK: - the 🌙 check-in that learns (CheckInBank), saved for real

extension AppState {
    /// Save one answer where it belongs (About: tiles / details / why /
    /// scroll times / facts, all in the saved state, so it survives the
    /// app being closed). `qid` marks a bank question answered forever.
    /// Returns the lines for "here's what i got".
    @discardableResult
    func saveCheckInAnswer(_ raw: String, save: CheckInBank.Save, qid: String?) -> [String] {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return [] }
        var a = about
        var got: [String] = []
        /* "idk" / "nothing" is not a fact about them: nothing saved (the
           question still counts as asked) */
        let yesNoQ: Bool = { switch save { case .yesNo, .homePractice: return true; default: return false } }()
        /* "my dog died" / "i hate this app": not a fact, hobby or goal */
        if (!yesNoQ && Listen.isNonAnswer(text)) || SadNews.line(for: text) != nil {
            if let qid, !a.answeredQs.contains(qid) { a.answeredQs.append(qid) }
            about = a
            return []
        }
        switch save {
        case .hobbies:
            let parts = text.replacingOccurrences(of: " and ", with: ",").replacingOccurrences(of: " & ", with: ",")
                .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && $0.count <= 40 }
            for p in parts {
                /* a chip ("sports") or a word Rilo knows ("tennis") */
                if AboutModel.WORDS[p] != nil {
                    AboutModel.addWords(&a, p)
                    got.append("into \(p)")
                    continue
                }
                /* "i play basketball" → sports / basketball, not "other";
                   "i don't play basketball anymore" → nothing */
                let heard = Listen.hobbiesIn(p)
                if !heard.isEmpty {
                    for h in heard { AboutModel.addWords(&a, h) }
                    got.append("into \(Listen.joinNice(heard))")
                } else if !Listen.hasNegation(p), let (tile, detail) = Self.wordHit(p) {
                    AboutModel.add(&a, tile: tile, detail: detail)
                    got.append("into \(detail ?? tile)")
                } else if Self.plainHobby(p) {
                    /* "fishing": kept as they typed it */
                    AboutModel.addWords(&a, p)
                    got.append("into \(p)")
                }
            }
        case .why:
            AboutModel.addGoal(&a, text)
            got.append("why: \(a.why ?? text)")
        case .scroll:
            let hits = Profile.SCROLL_TIMES.filter { text.contains($0.label) || text.contains($0.id) }.map(\.id)
            if hits.isEmpty { a.facts.append("scrolls most: \(text)"); got.append("scrolls most: \(text)") }
            else {
                a.scrollWhen = Array(Set((a.scrollWhen ?? []) + hits))
                got.append("scrolls most: " + Profile.SCROLL_TIMES.filter { hits.contains($0.id) }.map(\.label).joined(separator: ", "))
            }
        case .fact(let prefix):
            let f = "\(prefix): \(String(text.prefix(80)))"
            if !a.facts.contains(f) { a.facts.append(f) }
            /* a hobby inside a fact also lands on its tile, so IdeaBank's
               suggestions use it, but only for things they really DO:
               "good at: drawing", "with an extra hour: guitar". Not "wants
               to try", "hardest class: art", "hardest app: youtube videos" */
            if ["good at", "with an extra hour"].contains(prefix) {
                let heard = Listen.hobbiesIn(text)
                if !heard.isEmpty { for h in heard { AboutModel.addWords(&a, h) } }
                else if !Listen.hasNegation(text), let (tile, detail) = Self.wordHit(text) {
                    AboutModel.add(&a, tile: tile, detail: detail)
                }
            }
            got.append(f)
        case .yesNo(let yes, let no):
            /* only a clear yes / no picks a side; anything else is saved in
               their own words ("scrolls in bed: every night lol") */
            let clearNo = JS.test("^(no|nope|nah|not really|never|not)\\b", text)
            let f = Self.isYes(text) ? yes : clearNo ? no : "\(yes): \(String(text.prefix(60)))"
            if !a.facts.contains(f) { a.facts.append(f) }
            got.append(f)
        case .homePractice:
            if Self.isYes(text) {
                AboutModel.add(&a, tile: "sports", detail: AboutModel.HOME_PRACTICE)
                got.append("can practice at home")
            } else {
                a.details["sports"]?.removeAll { $0 == AboutModel.HOME_PRACTICE }
                got.append("practices away from home")
            }
        }
        if let qid, !a.answeredQs.contains(qid) { a.answeredQs.append(qid) }
        about = a
        track("checkin2", "answered \(qid ?? "follow-up")")
        return got
    }

    /// typed words that can be kept as a hobby of their own ("fishing",
    /// "rock climbing"): 1 to 3 words, no no / not / quit, no verb or
    /// "i" ("i hate this app" is a sentence, not a hobby), no hard news
    static func plainHobby(_ t: String) -> Bool {
        let words = Listen.tokens(t)
        guard (1...3).contains(words.count), !Listen.hasNegation(t), SadNews.line(for: t) == nil,
              !Listen.isNonAnswer(t), !Listen.isQuestion(t) else { return false }
        let notHobby: Set<String> = [
            "i", "i'm", "im", "i've", "me", "my", "you", "your", "it", "this", "that", "is", "are", "am", "was",
            "were", "be", "been", "do", "does", "did", "have", "has", "had", "like", "love", "hate", "want",
            "wanna", "play", "go", "get", "got", "make", "watch", "think", "know", "feel", "need", "app", "phone",
        ]
        return !words.contains(where: notHobby.contains)
    }

    /// the longest known hobby word inside what they said
    static func wordHit(_ t: String) -> (String, String?)? {
        let s = " " + t.lowercased() + " "
        guard let k = AboutModel.WORDS.keys.sorted(by: { $0.count > $1.count })
            .first(where: { s.contains(" \($0) ") || s.contains(" \($0),") || s.contains(" \($0).") }) else { return nil }
        return AboutModel.WORDS[k]
    }

    static func isYes(_ t: String) -> Bool {
        /* the first word decides ("yoga" or "yesterday…" isn't a yes) */
        let s = t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let first = s.split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? ""
        let yes: Set<String> = ["y", "yes", "yeah", "yea", "ya", "yep", "yup", "sure", "ok", "okay", "definitely", "totally", "kinda", "sometimes"]
        return yes.contains(first) || s.hasPrefix("i do") || s.hasPrefix("i can") || s.hasPrefix("of course")
    }

    /// the check-in is over for today: the 🌙 goes, the next one opens on
    /// another topic, and chat says "anything else on your mind?"
    func finishCheckIn(topic: String?) {
        if let topic { about.lastQTopic = topic }
        UserDefaults.standard.set(dateKey, forKey: "rilo.dailyQ")
        /* xp only when he really asked something today */
        if topic != nil { awardXp(5) }
        followUpTick += 1
    }

    // MARK: facts, editable in You ▸ what rilo knows about you

    func editFact(_ old: String, to new: String) {
        let t = new.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard about.facts.contains(old), t != old else { return }
        /* emptied = deleted, the same as ✕ (so chat can't learn it back) */
        if t.isEmpty { forget(old); return }
        /* the old wording is forgotten; no duplicates */
        forget(old)
        if !about.facts.contains(t) { about.facts.append(t) }
    }

    func deleteFact(_ f: String) { forget(f) }
}

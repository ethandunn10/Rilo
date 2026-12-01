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

    /// "how rilo's suggestions went" shows this many at first, newest
    /// first (the rest behind "see all")
    static let KEEP = 5
    /// how many Rilo remembers (and ranks by). Every one of them is shown
    /// under "see all" and can be deleted there.
    static let STORE = 30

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

    /// the STORE newest (older ones are dropped from storage too). It used
    /// to keep only 5, so a 👍 was forgotten after 5 more answers.
    static func trimmed(_ all: [String: Score]) -> [String: Score] {
        guard all.count > STORE else { return all }
        let keep = recent(all).prefix(STORE).map(\.key)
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
        let recent = patternCheckins()
        /* the same bar as the patterns box: 5+ unlocks over 2+ days, or
           Rilo doesn't claim a pattern (RILO_RULES §1) */
        let cal = Calendar.current
        let days = Set(recent.map { cal.startOfDay(for: Date(timeIntervalSince1970: $0.at / 1000)) })
        guard recent.count >= Self.PATTERN_MIN_UNLOCKS, days.count >= 2 else { return nil }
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
            /* group by the reason they tapped (or typed), in their words */
            let reasons = Dictionary(grouping: inPart, by: Self.reasonWords).mapValues(\.count)
            let top = reasons.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key ?? "something else"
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

    // MARK: what rilo knows ▸ patterns (real unlocks only, never made up)

    /// "start patterns over" in what rilo knows: patterns only use unlocks
    /// after this (ms). The unlocks themselves stay (Progress uses them).
    static let PATTERNS_FROM_KEY = "rilo.patternsFrom"
    /// at least this many unlocks, on 2+ different days, before any pattern
    static let PATTERN_MIN_UNLOCKS = 5

    var patternsFrom: Double { UserDefaults.standard.double(forKey: Self.PATTERNS_FROM_KEY) }

    func restartPatterns() {
        UserDefaults.standard.set(JS.nowMs, forKey: Self.PATTERNS_FROM_KEY)
        track("patterns", "started over")
        followUpTick += 1
    }

    /// the unlocks patterns are made from: the last 14 days (since a start over)
    func patternCheckins(now: Double = JS.nowMs) -> [Checkin] {
        let cutoff = max(now - 14 * 86_400_000, patternsFrom)
        return checkins.filter { $0.at >= cutoff }
    }

    /// an unlock's reason in their words: the one they tapped ("bored"), or
    /// what they typed for "something else"
    static func reasonWords(_ c: Checkin) -> String {
        if c.reason == "custom" {
            let w = c.why.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return w.isEmpty || w == "no reason given" || w == "something else" ? "something else" : String(w.prefix(30))
        }
        return (CheckInView.REASONS + Addons.CHECKIN_REASONS).first { $0.id == c.reason }?.label ?? c.reason
    }

    /// 21 → "9–11pm", 11 → "11am–1pm", 22 → "10pm–12am" (the 2 hours from h)
    static func hourSpan(_ h: Int) -> String {
        func clock(_ x: Int) -> (Int, String) {
            let x = ((x % 24) + 24) % 24
            return (x % 12 == 0 ? 12 : x % 12, x < 12 ? "am" : "pm")
        }
        let (a, am) = clock(h), (b, bm) = clock(h + 2)
        return am == bm ? "\(a)–\(b)\(bm)" : "\(a)\(am)–\(b)\(bm)"
    }

    /// What rilo knows ▸ patterns, from their REAL unlocks (reason + time +
    /// app + how long it lasted), last 14 days. Empty until there are at
    /// least 5 unlocks on 2+ days: then the page says so honestly.
    var patterns: [ScrollPatternLine] { patterns(now: JS.nowMs) }

    func patterns(now: Double) -> [ScrollPatternLine] {
        let cs = patternCheckins(now: now)
        let cal = Calendar.current
        let days = Set(cs.map { cal.startOfDay(for: Date(timeIntervalSince1970: $0.at / 1000)) })
        guard cs.count >= Self.PATTERN_MIN_UNLOCKS, days.count >= 2 else { return [] }
        let n = cs.count
        var out: [ScrollPatternLine] = []
        /* the 2 hours with the most unlocks (3+ of them) */
        let hours = cs.map { cal.component(.hour, from: Date(timeIntervalSince1970: $0.at / 1000)) }
        var bestH = 0, bestN = 0
        for h in 0..<24 {
            let k = hours.filter { $0 == h || $0 == (h + 1) % 24 }.count
            if k > bestN { bestH = h; bestN = k }
        }
        if bestN >= 3 {
            out.append(ScrollPatternLine(text: "you unlock your apps most \(Self.hourSpan(bestH)) (\(bestN) of \(n) unlocks)"))
        }
        /* the reason they give most (2+ times, and a real one) */
        let reasons = Dictionary(grouping: cs, by: Self.reasonWords).mapValues(\.count)
        if let top = reasons.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), top.value >= 2, top.key != "something else" {
            out.append(ScrollPatternLine(text: "your top reason: \(top.key) (\(top.value) of \(n) unlocks)"))
        }
        /* the app they unlock most (only when there's more than one) */
        let apps = Dictionary(grouping: cs, by: \.app).mapValues(\.count)
        if apps.count >= 2, let top = apps.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), top.value >= 3 {
            out.append(ScrollPatternLine(text: "(\(top.value) of \(n) unlocks)", app: top.key))
        }
        /* how long an open really lasts, and how often it ran over */
        let finished = cs.filter { $0.gone != nil }
        if finished.count >= 3 {
            let avg = finished.compactMap(\.gone).reduce(0, +) / Double(finished.count)
            out.append(ScrollPatternLine(text: "an open lasts about \(max(1, Int(avg.rounded()))) min"))
            let over = finished.filter { $0.over == true }.count
            if over > 0 {
                out.append(ScrollPatternLine(text: "you stayed past your time on \(over) of \(finished.count) opens"))
            }
        }
        return out
    }

    // MARK: one good question when rilo knows little

    /// fewer than 5 things known (hobbies + whys + facts)
    var knowsLittle: Bool { AboutModel.hobbies(about).count + about.whys.count + about.facts.count < 5 }

    /// what rilo knows ▸ "rilo wants to know": the next check-in question
    /// they haven't answered (nil once rilo knows enough)
    var learnQuestion: CheckInBank.Question? {
        knowsLittle ? CheckInBank.next(about: about, avoidTopic: nil) : nil
    }
}

/// one line of what rilo knows ▸ patterns. `app` is drawn by AppName first
/// (a real Screen Time app's name can't be read as text), then `text`.
nonisolated struct ScrollPatternLine: Hashable, Sendable {
    var text: String
    var app: String? = nil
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
            /* "i don't scroll in bed" is not a scroll time */
            var hits = Listen.hasNegation(text) ? []
                : Profile.SCROLL_TIMES.filter { text.contains($0.label) || text.contains($0.id) }.map(\.id)
            /* their own words for the same times ("before bed" = bedtime);
               a plain "at night" stays in their words (bedtime or late? never guessed) */
            if hits.isEmpty && !Listen.hasNegation(text) {
                let same: [(String, String)] = [
                    ("wake up", "morning"), ("before school", "morning"), ("after class", "afterschool"),
                    ("in bed", "bedtime"), ("before bed", "bedtime"), ("before i sleep", "bedtime"),
                    ("midnight", "latenight"), ("can't sleep", "latenight"), ("cant sleep", "latenight"),
                ]
                hits = Array(Set(same.filter { text.contains($0.0) }.map { $0.1 }))
            }
            if hits.isEmpty {
                let f = "scrolls most: \(String(text.prefix(60)))"
                if !a.facts.contains(f) { a.facts.append(f) }
                got.append(f)
            }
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

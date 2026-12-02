import Foundation

/// "tell rilo what to change" on the Plan tab, read by plain rules first:
///   move aligners to 10      → the item whose WORDS match, to the time that
///                              makes sense next to its current time (10:00pm)
///   add homework 7-8         → a new item today, 7:00pm till 8:00pm
///   delete practice          → gone
/// Anything else goes to the on-device model (if the phone has one), and
/// whatever comes back is checked the same way. When Rilo isn't sure which
/// item or which time, he asks instead of guessing. His reply is written
/// from the schedule AFTER the change, so he never says he did something he
/// didn't.
nonisolated enum PlanTell {
    enum Outcome: Equatable {
        /// do it
        case edit(PlanEdit)
        /// ask first ("did you mean change aligners at 10:00pm?"), do it on yes
        case ask(String, PlanEdit)
        /// just say this (couldn't find it, it's from the calendar, ...)
        case say(String)
        /// "which one?": one button per item they could mean, and what
        /// tapping it does
        case choose(String, [Choice])
    }

    /// one "which one?" button: its label ("practice at 5:00pm") and what
    /// a tap does (do it, or ask about the time first)
    struct Choice: Equatable {
        var label: String
        var then: Outcome
    }

    static let DIDNT_GET = "didn't get that. try \u{201C}move practice to 7\u{201D}, \u{201C}add guitar 5-6\u{201D} or \u{201C}sync my calendar\u{201D}."

    /// "sync my calendar", "i updated my calendar, check it", "check my
    /// calendar", "refresh calendar", "my calendar changed", "i updated
    /// practice in my calendar, check it". NOT when it also says a time or
    /// asks for an edit ("update my calendar so practice is at 7" is a
    /// move). Naming an item is fine: a sync re-reads everything anyway.
    /// (`items` is kept so callers don't change.)
    static func isSync(_ raw: String, items: [TodayItem] = []) -> Bool {
        /* typos too: "syncc my calender", "chekc my calendar" */
        let t = normalize(raw).split(separator: " ").map { w in
            fix(String(w), to: SYNC_WORDS) ?? String(w)
        }.joined(separator: " ")
        guard JS.test(#"\b(calendar|cal|schedule)\b"#, t) else { return false }
        guard JS.test(#"\b(sync|resync|re-sync|check|recheck|re-check|refresh|reload|re-read|reread|update|updated|changed|look at|pull)\b"#, t)
        else { return false }
        if JS.test(#"\b(move|moved|push|shift|reschedule|put|add|delete|remove|cancel|drop|rename)\b"#, t) { return false }
        return times(in: t).isEmpty
    }

    /// every time written in the text, as the minutes it could mean
    /// ("7" → 7:00am and 7:00pm, "7pm" → 7:00pm, "noon" → 12:00pm)
    static func times(in raw: String) -> Set<Int> {
        let t = colonTimes(raw.lowercased())
        var out: Set<Int> = []
        if JS.test(#"\bnoon\b"#, t) { out.insert(720) }
        if JS.test(#"\bmidnight\b"#, t) { out.insert(0) }
        for m in JS.matches(#"(?:^|[^\d:])(\d{1,2})(?::(\d{2}))?\s*(am|pm|a|p)?(?![\d:a-z])"#, t) {
            guard let h = m[1].flatMap(Int.init), h <= 23 else { continue }
            let mins = m[2].flatMap(Int.init) ?? 0
            guard mins <= 59 else { continue }
            if let ap = m[3] {
                guard (1...12).contains(h) else { continue }
                out.insert((h % 12 + (ap.hasPrefix("p") ? 12 : 0)) * 60 + mins)
            } else if h == 0 || h >= 12 {
                out.insert(h * 60 + mins)
            } else {
                out.insert(h * 60 + mins); out.insert((h + 12) * 60 + mins)
            }
        }
        return out
    }

    // MARK: reading the words

    /// nil = not one of the simple shapes (ask the model, if there is one)
    static func understand(_ raw: String, items: [TodayItem], nowMins: Int) -> Outcome? {
        let t = fixVerb(normalize(raw))
        if t.isEmpty { return .say(DIDNT_GET) }
        let time = #"(noon|midnight|\d{1,2}(?::\d{2})?\s*(?:am|pm|a|p)?)"#

        /* move <thing> to <time> */
        if let m = JS.match(#"^(?:move|change|push|shift|reschedule|put)\s+(.+?)\s+(?:to|at|till|until|for)\s+"# + time + "$", t),
           let what = m[1], let when = m[2] {
            return move(what, when, items: items, nowMins: nowMins)
        }
        /* add <thing> [at|from] <time>[-<time>] */
        if let m = JS.match(#"^(?:add|i have|i've got|ive got|i got|schedule|plan)\s+(.+?)\s+(?:at\s+|from\s+|@\s*)?"# + time
                            + #"(?:\s*(?:-|to|till|until)\s*"# + time + ")?$", t),
           let what = m[1], let when = m[2] {
            return add(what, when, m.count > 3 ? m[3] : nil, nowMins: nowMins)
        }
        /* delete <thing> */
        if let m = JS.match(#"^(?:delete|remove|cancel|drop|get rid of|take off|scrap)\s+(.+)$"#, t), let what = m[1] {
            return remove(what, items: items)
        }
        return nil
    }

    /// "move meeting to 4:15 and rilo to 5" → ["move meeting to 4:15",
    /// "move rilo to 5"] (the verb carries over). One command → [].
    static func clauses(_ raw: String) -> [String] {
        let t = normalize(raw)
        let parts = t.components(separatedBy: " and then ")
            .flatMap { $0.components(separatedBy: " and ") }
            .flatMap { $0.components(separatedBy: " then ") }
            .flatMap { $0.components(separatedBy: " also ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard parts.count > 1 else { return [] }
        var verb = ""
        return parts.map { p in
            if let m = JS.match(#"^(move|change|push|shift|reschedule|put|add|schedule|plan|delete|remove|cancel|drop)\b"#, p),
               let v = m[1] {
                verb = v
                return p
            }
            return verb.isEmpty ? p : verb + " " + p
        }
    }

    /// two or more commands in one message: every one has to be understood,
    /// then they're done together (asked first if any part was a guess).
    /// nil = not that shape, or a part didn't make sense (the model tries).
    static func understandAll(_ raw: String, items: [TodayItem], nowMins: Int) -> Outcome? {
        let parts = clauses(raw)
        guard parts.count > 1 else { return nil }
        var merged = PlanEdit(reply: "")
        var unsure = false
        for p in parts {
            guard let out = understand(p, items: items, nowMins: nowMins) else { return nil }
            switch out {
            case .edit(let e): merged = join(merged, e)
            case .ask(_, let e): merged = join(merged, e); unsure = true
            default: return nil
            }
        }
        return unsure ? .ask(question(merged), merged) : .edit(merged)
    }

    static func join(_ a: PlanEdit, _ b: PlanEdit) -> PlanEdit {
        var out = a
        out.add += b.add
        out.remove += b.remove
        out.removeIds += b.removeIds
        out.move += b.move
        out.hobbies += b.hobbies
        out.goals += b.goals
        out.deleteOutside = a.deleteOutside || b.deleteOutside
        return out
    }

    /// "move ethan x crustdata to 4:15pm and final rilo touches to 5:00pm?"
    static func question(_ e: PlanEdit) -> String {
        var bits: [String] = []
        bits += e.move.map { "move \($0.title) to \(Addons.fmtClock($0.start))" }
        bits += e.add.map { "add \($0.title) at \(Addons.fmtClock($0.start))" }
        bits += e.remove.map { "remove \($0)" }
        return bits.joined(separator: " and ") + "?"
    }

    static func normalize(_ s: String) -> String {
        var t = s.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\n", with: " ")
        t = JS.replaceAll(#"\s+"#, in: t, with: " ")
        /* "1030" / "10 30" / "10.30" → "10:30" (before the dots go) */
        t = colonTimes(t)
        /* "4:15and rilo to 5" → "4:15 and rilo to 5" */
        if let re = try? NSRegularExpression(pattern: #"(\d(?:am|pm)?)(and|then)\b"#) {
            t = re.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "$1 $2")
        }
        t = JS.replaceAll(#"[.!?,"“”]+"#, in: t, with: "")
        t = JS.replaceAll(#"\s+"#, in: t, with: " ")
        t = JS.replaceAll(#"\s+(today|tonight|please|pls)$"#, in: t, with: "")
        return t.trimmingCharacters(in: .whitespaces)
    }

    /// Times written without a colon, as h:mm so every reader below gets
    /// them: "1030" / "930" / "10 30" / "10.30" / "1030pm" → "10:30" /
    /// "9:30" / "10:30pm". With no colon or dot it has to look like a time
    /// (ends in :00, :05 … :55) AND sit where a time goes (after "at",
    /// "to", "from"…, before am/pm, "-", "to"…, or at the end), so "100
    /// pushups" and "math 101" stay as they are.
    static func colonTimes(_ s: String) -> String {
        guard let re = JS.regex(#"(?<![\d:.a-z])(\d{1,2})([. ]?)([0-5]\d)(?![\d:])"#) else { return s }
        let ns = s as NSString
        let out = NSMutableString(string: s)
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)).reversed() {
            let hs = ns.substring(with: m.range(at: 1)), sep = ns.substring(with: m.range(at: 2))
            let ms = ns.substring(with: m.range(at: 3))
            guard let h = Int(hs), let mm = Int(ms), h <= 23, mm <= 59 else { continue }
            if sep != "." {
                let before = ns.substring(to: m.range.location)
                let after = ns.substring(from: m.range.location + m.range.length)
                guard mm % 5 == 0 else { continue }
                if JS.test(#"^\s*(?:min|mins|minute|minutes|h|hr|hrs|hour|hours)\b"#, after) { continue }
                let ampm = JS.test(#"^\s*(?:am|pm|a|p)(?![a-z])"#, after)
                let timeBefore = JS.test(#"(?:(?:^|\s)(?:at|to|from|till|until|@)|-)\s*$"#, before)
                let timeAfter = JS.test(#"^\s*(?:$|-|(?:to|till|until|and|or|today|tonight)\b)"#, after)
                guard ampm || timeBefore || timeAfter else { continue }
            }
            out.replaceCharacters(in: m.range, with: hs + ":" + ms)
        }
        return out as String
    }

    // MARK: typos

    /// the words that start a change ("move practice to 7")
    static let VERBS = ["move", "change", "shift", "reschedule", "schedule", "delete", "remove", "cancel"]
    /// the words that make a "sync my calendar"
    static let SYNC_WORDS = ["calendar", "schedule", "sync", "resync", "check", "recheck", "refresh", "reload", "update"]
    /// real words that look like a typo of a verb: never "fixed"
    private static let REAL_WORDS: Set<String> = ["more", "mode", "movie", "mover", "remote", "chance", "charge", "chase", "shirt", "delta"]

    /// A typo: 1 letter off in a 4-6 letter word, 2 in a 7+ letter word
    /// (two letters swapped count as 1). Shorter words and numbers: exact.
    static func typo(_ a: String, _ b: String) -> Bool {
        let n = min(a.count, b.count)
        let allowed = n >= 7 ? 2 : (n >= 4 ? 1 : 0)
        guard allowed > 0, abs(a.count - b.count) <= allowed,
              a.allSatisfy(\.isLetter), b.allSatisfy(\.isLetter) else { return false }
        return edits(a, b) <= allowed
    }

    /// the word `w` is a typo of ("calender" → "calendar"): same first
    /// letter, the closest one. nil = not a typo of any of them.
    static func fix(_ w: String, to list: [String]) -> String? {
        guard !list.contains(w), !REAL_WORDS.contains(w), let f = w.first else { return nil }
        let near = list.filter { $0.first == f && typo(w, $0) }
        return near.min { edits(w, $0) < edits(w, $1) }
    }

    /// the first word, if it's a misspelled command: "mvoe practice to 7"
    /// → "move practice to 7", "delte aligners" → "delete aligners",
    /// "ad guitar 5-6" → "add guitar 5-6". The rest stays as they wrote it.
    static func fixVerb(_ t: String) -> String {
        guard let sp = t.firstIndex(of: " ") else { return t }
        let first = String(t[..<sp]), rest = String(t[sp...])
        if ["ad", "addd", "aad", "adf"].contains(first) { return "add" + rest }
        if let v = fix(first, to: VERBS) { return v + rest }
        return t
    }

    /// "practice at 5:00pm" / "practice (no time)": how a "which one?"
    /// button names an item
    static func label(_ item: TodayItem) -> String {
        "\(item.title) \(item.start.map { "at " + Addons.fmtClock($0) } ?? "(no time)")"
    }

    private static func move(_ what: String, _ when: String, items: [TodayItem], nowMins: Int? = nil) -> Outcome {
        switch pickOrKind(what, in: items) {
        case .none:
            return .say("i couldn't find \u{201C}\(what)\u{201D} on today's plan.")
        case .many(let found):
            let choices = found.prefix(3).map { Choice(label: label($0), then: moveOne($0, when, nowMins: nowMins)) }
            return .choose("which one?", Array(choices))
        case .one(let item):
            let out = moveOne(item, when, nowMins: nowMins)
            /* only a typo matched it: ask, never act on a guess */
            if !saidExactly(what, item), case .edit(let e) = out {
                let at = e.move.first.map { " at " + Addons.fmtClock($0.start) } ?? ""
                return .ask("did you mean \(item.title)\(at)?", e)
            }
            return out
        }
    }

    /// every word they typed is really in the title (a plural or longer
    /// form counts, and a typo in a 6+ letter word), not a short-word guess
    static func saidExactly(_ what: String, _ item: TodayItem) -> Bool {
        var w = what
        if let m = JS.match(#"^(.+?)\s+(?:at|@|from)\s+\S+$"#, what), let x = m[1] { w = x }
        let have = words(item.title)
        /* a typo in a long word is clear enough ("practce"); a short one
           could be a different word ("read" vs "road"): ask. Another
           name for it ("gym" for "workout") always asks first */
        /* (times and numbers like "12:30" pick the item, they're not its name) */
        return words(w).filter { !$0.allSatisfy(\.isNumber) && !["am", "pm"].contains($0) }
            .allSatisfy { x in have.contains { close(x, $0) || (x.count >= 6 && x.first == $0.first && typo(x, $0)) } }
    }

    private static func moveOne(_ item: TodayItem, _ when: String, nowMins: Int? = nil) -> Outcome {
        let ref = item.start.map(Addons.toMins)
        /* (an "any time" item: read the time from now, like an add) */
        guard let r = resolve(when, near: ref, nowMins: ref == nil ? nowMins : nil) else { return .say(DIDNT_GET) }
        let start = hhmm(r.mins)
        let edit = PlanEdit(reply: "", move: [PlanEdit.Move(title: item.title, start: start, id: item.id)])
        if !r.sure { return .ask("did you mean \(item.title) at \(Addons.fmtClock(start))?", edit) }
        return .edit(edit)
    }

    private static func add(_ what: String, _ when: String, _ till: String?, nowMins: Int) -> Outcome {
        /* "practice tuesdays 6-8" / "gym every mon and wed": the days it repeats on */
        let dayRe = #"\b(?:on\s+|every\s+)?(mon|tues|tue|wednes|wed|thurs|thur|thu|fri|satur|sat|sun)(?:day)?s?\b(?:\s*(?:and|&)\s*)?"#
        let keys = ["mon": "mon", "tue": "tue", "tues": "tue", "wed": "wed", "wednes": "wed", "thu": "thu", "thur": "thu",
                    "thurs": "thu", "fri": "fri", "sat": "sat", "satur": "sat", "sun": "sun"]
        let days = JS.matches(dayRe, what).compactMap { $0[1].flatMap { keys[$0] } }
        var title = JS.replaceAll(dayRe, in: what, with: " ")
        title = JS.replaceAll(#"^(a|an|my|some)\s+"#, in: title.trimmingCharacters(in: .whitespaces), with: "")
        title = JS.replaceAll(#"\s+"#, in: title, with: " ").trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty, title.count <= 40, let s = resolve(when, near: nil, nowMins: nowMins) else { return .say(DIDNT_GET) }
        var end: String? = nil
        var sure = s.sure
        var start = s.mins
        if let till, let e = endTime(till, after: start, startText: when) {
            end = hhmm(e.end)
            /* "6-8pm": the pm on the end decides the start too */
            if let fixed = e.start { start = fixed; sure = true }
        }
        var seen: [String] = []
        for d in days where !seen.contains(d) { seen.append(d) }
        let edit = PlanEdit(reply: "", add: [PlanItem(title: title, start: hhmm(start), end: end, days: seen)])
        if !sure {
            return .ask("did you mean \(title) at \(Addons.fmtClock(hhmm(start)))?", edit)
        }
        return .edit(edit)
    }

    private static func remove(_ what: String, items: [TodayItem]) -> Outcome {
        switch pickOrKind(what, in: items) {
        case .none: return .say("i couldn't find \u{201C}\(what)\u{201D} on today's plan.")
        case .many(let found):
            let choices = found.prefix(3).map {
                Choice(label: label($0), then: .edit(PlanEdit(reply: "", remove: [$0.title], removeIds: [$0.id])))
            }
            return .choose("which one?", Array(choices))
        case .one(let item):
            let e = PlanEdit(reply: "", remove: [item.title], removeIds: [item.id])
            /* only a typo matched it: ask, never delete on a guess */
            return saidExactly(what, item) ? .edit(e) : .ask("did you mean delete \(item.title)?", e)
        }
    }

    // MARK: which item

    enum Match: Equatable { case none, one(TodayItem), many([TodayItem]) }

    private static let FILLER: Set<String> = ["the", "my", "a", "an", "reminder", "reminders", "thing", "event",
                                              "to", "for", "at", "of", "on", "it", "do", "go", "time", "today", "-", ":"]

    static func words(_ s: String) -> [String] {
        normalize(s).replacingOccurrences(of: ":", with: " ").split(separator: " ")
            .map { String($0).trimmingCharacters(in: CharacterSet.punctuationCharacters) }
            .filter { !$0.isEmpty && !FILLER.contains($0) }
    }

    /// same word, a plural, or a typo ("practce" = "practice")
    static func same(_ a: String, _ b: String) -> Bool {
        if close(a, b) { return true }
        if a.first == b.first && typo(a, b) { return true }
        return alike(a, b)
    }

    /// other names for the same thing ("gym" = "workout", "hw" =
    /// "homework"), so they don't have to say the exact title (Ethan, Dec 1)
    static let ALIKE: [[String]] = [
        ["workout", "workouts", "gym", "lift", "lifting", "weights", "training", "exercise"],
        ["basketball", "bball", "hoops", "hoop", "hooping", "shootaround"],
        ["homework", "hw", "study", "studying", "assignment", "assignments"],
        ["run", "running", "jog", "jogging"],
        ["walk", "walking", "stroll"],
        ["meeting", "call", "zoom", "facetime", "meet"],
        ["aligners", "aligner", "retainer", "retainers", "invisalign"],
        ["doctor", "dr", "doctors", "checkup"],
        ["dentist", "orthodontist", "ortho"],
        ["read", "reading", "book", "books"],
        ["nap", "rest"],
        ["dinner", "supper"],
        ["shower", "bath"],
        ["guitar", "gtr"],
        ["math", "maths", "calc", "calculus", "algebra"],
        ["english", "essay", "writing"],
        ["practice", "practise", "training session"],
        ["game", "match"],
    ]

    static func alike(_ a: String, _ b: String) -> Bool {
        for group in ALIKE {
            var hasA = false
            var hasB = false
            for g in group {
                if g == a { hasA = true }
                if g == b { hasB = true }
            }
            if hasA && hasB { return true }
        }
        return false
    }

    /// the same word or a plural / longer form ("aligner" = "aligners")
    static func close(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let (s, l) = a.count <= b.count ? (a, b) : (b, a)
        return s.count >= 3 && l.hasPrefix(s) && l.count - s.count <= 3
    }

    /// letters to add, drop, change or swap to get from a to b
    /// ("mvoe" → "move" is 1: a swap)
    private static func edits(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var d = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { d[i][0] = i }
        for j in 0...b.count { d[0][j] = j }
        for i in 1...a.count {
            for j in 1...b.count {
                d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1)
                }
            }
        }
        return d[a.count][b.count]
    }

    /// The item they mean, by its title AND any time they gave ("change
    /// aligners at 9:30pm", "the 9:30 aligners"). With a time, only items
    /// at that time count, so Rilo asks "which one?" only when two items
    /// still match after that.
    static func pick(_ what: String, in items: [TodayItem]) -> Match {
        let (words, at) = splitTime(what)
        guard let at else { return match(words, in: items) }
        let atTime = items.filter { i in i.start.map { at.contains(Addons.toMins($0)) } ?? false }
        return match(words, in: atTime)
    }

    /// words for a calendar event by what it IS, not its name ("move the
    /// meeting to 4" when it's called "ethan x crustdata")
    static let KIND_WORDS: Set<String> = ["meeting", "meetings", "call", "calls", "appointment", "appt",
                                          "zoom", "facetime", "interview", "event", "events", "session"]

    /// by its name first. Nothing by name and they only said what kind of
    /// thing it is ("the meeting", "my call at 3:30"): today's calendar
    /// events are the choices. Never acted on without a yes (saidExactly
    /// is false, so one → "did you mean …?", more → "which one?").
    private static func isKindWord(_ w: String) -> Bool {
        if KIND_WORDS.contains(w) { return true }
        for k in KIND_WORDS where same(w, k) { return true }
        return false
    }

    static func pickOrKind(_ what: String, in items: [TodayItem]) -> Match {
        let byName = pick(what, in: items)
        guard byName == .none else { return byName }
        let parts: (String, [Int]?) = splitTime(what)
        let at: [Int]? = parts.1
        let raw: [String] = normalize(parts.0).split(separator: " ").map { String($0) }
        let filler: Set<String> = ["the", "my", "a", "an", "that", "this", "today's", "todays"]
        var said: [String] = []
        for w in raw where !filler.contains(w) { said.append(w) }
        if said.isEmpty { return .none }
        for w in said where !isKindWord(w) { return .none }
        var events: [TodayItem] = []
        for i in items where i.source == .calendar {
            if let at {
                guard let st = i.start else { continue }
                if !at.contains(Addons.toMins(st)) { continue }
            }
            events.append(i)
        }
        switch events.count {
        case 0: return .none
        case 1: return .one(events[0])
        default: return .many(events)
        }
    }

    /// "change aligners at 9:30pm" → ("change aligners", [21:30]);
    /// "9:30 aligners" → ("aligners", [9:30am, 9:30pm]). No time → nil.
    static func splitTime(_ what: String) -> (String, [Int]?) {
        let time = #"(noon|midnight|\d{1,2}(?::\d{2})?\s*(?:am|pm|a|p)?)"#
        var words: String? = nil, when: String? = nil
        if let m = JS.match(#"^(.+?)\s+(?:at|@|from)\s+"# + time + "$", what) { words = m[1]; when = m[2] }
        else if let m = JS.match(#"^(?:the\s+)?"# + time + #"\s+(.+)$"#, what), let t = m[1], t.contains(":") || t.hasSuffix("m") {
            words = m[2]; when = t
        }
        guard let words, let when else { return (what, nil) }
        let t = when.trimmingCharacters(in: .whitespaces)
        if t == "noon" { return (words, [720]) }
        if t == "midnight" { return (words, [0]) }
        guard let m = JS.match(#"^(\d{1,2})(?::(\d{2}))?\s*(am|pm|a|p)?$"#, t), let h = m[1].flatMap(Int.init), h <= 23 else {
            return (what, nil)
        }
        let mins = m[2].flatMap(Int.init) ?? 0
        if let ap = m[3] { return (words, [(h % 12 + (ap.hasPrefix("p") ? 12 : 0)) * 60 + mins]) }
        if h == 0 || h >= 12 { return (words, [h * 60 + mins]) }
        return (words, [h * 60 + mins, (h + 12) * 60 + mins])
    }

    /// by its words, never "the first" or "the nearest" item. A word with a
    /// typo counts a bit less than a right one ("practce" finds practice,
    /// but "card" picks card over cart). On a tie the item named exactly
    /// wins ("practice" over "basketball practice"), then the one with the
    /// fewest extra words; still a tie → "which one?"
    static func match(_ what: String, in items: [TodayItem]) -> Match {
        let want = words(what)
        guard !want.isEmpty else { return .none }
        let scored: [(item: TodayItem, score: Double, extra: Int)] = items.map { item in
            let have = words(item.title)
            var hits = 0.0
            for w in want {
                if have.contains(w) { hits += 1 }
                else if have.contains(where: { close(w, $0) }) { hits += 0.95 }
                else if have.contains(where: { same(w, $0) }) { hits += 0.9 }
            }
            let extra = have.filter { h in !want.contains { same($0, h) } }.count
            return (item: item, score: hits / Double(want.count), extra: extra)
        }
        let best = scored.map(\.score).max() ?? 0
        guard best >= 0.5 else { return .none }
        let top = scored.filter { $0.score == best }
        if top.count == 1 { return .one(top[0].item) }
        /* the same words as the title ("practice" = "practice",
           "my aligners" ≠ "change aligners") */
        let exact = top.filter { words($0.item.title) == want }
        if exact.count == 1 { return .one(exact[0].item) }
        let fewest = top.map(\.extra).min() ?? 0
        let least = top.filter { $0.extra == fewest }.map(\.item)
        return least.count == 1 ? .one(least[0]) : .many(least)
    }

    // MARK: which time

    struct Time: Equatable { var mins: Int; var sure: Bool }

    /// "10" next to a 9:00pm item → 10:00pm, sure. No am/pm and both are
    /// about as close → not sure (Rilo asks). No item: the next one coming
    /// up today, and 1-6 is always the afternoon/evening.
    static func resolve(_ s: String, near ref: Int?, nowMins: Int?) -> Time? {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t == "noon" { return Time(mins: 720, sure: true) }
        if t == "midnight" { return Time(mins: 0, sure: true) }
        guard let m = JS.match(#"^(\d{1,2})(?::(\d{2}))?\s*(am|pm|a|p)?$"#, t),
              let h = m[1].flatMap(Int.init) else { return nil }
        let min = m[2].flatMap(Int.init) ?? 0
        guard h <= 23, min <= 59 else { return nil }
        if let ap = m[3] {
            guard (1...12).contains(h) else { return nil }
            let pm = ap.hasPrefix("p")
            return Time(mins: (h % 12 + (pm ? 12 : 0)) * 60 + min, sure: true)
        }
        if h == 0 || h >= 13 { return Time(mins: h * 60 + min, sure: true) }
        if h == 12 { return Time(mins: 720 + min, sure: ref == nil || abs((ref ?? 720) - 720) <= 360) }
        let am = h * 60 + min, pm = am + 720
        if let ref {
            let da = abs(am - ref), dp = abs(pm - ref)
            /* evening stays evening; a tie (6 next to noon) is a question */
            if abs(da - dp) < 120 { return Time(mins: pm, sure: false) }
            return Time(mins: da < dp ? am : pm, sure: true)
        }
        if h <= 6 { return Time(mins: pm, sure: true) }
        let now = nowMins ?? 0
        return Time(mins: now < am ? am : pm, sure: true)
    }

    /// the end of "7-8" / "6-8pm"; `start` is set when the end's am/pm
    /// fixes the start's ("6-8pm" → 6:00pm)
    static func endTime(_ s: String, after start: Int, startText: String) -> (end: Int, start: Int?)? {
        guard let e = resolve(s, near: start, nowMins: nil) else { return nil }
        var end = e.mins
        var newStart: Int? = nil
        let startHasAmPm = JS.test(#"(am|pm|a|p)$"#, startText) || startText == "noon"
        if JS.test(#"(am|pm|a|p)$"#, s) && !startHasAmPm, let sh = JS.match(#"^(\d{1,2})"#, startText)?[1].flatMap(Int.init), sh <= 12 {
            let pm = s.hasSuffix("pm") || s.hasSuffix("p")
            let fixed = (sh % 12 + (pm ? 12 : 0)) * 60 + start % 60
            if fixed < end { newStart = fixed }
        }
        let s0 = newStart ?? start
        while end <= s0 && end + 720 < 24 * 60 + s0 { end += 720 }
        guard end > s0, end < 24 * 60 else { return nil }
        return (end, newStart)
    }

    static func hhmm(_ mins: Int) -> String {
        let m = ((mins % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    // MARK: checking what the model made

    /// true when the user's own words name this title (at least half of
    /// its real words, and at least one)
    static func said(_ title: String, in text: String) -> Bool {
        let have = words(text)
        let want = words(title)
        guard !want.isEmpty else { return false }
        let hits = want.filter { w in have.contains { same(w, $0) } }.count
        return hits > 0 && Double(hits) / Double(want.count) >= 0.5
    }

    /// When they wrote this time with no am/pm ("7" for 7:00pm), the bare
    /// time they wrote ("7", "7:30"); nil when they said am/pm, or it can
    /// only mean one time.
    static func bareTime(_ mins: Int, in raw: String) -> String? {
        var bare: String? = nil
        for m in JS.matches(#"(?:^|[^\d:])(\d{1,2})(?::(\d{2}))?\s*(am|pm|a|p)?(?![\d:a-z])"#, normalize(raw)) {
            guard let hs = m[1], let h = Int(hs) else { continue }
            let mm = m[2].flatMap(Int.init) ?? 0
            if m.count > 3, let ap = m[3] {
                /* they said am/pm for this one: sure */
                if (1...12).contains(h), (h % 12 + (ap.hasPrefix("p") ? 12 : 0)) * 60 + mm == mins { return nil }
                continue
            }
            guard (1...11).contains(h), mm <= 59 else { continue }
            if mins == h * 60 + mm || mins == (h + 12) * 60 + mm { bare = hs + (m[2].map { ":" + $0 } ?? "") }
        }
        return bare
    }

    /// the model's changes, held to the same rules AND to what they really
    /// said: every add / move / remove / hobby / goal has to be named in
    /// their words, and an add's or move's time has to be a time they
    /// wrote. Its moves and removes must match exactly one item by its words.
    /// A time they wrote with no am/pm ("7") is read again the way the
    /// rules read it (next to the item's time; an add by `nowMins`): not
    /// sure, or not the model's time → Rilo asks first.
    static func check(_ edit: PlanEdit, items: [TodayItem], text: String, nowMins: Int? = nil) -> Outcome {
        let saidTimes = times(in: normalize(text))
        func saidTime(_ hhmm: String) -> Bool { saidTimes.contains(Addons.toMins(hhmm)) }
        var unsure: [String] = []
        /* the time the rules would pick; notes it when Rilo should ask */
        func reread(_ start: String, title: String, near: Int?, now: Int?) -> String {
            guard near != nil || now != nil, let bare = bareTime(Addons.toMins(start), in: text),
                  let r = resolve(bare, near: near, nowMins: now) else { return start }
            let fixed = hhmm(r.mins)
            if !r.sure || fixed != start { unsure.append("\(title) at \(Addons.fmtClock(fixed))") }
            return fixed
        }
        var out = PlanEdit(reply: "")
        out.add = edit.add.filter { said($0.title, in: text) && saidTime($0.start)
            && ($0.end.map(saidTime) ?? true) }
        for i in out.add.indices {
            let was = out.add[i].start
            let fixed = reread(was, title: out.add[i].title, near: nil, now: nowMins)
            guard fixed != was else { continue }
            out.add[i].start = fixed
            /* an end that's now before the start moves with it (or goes) */
            if let e = out.add[i].end, Addons.toMins(e) <= Addons.toMins(fixed) {
                let later = Addons.toMins(e) + 720
                out.add[i].end = later > Addons.toMins(fixed) && later < 24 * 60 ? hhmm(later) : nil
            }
        }
        out.hobbies = edit.hobbies.filter { said($0, in: text) }
        out.goals = edit.goals.filter { said($0, in: text) }
        for r in edit.remove {
            guard case .one(let item) = pick(r, in: items), said(item.title, in: text) else { continue }
            out.remove.append(item.title); out.removeIds.append(item.id)
        }
        for m in edit.move {
            guard case .one(let item) = pick(m.title, in: items), saidTime(m.start) else { continue }
            let start = reread(m.start, title: item.title, near: item.start.map(Addons.toMins), now: item.start == nil ? nowMins : nil)
            out.move.append(PlanEdit.Move(title: item.title, start: start, id: item.id))
            /* they called it something else ("the meeting"): ask, never act on the guess */
            let line = "\(item.title) at \(Addons.fmtClock(start))"
            if !said(item.title, in: text) && !unsure.contains(line) { unsure.append(line) }
        }
        if out.add.isEmpty && out.remove.isEmpty && out.move.isEmpty && out.hobbies.isEmpty && out.goals.isEmpty {
            return .say(DIDNT_GET)
        }
        if !unsure.isEmpty { return .ask("did you mean \(unsure.joined(separator: " and "))?", out) }
        return .edit(out)
    }
}

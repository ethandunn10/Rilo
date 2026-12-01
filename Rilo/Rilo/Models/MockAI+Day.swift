import Foundation

/// DEMO ONLY: the rest of app/src/demo/mockAI.js — the push-back when you
/// open a limited app, Rilo building your day, the fake calendar, the
/// nightly check-in and buddies.

nonisolated struct PushBackOption: Equatable, Identifiable, Sendable {
    var id: String
    var label: String
    var sub: String
}

nonisolated struct PushBack: Equatable, Sendable {
    var lead: String
    var options: [PushBackOption]
}

nonisolated struct ScheduleQuestion: Equatable, Identifiable, Sendable {
    var id: String
    var ask: String
    var multi = false
    var options: [AskOption]
}

/// tap answers to SCHEDULE_QUESTIONS
nonisolated struct ScheduleAnswers: Equatable, Sendable {
    var free: String? = nil
    var needs: [String]? = nil
    var bed: String? = nil
}

nonisolated struct CalendarEvent: Equatable, Sendable {
    var day: String
    var at: String
    var title: String
    var kind: String
    /// "HH:MM" it ends (real calendar events; nil for the demo week)
    var end: String? = nil
    /// a repeating event in the calendar (weekly practice, church…)
    var repeats: Bool = false
    /// the calendar's own id for it (EventKit), so Rilo can move it when
    /// they ask him to
    var id: String? = nil
}

/// calendarPlan() output: what the calendar means for the week ahead
nonisolated struct CalendarPlanItem: Equatable, Sendable {
    var day: String
    var from: String
    var to: String
    var why: String
    var kind: String
}

nonisolated struct NightReply: Equatable, Sendable {
    var mood: String
    var line: String
}

nonisolated struct NightQuestion: Equatable, Identifiable, Sendable {
    var id: String
    var ask: String
}

extension MockAI {
    // MARK: what he says instead of "fine, go ahead"
    static func pushBack(reason: String, app: String, hobbies: [String] = [], goals: [String] = [],
                         schedule: [ScheduleRow] = [], nowMins: Int = 0) -> PushBack? {
        if reason == "post" { return nil }
        var options: [PushBackOption] = []

        func toMins(_ at: String) -> Int? {
            let parts = at.components(separatedBy: ":")
            guard let h = Addons.jsParseInt(parts[0]) else { return nil }
            let m = parts.count > 1 ? (Addons.jsParseInt(parts[1]) ?? 0) : 0
            return h * 60 + m
        }
        let upcoming = Limits.stableSorted(
            schedule.compactMap { r -> (row: ScheduleRow, mins: Int)? in
                guard let m = toMins(r.at), !r.title.isEmpty,
                      !JS.test("bedtime|dinner|free time|chill", r.title, ignoreCase: true) else { return nil }
                return (r, m)
            }
        ) { $0.mins < $1.mins }.first { $0.mins >= nowMins - 30 }?.row

        if let upcoming {
            options.append(PushBackOption(id: "plan", label: upcoming.title,
                                          sub: !upcoming.at.isEmpty ? "it's on your plan for \(upcoming.at)" : "it's on your plan"))
        }
        let hobby = hobbies.first { upcoming == nil || !upcoming!.title.contains($0) }
        if let hobby {
            options.append(PushBackOption(id: "hobby", label: hobby, sub: "the thing you said you wanted time for"))
        }
        if let goal = goals.first, options.count < 3 {
            options.append(PushBackOption(id: "goal", label: "ten minutes on \(goal)", sub: "you said it's your goal"))
        }
        options.append(PushBackOption(id: "break", label: "just put it down", sub: "no task. still counts."))

        let lead: String
        if reason == "bored" {
            lead = upcoming != nil ? "bored? \(upcoming!.title) is on your plan."
                : hobby != nil ? "bored? you said you never get time for \(hobby!)."
                : "bored? i can help with that."
        } else if reason == "messages" {
            lead = "messages, sure. that's thirty seconds, not \(Apps.name(app))."
        } else if reason == "something" {
            lead = "one thing, then out. you know how that usually goes."
        } else {
            lead = upcoming != nil ? "wait, \(upcoming!.title) is on your plan." : "one sec first."
        }
        return PushBack(lead: lead, options: options)
    }

    // MARK: Rilo builds your day
    private static func clock(_ mins: Int) -> String {
        let h = (mins / 60) % 24
        let m = String(format: "%02d", mins % 60)
        let h12 = h % 12 == 0 ? 12 : h % 12
        return "\(h12):\(m)"
    }

    static let SCHEDULE_QUESTIONS = [
        ScheduleQuestion(id: "free", ask: "when are you free today?", options: [
            AskOption(id: "15:00", label: "after school"),
            AskOption(id: "16:30", label: "after practice"),
            AskOption(id: "18:00", label: "after dinner"),
            AskOption(id: "09:00", label: "all day"),
        ]),
        ScheduleQuestion(id: "needs", ask: "what has to happen today?", multi: true, options: [
            AskOption(id: "homework", label: "homework"),
            AskOption(id: "study", label: "studying"),
            AskOption(id: "practice", label: "practice"),
            AskOption(id: "work", label: "a shift"),
            AskOption(id: "hobby", label: "a hobby"),
        ]),
        ScheduleQuestion(id: "bed", ask: "what time do you go to bed?", options: [
            AskOption(id: "21:30", label: "9:30"),
            AskOption(id: "22:30", label: "10:30"),
            AskOption(id: "23:30", label: "11:30"),
            AskOption(id: "00:30", label: "late"),
        ]),
    ]

    /// "HH:MM".split(':').map(Number) → minutes
    private static func hhmmMins(_ s: String) -> Int {
        let p = s.components(separatedBy: ":")
        let h = Int(Double(p[0]) ?? 0)
        let m = p.count > 1 ? Int(Double(p[1]) ?? 0) : 0
        return h * 60 + m
    }

    static func riloSchedule(hobbies: [String] = [], goals: [String] = [], school: School?, bedtime: Bedtime?,
                             scrollMins: Double = 60, answers: ScheduleAnswers? = nil) -> [ScheduleRow] {
        var rows: [ScheduleRow] = []
        func add(_ at: String, _ title: String, _ note: String) { rows.append(ScheduleRow(at: at, title: title, note: note)) }

        let from = (answers?.free).flatMap { $0.isEmpty ? nil : $0 } ?? (school?.on == true ? school!.to : "15:00")
        var t = hhmmMins(from)
        let needs = answers?.needs
        func wants(_ k: String) -> Bool { needs.map { $0.contains(k) } ?? true }

        let free1 = max(10, JS.roundInt(scrollMins * 0.25))
        let free2 = max(10, JS.roundInt(scrollMins * 0.5))

        add(clock(t), school?.on == true ? "out of school" : "chill + snack", "\(free1) min free scroll")
        t += 30

        let studyGoal = goals.first { JS.test("grade|school|college|read|code|learn", $0) }
        if wants("homework") || wants("study") {
            add(clock(t), studyGoal.map { "work on \($0)" } ?? "homework", "45 min, phone down")
            t += 75
        }
        if needs?.contains("practice") == true { add(clock(t), "practice", "phone stays in the bag"); t += 90 }
        if needs?.contains("work") == true { add(clock(t), "work shift", "phone away"); t += 180 }
        if let h = hobbies.first, wants("hobby") {
            add(clock(t), h, "the thing you said you wanted time for"); t += 60
        }
        let fitGoal = goals.first { JS.test("fit|team|gym|strong", $0) }
        if let fitGoal, hobbies.count > 1, wants("hobby") {
            add(clock(t), hobbies[1], "counts toward \(fitGoal)"); t += 45
        }
        add(clock(t), "dinner", "phone away"); t += 60
        add(clock(t), "free time", "\(free2) min scroll allowed"); t += 60

        let bed = (answers?.bed).flatMap { $0.isEmpty ? nil : $0 }
            ?? (bedtime?.from).flatMap { $0.isEmpty ? nil : $0 } ?? "22:30"
        add(clock(hhmmMins(bed)), "bedtime", "phone down for the night")
        return rows
    }

    // MARK: their calendar (DEMO ONLY: a fixed week)
    static let DEMO_CALENDAR = [
        /* stable ids, so the demo week can be moved / changed / deleted */
        CalendarEvent(day: "mon", at: "16:00", title: "basketball practice", kind: "practice", id: "demo-mon-practice"),
        CalendarEvent(day: "tue", at: "15:30", title: "tutoring", kind: "study", id: "demo-tue-tutoring"),
        CalendarEvent(day: "wed", at: "16:00", title: "basketball practice", kind: "practice", id: "demo-wed-practice"),
        CalendarEvent(day: "thu", at: "08:30", title: "ap bio test", kind: "test", id: "demo-thu-test"),
        CalendarEvent(day: "fri", at: "19:00", title: "game vs. lincoln", kind: "practice", id: "demo-fri-game"),
        CalendarEvent(day: "sat", at: "11:00", title: "work shift", kind: "work", id: "demo-sat-shift"),
    ]

    static let DAY_NAME = [
        "mon": "monday", "tue": "tuesday", "wed": "wednesday",
        "thu": "thursday", "fri": "friday", "sat": "saturday", "sun": "sunday",
    ]
    static let DAY_ORDER = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]

    /// The night before a test the apps go away; practices and shifts become blocks.
    static func calendarPlan(_ events: [CalendarEvent], apps: [String] = ["tiktok"]) -> [CalendarPlanItem] {
        var out: [CalendarPlanItem] = []
        let firstKey = apps.first ?? "undefined"
        /* a real Screen Time pick hides its name: say "your top app" instead */
        let first = Apps.isHiddenName(firstKey) ? "your top app" : firstKey
        for e in events {
            if e.kind == "test" {
                let i = DAY_ORDER.firstIndex(of: e.day) ?? -1
                let before = DAY_ORDER[((i + 6) % 7 + 7) % 7]
                out.append(CalendarPlanItem(day: before, from: "19:00", to: "21:00",
                    why: "you've got \(e.title) \(DAY_NAME[e.day] ?? ""). maybe keep \(first) off 7–9 \(DAY_NAME[before] ?? "").",
                    kind: "test"))
            } else if e.kind == "practice" || e.kind == "work" {
                out.append(CalendarPlanItem(day: e.day, from: e.at, to: "",
                    why: "\(e.title) \(DAY_NAME[e.day] ?? ""). plan around it.", kind: e.kind))
            }
        }
        return out
    }

    // MARK: the nightly 30 seconds (DEMO ONLY: pattern matching, no model)
    /// whole words only ("read" isn't in "already", "draw" isn't "drawer",
    /// "test" isn't in "latest")
    private static let TASK_HINTS: [(re: String, title: String, note: String)] = [
        ("\\b(?:test|quiz|exam|final)s?\\b", "study", "an hour, phone away"),
        ("\\b(?:homework|hw|essay|project|assignment)s?\\b", "homework", "45 min, phone down"),
        ("\\b(?:practice|training|game|match|tryouts?)\\b", "practice", "phone stays in the bag"),
        ("\\b(?:work|shift|job)\\b", "work shift", "phone away"),
        ("\\b(?:gym|lift|lifting|run|running|workout)\\b", "gym", "30 min, phone away"),
        ("\\b(?:early|wake|waking|morning)\\b", "early start", "get to bed on time"),
    ]

    /// their hobby, in the word they used: "guitar · 20 min, phone in another room"
    private static let HOBBY_TASKS: [(re: String, title: String)] = [
        ("\\bguitar\\b", "guitar"), ("\\bpiano\\b", "piano"), ("\\bdraw(?:ing)?\\b", "drawing"),
        ("\\bread(?:ing)?\\b", "reading"), ("\\bpaint(?:ing)?\\b", "painting"), ("\\bwrit(?:e|ing)\\b", "writing"),
    ]

    /// the pattern, said without a "no" / "not" / "don't" just before it
    /// ("i don't have a test" isn't a test)
    private static func said(_ re: String, _ t: String) -> Bool {
        guard let rx = try? NSRegularExpression(pattern: re) else { return false }
        let ns = t as NSString
        let neg: Set<String> = ["no", "not", "don't", "dont", "without", "never", "cancelled", "canceled", "isn't", "wasn't"]
        return rx.matches(in: t, range: NSRange(location: 0, length: ns.length)).contains { m in
            let before = ns.substring(to: m.range.location)
                .split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init).suffix(3)
            return !before.contains(where: neg.contains)
        }
    }

    static func tasksFrom(_ text: String?) -> [NightTask] {
        let t = (text ?? "").lowercased().replacingOccurrences(of: "’", with: "'")
        var out: [NightTask] = []
        for h in TASK_HINTS where said(h.re, t) && !out.contains(where: { $0.title == h.title }) {
            out.append(NightTask(title: h.title, note: h.note))
        }
        for h in HOBBY_TASKS where said(h.re, t) && !out.contains(where: { $0.title == h.title }) {
            out.append(NightTask(title: h.title, note: "20 min, phone in another room"))
        }
        return out
    }

    /// Nothing is set up until they tap "put it in tomorrow's plan", so he
    /// never says he set it up. Whole words, and "not good" isn't good.
    static func nightReply(_ text: String?) -> NightReply {
        let t = (text ?? "").lowercased().replacingOccurrences(of: "’", with: "'")
        let next = "here's tomorrow. tap below to add it."
        let goodWords = "good|great|fine|ok|okay|solid|chill|nice|alright|awesome|amazing"
        let notGood = "\\b(?:not|wasn't|wasnt|isn't|isnt|didn't|didnt|never)\\s+(?:so\\s+|that\\s+|too\\s+|very\\s+|really\\s+|feel\\s+)?(?:\(goodWords))\\b"
        if JS.test("\\bnot (?:so |that |too )?bad\\b", t) {
            return NightReply(mood: "proud", line: "nice. \(next)")
        }
        if JS.test(notGood, t) || JS.test("\\b(?:bad|rough|awful|terrible|hard|stressed|tired|sad|sucked|horrible|meh)\\b", t) {
            return NightReply(mood: "letdown", line: "rough one, sorry. \(next)")
        }
        if JS.test("\\b(?:\(goodWords))\\b", t) {
            return NightReply(mood: "proud", line: "good. \(next)")
        }
        return NightReply(mood: "coach", line: "got it. \(next)")
    }

    /// DEMO ONLY: canned answers so the check-in can be shown without typing
    static let DEMO_NIGHT = NightSaid(today: "it was alright, kind of a long one",
                                      tomorrow: "i have a bio test and practice after school")

    static let NIGHT_QUESTIONS = [
        NightQuestion(id: "today", ask: "how'd today go?"),
        NightQuestion(id: "tomorrow", ask: "what do you have going on tomorrow?"),
    ]

    // MARK: buddies (no backend: codes are local, these three are fake)
    private static let CODE_LETTERS = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    static func makeInviteCode() -> String {
        String((0..<6).map { _ in CODE_LETTERS[Int.random(in: 0..<CODE_LETTERS.count)] })
    }

    static let DEMO_FRIENDS = [
        Friend(id: "f1", name: "maya", skin: "redpanda", mood: "proud", streak: 9, nudged: false),
        Friend(id: "f2", name: "dev", skin: "original", mood: "letdown", streak: 0, nudged: false),
        Friend(id: "f3", name: "sam", skin: "pinkpanda", mood: "coach", streak: 3, nudged: false),
    ]

    /// honest: there's no server, so a nudge never reaches anyone
    static let NUDGE_LINES = [
        "demo only: nothing was sent. buddies aren't live yet.",
    ]
}

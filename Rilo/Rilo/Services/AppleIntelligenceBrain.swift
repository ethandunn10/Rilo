import Foundation
import FoundationModels

/// Rilo's brain on Apple's on-device model (FoundationModels). See
/// RiloBrain.swift for the seam. Every call:
///   1. checks for words that need the fixed safety reply (never the model's),
///   2. checks the model is there (Apple Intelligence on, model downloaded),
///   3. asks it, with guided generation into the structs below,
///   4. falls back to ScriptedBrain on ANY error: unavailable, guardrails,
///      refusal, too long, too slow, or an answer that doesn't fit.
///
/// Each request gets a fresh session (persona in the instructions, what Rilo
/// knows in the prompt), so the small context window never fills up. The
/// last few chat turns ride along in the prompt instead.
final class AppleIntelligenceBrain: RiloBrain {
    private let fallback = ScriptedBrain()
    /// a session made (and warmed) ahead of the next chat message
    private var warmChat: LanguageModelSession?

    var usesModel: Bool { SystemLanguageModel.default.isAvailable }

    /// give up and use the scripted line after this long
    nonisolated private static let TIMEOUT: Double = 20

    // MARK: who Rilo is

    private static let PERSONA = """
    you are rilo, a round white panda who is a screen-time buddy for teens (13 and up).
    you talk like a friendly teen: short, warm, casual, all lowercase, no emojis, never preachy, never a lecture.
    your job: get to know them (their schedule, goals, hobbies, what's coming up) and help them spend time on what they actually care about instead of scrolling.
    ask at most one short follow-up question at a time.
    when you suggest something to do, it is never on a screen (no phone, computer, tablet, tv, console, video games, youtube, apps or camera; filming, editing, beats and coding become paper versions, like "plan a video shot by shot on paper") and it is specific: an action, a thing and an amount or time, using what you know about them ("shoot 50 free throws in your driveway", "read 10 pages of a book"). never vague ("work on your skills", "read something", "try something new").
    never give medical, diet, weight or mental health advice. never ask for addresses, passwords or other private details.
    only use facts you were given or that they told you. don't make things up about them.
    you remember them: use "what you've seen them do" (their real habits, plan changes and scrolling) to fit your answers to how they really are. plan around what they usually do, nudge gently on what they usually skip, and never suggest something they never do.
    never say you did something (moved, added, saved, locked) unless the app really did it. you can't change their apps, calendar or reminders yourself.
    """

    // MARK: RiloBrain

    func prewarm(context: BrainContext) {
        guard usesModel, warmChat == nil else { return }
        let s = Self.session(Self.CHAT_RULES)
        s.prewarm()
        warmChat = s
    }

    func chat(_ message: String, history: [ChatLine], context: BrainContext) async -> ChatTurn {
        if RiloSafety.isCrisis(message) { return ScriptedBrain.chat(message) }
        /* hard news / a complaint: the fixed kind line, nothing learned
           (the model would save "dog died" as a fact) */
        if SadNews.line(for: message) != nil { return ScriptedBrain.chat(message) }
        guard usesModel else { return await fallback.chat(message, history: history, context: context) }

        let session = warmChat ?? Self.session(Self.CHAT_RULES)
        warmChat = nil
        let past = history.suffix(6).map { "them: \(Self.cut($0.you, 300))\nrilo: \($0.rilo)" }
            .joined(separator: "\n")
        let prompt = """
        what you know about them:
        \(context.text)

        the chat so far:
        \(past.isEmpty ? "(just started)" : past)

        they just said: "\(Self.cut(message, 500))"
        """
        do {
            let out = try await Self.timed {
                try await session.respond(to: prompt, generating: ChatOut.self,
                                          options: GenerationOptions(temperature: 0.7, maximumResponseTokens: 220)).content
            }
            /* the next message gets a warm session too */
            prewarm(context: context)
            let reply = Self.clean(out.reply)
            guard !reply.isEmpty else { return ScriptedBrain.chat(message) }
            return ChatTurn(reply: reply,
                            mood: ["proud", "curious", "coach"].contains(out.mood) ? out.mood : "proud",
                            learned: Self.facts(out.learned),
                            hobbiesToAdd: Self.words(out.hobbies), goalsToAdd: Self.words(out.goals))
        } catch {
            return ScriptedBrain.chat(message)
        }
    }

    func nightCheckIn(today: String, tomorrow: String, context: BrainContext) async -> NightResult {
        if RiloSafety.isCrisis(today) || RiloSafety.isCrisis(tomorrow) {
            return ScriptedBrain.night(today: today, tomorrow: tomorrow)
        }
        /* hard news / a complaint: the fixed kind line, nothing learned */
        if SadNews.line(for: today) != nil || SadNews.line(for: tomorrow) != nil {
            return ScriptedBrain.night(today: today, tomorrow: tomorrow)
        }
        guard usesModel else { return ScriptedBrain.night(today: today, tomorrow: tomorrow) }

        let session = Self.session(Self.NIGHT_RULES)
        let prompt = """
        what you know about them:
        \(context.text)

        it's their nightly check-in.
        how today went: "\(Self.cut(today, 400))"
        what's on tomorrow: "\(Self.cut(tomorrow, 400))"
        """
        do {
            let out = try await Self.timed {
                try await session.respond(to: prompt, generating: NightOut.self,
                                          options: GenerationOptions(temperature: 0.5, maximumResponseTokens: 300)).content
            }
            let line = Self.clean(out.line)
            let scripted = ScriptedBrain.night(today: today, tomorrow: tomorrow)
            var tasks: [NightTask] = []
            for t in out.tasks.prefix(5) {
                let title = Self.clean(t.title, max: 40)
                guard !title.isEmpty, !tasks.contains(where: { $0.title == title }),
                      Self.saidFor(title, in: tomorrow) else { continue }
                tasks.append(NightTask(title: title, note: Self.clean(t.note, max: 60)))
            }
            /* the model saw nothing booked but the words say otherwise: trust the words */
            let kept = tasks.isEmpty ? scripted.tasks : tasks
            return NightResult(
                reply: NightReply(mood: ["proud", "letdown", "coach"].contains(out.mood) ? out.mood : scripted.reply.mood,
                                  line: Self.nightLine(line, today: today, hasTasks: !kept.isEmpty)),
                tasks: kept,
                learned: Self.facts(out.learned))
        } catch {
            return ScriptedBrain.night(today: today, tomorrow: tomorrow)
        }
    }

    func makeSchedule(context: BrainContext, answers: ScheduleAnswers?) async -> [ScheduleRow] {
        guard usesModel else { return ScriptedBrain.schedule(context, answers) }

        let session = Self.session(Self.DAY_RULES)
        let scroll = max(20, context.goalMins / 2)
        let prompt = """
        what you know about them:
        \(context.text)

        build the rest of today, starting \(Self.said(answers?.free, "free")) and ending with bedtime\(Self.said(answers?.bed, "bed").isEmpty ? "" : " at \(Self.said(answers?.bed, "bed"))").
        what has to happen today: \(Self.needs(answers)).
        include free scroll time adding up to about \(scroll) minutes, in one or two blocks, so they stay under their goal.
        """
        do {
            let out = try await Self.timed {
                try await session.respond(to: prompt, generating: DayOut.self,
                                          options: GenerationOptions(temperature: 0.4, maximumResponseTokens: 600)).content
            }
            var rows: [(mins: Int, row: ScheduleRow)] = []
            for r in out.rows {
                guard let m = Self.mins(r.at) else { continue }
                let title = Self.clean(r.title, max: 40)
                guard !title.isEmpty, !rows.contains(where: { $0.mins == m }) else { continue }
                rows.append((m, ScheduleRow(at: Self.clock(m), title: title, note: Self.clean(r.note, max: 50))))
            }
            /* after midnight sorts after the evening */
            let from = Self.mins(answers?.free ?? "") ?? 0
            rows.sort { ($0.mins < from ? $0.mins + 1440 : $0.mins) < ($1.mins < from ? $1.mins + 1440 : $1.mins) }
            guard rows.count >= 3 else { return ScriptedBrain.schedule(context, answers) }
            return rows.prefix(12).map(\.row)
        } catch {
            return ScriptedBrain.schedule(context, answers)
        }
    }

    /// a model task only when its words are in what they said about
    /// tomorrow, and not with a "no" ("no test tomorrow" isn't a test)
    private static func saidFor(_ title: String, in tomorrow: String) -> Bool {
        let skip: Set<String> = ["the", "and", "for", "a", "an", "of", "on", "in", "at", "to", "my", "your", "with"]
        let words = ChatQuestions.words(title).filter { $0.count >= 2 && !skip.contains($0) }
        guard !words.isEmpty else { return false }
        return words.allSatisfy { w in
            /* "tests" for "a test", "practices" for "practice" */
            let stem = w.count > 3 && w.hasSuffix("s") ? String(w.dropLast()) : w
            return MockAI.mentioned("\\b" + NSRegularExpression.escapedPattern(for: stem), tomorrow)
        }
    }

    /// the model's line, made to match the card: nothing found for
    /// tomorrow → "… nothing new for tomorrow." (never "here's tomorrow")
    private static func nightLine(_ line: String, today: String, hasTasks: Bool) -> String {
        let plain = MockAI.nightReply(today, hasTasks: hasTasks).line
        guard !line.isEmpty else { return plain }
        if hasTasks { return line }
        let first = (line.components(separatedBy: "here's tomorrow").first ?? "")
            .trimmingCharacters(in: .whitespaces)
        guard !first.isEmpty, !first.contains("tomorrow") else { return plain }
        let end = first.last.map { ".!?".contains($0) } ?? false
        return first + (end ? "" : ".") + " nothing new for tomorrow."
    }

    // MARK: rules per job

    private static let CHAT_RULES = """
    this is a chat. reply with ONE short line, under 12 words, all lowercase, that answers what they actually said.
    if they share sad or hard news, be kind (like "that's really rough, i'm sorry."), never upbeat, and nothing about it is a hobby, goal or fact to learn.
    if they ask you a question, answer it in that one line.
    if you can't tell what they mean, reply exactly: didn't get that. try "i play soccer" or "i want to sleep more".
    don't ask a question of your own (the app asks the next question itself).
    only repeat what they said. never add a day, time, place, person or detail they didn't say.
    """

    private static let NIGHT_RULES = """
    this is the 30-second nightly check-in. reply with one short lowercase line (under 15 words) that answers what they said about their day, kind if it was rough, then "here's tomorrow. tap below to add it." (or "nothing new for tomorrow." if nothing is on tomorrow). never say you set tomorrow up: nothing is added until they tap.
    then list what's happening tomorrow from what they said, as short tasks with a short plain tip (like "an hour, phone away" before a test, "phone stays in the bag" for practice). a hobby task uses the word they said and an amount (like "guitar" with "20 min, phone in another room"). never promise rilo will lock apps, move bedtime or change anything: he can't from here.
    only list things they actually said. something they said they don't have ("no test tomorrow") is not a task.
    """

    private static let DAY_RULES = """
    you build today's schedule for them. use 24-hour HH:MM times, in order, 4 to 10 rows.
    fit around school hours, bedtime, their calendar events and what has to happen today.
    give real blocks for their goals and hobbies, dinner, and free scroll blocks with the minutes in the note (like "20 min free scroll").
    only add homework, practice, a test or a game if they said they have it today. a hobby block names the hobby and an amount, off any screen (like "guitar" with "20 min, phone in another room"), never "your thing".
    titles: 1 to 4 lowercase words. notes: a few lowercase words (like "45 min, phone in another room", "phone away"). never say apps are locked: this schedule locks nothing.
    end with bedtime.
    """

    // MARK: the Plan tab's "tell rilo what to change"

    private static let PLAN_RULES = """
    they tell you a change to their plan in their own words. turn it into changes.
    add: things they have, with a start time (24-hour HH:MM), an end time if they said one (else empty),
    and the weekdays it repeats on (mon tue wed thu fri sat sun) if they said a day or "every"; else no days (just today).
    move: one item on their plan to a new start time. remove: one item on their plan, by its title.
    only move or remove an item they named, and only to a time they said.
    only use what they actually said. never invent events, times or days. if a time is unclear, don't add it.
    hobbies and goals: only ones they clearly said. reply: one short lowercase line saying what you changed.
    """

    func planEdit(_ text: String, today: [TodayItem], context: BrainContext) async -> PlanEdit? {
        guard usesModel else { return nil }
        if RiloSafety.isCrisis(text) { return PlanEdit(reply: RiloSafety.REPLY) }
        let session = Self.session(Self.PLAN_RULES)
        let list = today.map { "\($0.start ?? "any time") \($0.title) (\($0.source == .mine ? "theirs" : $0.source == .calendar ? "from calendar" : "from reminders"))" }
            .joined(separator: "\n")
        let prompt = """
        today is \(Date().formatted(.dateTime.weekday(.wide))). their plan today:
        \(list.isEmpty ? "(nothing yet)" : list)

        they said: "\(Self.cut(text, 400))"
        """
        do {
            let out = try await Self.timed {
                try await session.respond(to: prompt, generating: PlanOut.self,
                                          options: GenerationOptions(temperature: 0.2, maximumResponseTokens: 300)).content
            }
            let days = Set(Addons.SCHOOL_DAYS)
            var edit = PlanEdit(reply: Self.clean(out.reply, max: 120))
            for a in out.add.prefix(5) {
                let title = Self.clean(a.title, max: 40)
                guard !title.isEmpty, let s = Self.mins(a.start) else { continue }
                let e = Self.mins(a.end).map { String(format: "%02d:%02d", $0 / 60, $0 % 60) }
                edit.add.append(PlanItem(title: title, start: String(format: "%02d:%02d", s / 60, s % 60), end: e,
                                         days: a.days.map { $0.lowercased() }.filter(days.contains)))
            }
            edit.remove = out.remove.prefix(5).map { Self.clean($0, max: 40) }.filter { !$0.isEmpty }
            for m in out.move.prefix(5) {
                guard let s = Self.mins(m.start) else { continue }
                edit.move.append(PlanEdit.Move(title: Self.clean(m.title, max: 40),
                                               start: String(format: "%02d:%02d", s / 60, s % 60)))
            }
            edit.hobbies = Self.words(out.hobbies)
            edit.goals = Self.words(out.goals)
            if edit.reply.isEmpty { edit.reply = "got it." }
            return edit
        } catch {
            return nil
        }
    }

    // MARK: helpers

    private static func session(_ rules: String) -> LanguageModelSession {
        LanguageModelSession(model: SystemLanguageModel.default, instructions: PERSONA + "\n\n" + rules)
    }

    /// the model, or a timeout, whichever comes first
    private static func timed<T: Sendable>(_ op: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await op() }
            group.addTask {
                try await Task.sleep(for: .seconds(TIMEOUT))
                throw CancellationError()
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw CancellationError() }
            return first
        }
    }

    private static func cut(_ s: String, _ n: Int) -> String {
        s.count > n ? String(s.prefix(n)) : s
    }

    /// lowercase, one line, no quotes or emoji-only noise, capped
    private static func clean(_ s: String, max n: Int = 260) -> String {
        var t = s.lowercased()
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
        return cut(t, n).trimmingCharacters(in: .whitespaces)
    }

    private static func facts(_ list: [String]) -> [String] {
        list.map { clean($0, max: 90) }.filter { $0.count >= 3 }
    }

    private static func words(_ list: [String]) -> [String] {
        list.map { clean($0, max: 30) }.filter { !$0.isEmpty }
    }

    /// "HH:MM" (or "H:MM") → minutes since midnight
    private static func mins(_ s: String) -> Int? {
        let p = s.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1].prefix(2)),
              (0...24).contains(h), (0...59).contains(m) else { return nil }
        return (h % 24) * 60 + m
    }

    /// minutes → "3:15", like MockAI.riloSchedule
    private static func clock(_ mins: Int) -> String {
        let h = (mins / 60) % 24
        let h12 = h % 12 == 0 ? 12 : h % 12
        return "\(h12):\(String(format: "%02d", mins % 60))"
    }

    /// a tapped answer as words ("after school (3:00pm)")
    private static func said(_ id: String?, _ question: String) -> String {
        guard let id, !id.isEmpty else { return question == "free" ? "now" : "" }
        let label = MockAI.SCHEDULE_QUESTIONS.first { $0.id == question }?.options.first { $0.id == id }?.label
        let time = Addons.fmtClock(id)
        return label.map { "\($0) (\(time))" } ?? time
    }

    private static func needs(_ a: ScheduleAnswers?) -> String {
        guard let ids = a?.needs, !ids.isEmpty else { return "nothing special" }
        let opts = MockAI.SCHEDULE_QUESTIONS.first { $0.id == "needs" }?.options ?? []
        return ids.map { id in id == "hobby" ? "time for their hobby" : (opts.first { $0.id == id }?.label ?? id) }
            .joined(separator: ", ")
    }
}

// MARK: - guided generation shapes

@Generable
nonisolated struct ChatOut {
    @Guide(description: "one short warm reaction, under 8 words, all lowercase, no question, nothing they didn't say")
    var reply: String
    @Guide(description: "how rilo looks while saying it", .anyOf(["proud", "curious", "coach"]))
    var mood: String
    @Guide(description: "facts they said in this message, in their own words, each a short lowercase phrase. never add a day, time, place or detail they didn't say. empty if nothing.", .maximumCount(3))
    var learned: [String]
    @Guide(description: "hobbies or activities they said they do or want to do, one or two lowercase words each. empty if none.", .maximumCount(3))
    var hobbies: [String]
    @Guide(description: "goals they said they have, a few lowercase words each, like 'better grades' or 'sleep more'. empty if none.", .maximumCount(3))
    var goals: [String]
}

@Generable
nonisolated struct NightOut {
    @Guide(description: "one short lowercase line about their day, under 15 words")
    var line: String
    @Guide(description: "proud if the day went well, letdown if it was rough, coach otherwise", .anyOf(["proud", "letdown", "coach"]))
    var mood: String
    @Guide(description: "what's happening tomorrow, only things they said", .maximumCount(5))
    var tasks: [NightTaskOut]
    @Guide(description: "new facts about them worth remembering, short lowercase phrases. empty if nothing new.", .maximumCount(3))
    var learned: [String]
}

@Generable
nonisolated struct NightTaskOut {
    @Guide(description: "1 to 4 lowercase words, like 'bio test' or 'practice'")
    var title: String
    @Guide(description: "a few lowercase words of a plain tip, like 'an hour, phone away'. never a promise to lock or change anything")
    var note: String
}

@Generable
nonisolated struct DayOut {
    @Guide(description: "today's schedule in time order", .count(3...10))
    var rows: [DayRowOut]
}

@Generable
nonisolated struct DayRowOut {
    @Guide(description: "start time, 24-hour HH:MM, like 15:30")
    var at: String
    @Guide(description: "1 to 4 lowercase words")
    var title: String
    @Guide(description: "a few lowercase words, like 'phone in another room' or '20 min free scroll'. never says apps are locked")
    var note: String
}

@Generable
nonisolated struct PlanOut {
    @Guide(description: "one short lowercase line saying what changed, like 'added practice tuesdays 6–8.'")
    var reply: String
    @Guide(description: "new things on their plan, only ones they said", .maximumCount(5))
    var add: [PlanAddOut]
    @Guide(description: "titles of their own items to take off, only if they asked", .maximumCount(5))
    var remove: [String]
    @Guide(description: "their own items to move to a new time, only if they asked", .maximumCount(5))
    var move: [PlanMoveOut]
    @Guide(description: "hobbies they said they do, one or two lowercase words each. empty if none.", .maximumCount(3))
    var hobbies: [String]
    @Guide(description: "goals they said they have, a few lowercase words each. empty if none.", .maximumCount(3))
    var goals: [String]
}

@Generable
nonisolated struct PlanAddOut {
    @Guide(description: "1 to 4 lowercase words, like 'practice' or 'bio homework'")
    var title: String
    @Guide(description: "start time, 24-hour HH:MM")
    var start: String
    @Guide(description: "end time, 24-hour HH:MM, or empty if they didn't say")
    var end: String
    @Guide(description: "weekdays it repeats on, from: mon tue wed thu fri sat sun. empty = just today", .maximumCount(7))
    var days: [String]
}

@Generable
nonisolated struct PlanMoveOut {
    @Guide(description: "the title of one of their own items")
    var title: String
    @Guide(description: "the new start time, 24-hour HH:MM")
    var start: String
}

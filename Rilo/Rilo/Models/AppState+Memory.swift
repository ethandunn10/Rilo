import Foundation

/// one thing Rilo remembers ("plays soccer on tuesdays"). Saved with
/// everything else, on the phone only. You ▸ what rilo knows shows them,
/// and they can delete any of them.
nonisolated struct RiloMemory: Codable, Equatable, Identifiable, Sendable {
    var text: String
    /// the day he learned it (YYYY-MM-DD)
    var date: String
    var id: String { text }
}

/// Rilo's memory, and the short summary of everything he knows that his
/// brain (Services/RiloBrain) gets with every question.
extension AppState {
    /// newest kept, oldest dropped
    static let MEMORY_MAX = 60

    // MARK: remembering

    /// Everything Rilo learns lands in ONE place: `about.facts` (You ▸
    /// what rilo knows about you). A fact they deleted is never learned again.
    func remember(_ facts: [String]) {
        var a = about
        for raw in facts {
            let text = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
            guard text.count >= 3, text.count <= 120, !RiloSafety.isCrisis(text), !a.forgotten.contains(text) else { continue }
            /* "into basketball" is shown by the tiles already */
            if text.hasPrefix("into ") || text.hasPrefix("goal: ") { continue }
            a.facts.removeAll { $0 == text }
            a.facts.append(text)
        }
        if a.facts.count > Self.MEMORY_MAX { a.facts = Array(a.facts.suffix(Self.MEMORY_MAX)) }
        if a != about { about = a }
    }

    /// deleted from what rilo knows: gone, and never learned or used again
    func forget(_ text: String) {
        var a = about
        a.facts.removeAll { $0 == text }
        if !a.forgotten.contains(text) { a.forgotten.append(text) }
        about = a
        track("memory", "forgot one")
    }

    func forgetEverything() {
        var a = about
        a.forgotten += a.facts
        a.facts = []
        about = a
        memory = []
        track("memory", "forgot everything")
    }

    /// what a chat taught him: facts, plus hobbies (onto the tiles) and
    /// goals (onto the whys), the same store onboarding and check-ins fill
    func learn(_ turn: ChatTurn) {
        var a = about
        for raw in turn.hobbiesToAdd {
            let w = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            guard !w.isEmpty, w.count <= 30 else { continue }
            if let (tile, detail) = Self.wordHit(w) { AboutModel.add(&a, tile: tile, detail: detail) }
            else { AboutModel.addWords(&a, w) }
        }
        for raw in turn.goalsToAdd { AboutModel.addGoal(&a, raw) }
        if a != about { about = a }
        remember(turn.learned)
    }

    // MARK: what the brain gets

    /// keep the summary well inside the on-device model's small window
    static let CONTEXT_MAX_CHARS = 4800

    var brainContext: BrainContext {
        BrainContext(text: brainSummary, hobbies: profileList("hobby"), goals: profileList("goal"),
                     school: school, bedtime: bedtime, goalMins: goalMins)
    }

    private var brainSummary: String {
        var out: [String] = []
        let now = Date()
        let weekday = now.formatted(.dateTime.weekday(.wide)).lowercased()
        out.append("name: \(name.isEmpty ? "(not given)" : name.lowercased()). age: 13 or older.")
        out.append("right now: \(weekday), \(Addons.fmtClock(String(format: "%02d:%02d", nowMins / 60, nowMins % 60))).")

        let hobbies = profileList("hobby"), goals = profileList("goal")
        if !hobbies.isEmpty { out.append("hobbies: \(hobbies.prefix(10).joined(separator: ", ")).") }
        if !goals.isEmpty { out.append("goals: \(goals.prefix(10).joined(separator: ", ")).") }
        if let when = about.scrollWhen, !when.isEmpty { out.append("scrolls most: \(when.joined(separator: ", ")).") }
        if school.on {
            out.append("school: \(school.days.joined(separator: " ")) \(Addons.fmtClock(school.from))–\(Addons.fmtClock(school.to)).")
        }
        if bedtime.on { out.append("bedtime: \(Addons.fmtClock(bedtime.from)), up at \(Addons.fmtClock(bedtime.to)).") }

        out.append("daily screen time goal (total): \(goalMins) min. the picked apps get \(appsGoalMins) min of it together; used on them so far today: \(Int(usedTotalToday.rounded())) min.")
        let apps = tracked.prefix(8).enumerated().map { i, key -> String in
            let s = settingOf(key)
            /* a real Screen Time pick hides its name: number it, never print the code */
            let app = Apps.isHiddenName(key) ? "app \(i + 1)" : key
            switch s.mode {
            case .limited: return "\(app) (\(JS.num(s.opens)) opens × \(s.minutes) min)"
            case .free where planRule.kind == "daily": return "\(app) (shares the daily limit)"
            case .free where planRule.kind == "blocktime": return "\(app) (15 min an unlock, locked at bedtime/school)"
            default: return "\(app) (\(s.mode.rawValue))"
            }
        }
        if !apps.isEmpty { out.append("apps the user picked: \(apps.joined(separator: ", ")).") }
        switch planRule.kind {
        case "daily": out.append("plan: daily limit, \(planRule.dailyMins) min a day for the blocked apps all together (not the whole phone), \(dailyLimitLeft) min left today. every blocked app is locked; at 0 they all lock till midnight.")
        case "blocktime": out.append("plan: block time. apps fully locked at bedtime and school; any other time each unlock is 15 min.")
        default: out.append("plan: open limit, 15 min per open. every app is locked; each open goes through rilo.")
        }

        let week = calendarWeek.prefix(12).map { "\($0.day) \(Addons.fmtClock($0.at)) \($0.title)" }
        if !week.isEmpty { out.append("calendar, next 7 days: \(week.joined(separator: "; ")).") }

        let rows = todayItems.prefix(10).map { "\($0.start.map { Addons.fmtClock($0) + " " } ?? "")\($0.title)" }
        if !rows.isEmpty { out.append("today's plan: \(rows.joined(separator: "; ")).") }

        if let said = night.said, !(said.today + said.tomorrow).isEmpty {
            out.append("last check-in (\(night.date)): today \"\(said.today.prefix(120))\", tomorrow \"\(said.tomorrow.prefix(120))\".")
        }

        /* what Rilo has SEEN them do (real, from the app), so his answers
           fit how they really are, not just what they said once */
        let seen = seenLines.prefix(12).map { "- \($0)" }
        if !seen.isEmpty { out.append("what you've seen them do (real, from the app):\n" + seen.joined(separator: "\n")) }

        let facts = about.facts.suffix(25).map { "- \($0)" }
        if !facts.isEmpty { out.append("things they told you before:\n" + facts.joined(separator: "\n")) }

        let text = out.joined(separator: "\n")
        return text.count > Self.CONTEXT_MAX_CHARS ? String(text.prefix(Self.CONTEXT_MAX_CHARS)) : text
    }
}

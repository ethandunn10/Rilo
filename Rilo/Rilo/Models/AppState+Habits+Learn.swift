import Foundation

/// What Rilo learns from what they DO (Ethan, Dec 1: "it should be trained
/// on the user"). The phone's AI can't be retrained, so Rilo keeps a
/// small diary instead and hands what it shows to the AI with every
/// question, the way a coach remembers:
///   - each day's habits: which were done, which weren't (4 weeks)
///   - what they move on the plan, and to when ("practice → 6pm")
/// Only real things they did; a line needs a few days of the same thing
/// before Rilo says it (RILO_RULES §1). Saved on the phone only, shown in
/// You ▸ what rilo knows ▸ from what you do, with "start over".
nonisolated enum Diary {
    nonisolated struct HabitDayLog: Codable, Equatable, Sendable {
        var date: String
        /// habit names they had that day, and the ones finished
        var had: [String]
        var done: [String]
    }

    nonisolated struct Move: Codable, Equatable, Sendable {
        var title: String
        /// "18:00"
        var to: String
        var date: String
    }

    static let DAYS = 28
    static let MOVES = 40
    private static let HABITS_KEY = "rilo.diary.habits"
    private static let MOVES_KEY = "rilo.diary.moves"

    static var habitDays: [HabitDayLog] {
        get { load(HABITS_KEY) ?? [] }
        set { save(Array(newValue.suffix(DAYS)), HABITS_KEY) }
    }

    static var moves: [Move] {
        get { load(MOVES_KEY) ?? [] }
        set { save(Array(newValue.suffix(MOVES)), MOVES_KEY) }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: HABITS_KEY)
        UserDefaults.standard.removeObject(forKey: MOVES_KEY)
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        guard let d = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }

    private static func save<T: Encodable>(_ v: T, _ key: String) {
        if let d = try? JSONEncoder().encode(v) { UserDefaults.standard.set(d, forKey: key) }
    }

    /// "2026-12-01" → "monday"
    static func weekday(_ date: String) -> String? {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: date) else { return nil }
        f.dateFormat = "EEEE"
        return f.string(from: d).lowercased()
    }
}

extension AppState {
    // MARK: writing the diary

    /// today's habits, as they stand (called when one is finished and when
    /// Rilo opens). Past days are final; today keeps changing.
    func logHabitDay() {
        guard habitsActive else { return }
        let had = habits.list.map(\.name)
        let done = habits.list.filter { habitDone($0.id) }.map(\.name)
        var all = Diary.habitDays
        let today = Diary.HabitDayLog(date: dateKey, had: had, done: done)
        if let i = all.firstIndex(where: { $0.date == dateKey }) {
            if all[i] == today { return }
            all[i] = today
        } else {
            all.append(today)
        }
        Diary.habitDays = all
    }

    /// they moved something on the plan (it really moved)
    func logPlanMove(_ title: String, to start: String) {
        var all = Diary.moves
        all.append(Diary.Move(title: Self.sameName(title), to: start, date: dateKey))
        Diary.moves = all
    }

    func restartDiary() {
        Diary.clear()
        track("memory", "diary started over")
        followUpTick += 1
    }

    // MARK: what it shows

    /// "you finish read most days (6 of 7)", "you usually skip gym on
    /// mondays", "you usually move practice to 6pm". Only finished days
    /// count (today isn't over), and each line needs a few of them.
    var diaryLines: [String] {
        _ = followUpTick
        var out: [String] = []
        let past = Diary.habitDays.filter { $0.date < dateKey }
        let names = habits.list.map(\.name)
        for name in names {
            let days = past.filter { $0.had.contains(name) }
            guard days.count >= 5 else { continue }
            let done = days.filter { $0.done.contains(name) }.count
            let rate = Double(done) / Double(days.count)
            if rate >= 0.7 {
                out.append("you finish \(name) most days (\(done) of the last \(days.count)).")
            } else if rate <= 0.4 {
                out.append("you often skip \(name) (done \(done) of the last \(days.count) days).")
            }
            /* a day of the week it's always skipped (2+ of them), while
               other days it gets done */
            if rate >= 0.4 {
                let byDay = Dictionary(grouping: days) { Diary.weekday($0.date) ?? "" }
                for (wd, ds) in byDay.sorted(by: { $0.key < $1.key }) where !wd.isEmpty && ds.count >= 2 {
                    if !ds.contains(where: { $0.done.contains(name) }) {
                        out.append("you usually skip \(name) on \(wd)s.")
                    }
                }
            }
        }
        let byTitle = Dictionary(grouping: Diary.moves, by: \.title)
        for (title, ms) in byTitle.sorted(by: { $0.key < $1.key }) {
            let byTime = Dictionary(grouping: ms, by: \.to)
            if let (to, same) = byTime.max(by: { $0.value.count < $1.value.count }), same.count >= 2 {
                out.append("you usually move \(title) to \(Addons.fmtClock(to)).")
            }
        }
        return out
    }

    /// everything Rilo has SEEN them do, for the AI (with the scroll
    /// pattern and how his suggestions went)
    var seenLines: [String] {
        var out = diaryLines
        if let p = patternLine { out.append(p) }
        for (text, s) in SuggestFeedback.recent(SuggestFeedback.scores).prefix(8) {
            if s.done >= 2 && s.done > s.skipped { out.append("liked doing \"\(text)\" (did it \(s.done) times).") }
            else if s.skipped >= 2 && s.done == 0 { out.append("never does \"\(text)\" (skipped \(s.skipped) times), don't suggest it.") }
        }
        return out
    }
}

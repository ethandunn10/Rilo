import Foundation

/// HABITS FIRST (Ethan's "rilo-earn-time-plan"): the blocked apps start
/// every day LOCKED until today's 1-3 habits are done ("read my bible 20
/// min", "basketball 20 min"). Each finished habit also earns bonus
/// minutes (2:1, so 20 min → 10 min, at most 60 a day, gone at midnight).
/// Once they're all done, the normal plan runs (daily limit / opens /
/// block time). The emergency pass still works. Proof is Rilo's timer
/// (honor system) plus an optional photo that never leaves the phone.
///
/// Saved on its own key (not in SavedState), so it can't upset the main
/// save. Each day starts fresh by date.
nonisolated struct Habit: Codable, Equatable, Identifiable, Sendable {
    var id: String = UUID().uuidString
    var name: String
    var mins: Int
}

/// today's progress
nonisolated struct HabitDay: Codable, Equatable, Sendable {
    var date = ""
    /// finished habit ids
    var done: [String] = []
    /// habit id → when its timer started running (ms). Leaving Rilo
    /// doesn't stop it: the time counts from here.
    var startedAt: [String: Double] = [:]
    /// habit id → seconds counted before a pause
    var banked: [String: Double] = [:]
    /// bonus minutes earned today (capped)
    var bonusMins = 0
    /// habit id → the proof photo's file name (Documents/habit-photos)
    var photos: [String: String] = [:]
}

nonisolated struct Habits: Codable, Equatable, Sendable {
    var on = false
    var list: [Habit] = []
    var day = HabitDay()

    static let MAX = 3
    static let LENGTHS = [10, 20, 30, 45, 60]
    /// at most this many bonus minutes a day
    static let BONUS_CAP = 60
    /// xp for each finished habit
    static let XP = 15
    /// 15 bonus minutes = 1 open on the open limit plan
    static let MINS_PER_OPEN = 15

    /// 2:1 → 20 min of habit earns 10 min
    static func bonusFor(_ mins: Int) -> Int { max(0, mins) / 2 }

    /// bonus minutes as opens, in halves: 10 → ½, 15 → 1, 25 → 1½
    static func opensFor(bonusMins: Int) -> Double {
        (Double(bonusMins) / Double(MINS_PER_OPEN) * 2).rounded(.down) / 2
    }

    /// "read my bible, 20 min"
    static func label(_ h: Habit) -> String { "\(h.name), \(h.mins) min" }

    // MARK: saving

    static let KEY = "rilo.habits"

    static func load() -> Habits {
        guard let data = UserDefaults.standard.data(forKey: KEY),
              let h = try? JSONDecoder().decode(Habits.self, from: data) else { return Habits() }
        return h
    }

    static func save(_ h: Habits) {
        if let data = try? JSONEncoder().encode(h) { UserDefaults.standard.set(data, forKey: KEY) }
    }

    /// the proof photos live here, on the phone only
    static var photoDir: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("habit-photos", isDirectory: true)
    }
}

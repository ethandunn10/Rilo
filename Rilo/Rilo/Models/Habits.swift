import Foundation

/// HABITS FIRST: the blocked apps start every day LOCKED until today's 1-3
/// habits are done ("read 1 chapter of your bible · 15 min"). Then the
/// normal plan runs (open limit / total time / block time). The emergency
/// pass still works.
///
/// Each habit earns a reward in the PLAN's own unit, picked when it's made:
///   open limit   +½, +1 or +2 opens (default +1)
///   total time   +5, +10, +15 or +20 min on today's limit (default +10,
///                never more than the habit's own minutes)
///   block time   nothing: finishing them just unlocks the day
/// At most 60 earned min or 4 earned opens a day. Gone at midnight.
///
/// How each habit is tracked (picked from its name, they can change it):
///   app      it happens in an app (bible, podcast, duolingo, kindle…): they
///            pick that app once, iOS counts the real minutes in it (a
///            DeviceActivity threshold), done on its own, even Rilo closed
///   timer    Rilo's timer, honor system (paper book, prayer, chores…)
///   health   workouts, runs, steps, sports: Apple Health is "coming soon",
///            the timer for now
///
/// Saved on its own key (not in SavedState), so it can't upset the main
/// save. Each day starts fresh by date.
nonisolated struct Habit: Codable, Equatable, Identifiable, Sendable {
    var id: String = UUID().uuidString
    var name: String
    var mins: Int
    /// "app" | "timer" | "health"
    var track: String = "timer"
    /// they picked how it's tracked themselves (typing no longer changes it)
    var trackSet = false
    /// open limit's reward: 0.5, 1 or 2
    var rewardOpens: Double = 1
    /// total time's reward: 5, 10, 15 or 20 (never more than `mins`)
    var rewardMins: Int = 10
    /// they picked the reward themselves (changing the minutes no longer
    /// changes it); until then it's Rilo's suggestion for the minutes
    var rewardSet = false

    /// no reward given → Rilo's suggestion for these minutes (20 min → +10)
    init(id: String = UUID().uuidString, name: String, mins: Int, track: String? = nil,
         rewardOpens: Double? = nil, rewardMins: Int? = nil) {
        self.id = id
        self.name = name
        self.mins = mins
        self.track = track ?? Habits.guessTrack(name)
        self.trackSet = track != nil
        self.rewardOpens = rewardOpens ?? Habits.suggestedOpens(mins)
        self.rewardMins = rewardMins ?? Habits.suggestedMins(mins)
        self.rewardSet = rewardOpens != nil || rewardMins != nil
    }

    /* a save from before tracking / rewards existed still loads */
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        mins = try c.decode(Int.self, forKey: .mins)
        track = try c.decodeIfPresent(String.self, forKey: .track) ?? Habits.guessTrack(name)
        trackSet = try c.decodeIfPresent(Bool.self, forKey: .trackSet) ?? false
        rewardOpens = try c.decodeIfPresent(Double.self, forKey: .rewardOpens) ?? Habits.suggestedOpens(mins)
        rewardMins = try c.decodeIfPresent(Int.self, forKey: .rewardMins) ?? Habits.suggestedMins(mins)
        rewardSet = try c.decodeIfPresent(Bool.self, forKey: .rewardSet) ?? false
    }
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
    /// minutes earned today on the total time plan (capped)
    var bonusMins = 0
    /// opens earned today on the open limit plan (capped)
    var bonusOpens: Double = 0
    /// habit id → the proof photo's file name (Documents/habit-photos)
    var photos: [String: String] = [:]
    /// times they skipped their habits with a pass today (the night check-in says so)
    var skips = 0

    init(date: String = "") { self.date = date }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        done = try c.decodeIfPresent([String].self, forKey: .done) ?? []
        startedAt = try c.decodeIfPresent([String: Double].self, forKey: .startedAt) ?? [:]
        banked = try c.decodeIfPresent([String: Double].self, forKey: .banked) ?? [:]
        bonusMins = try c.decodeIfPresent(Int.self, forKey: .bonusMins) ?? 0
        bonusOpens = try c.decodeIfPresent(Double.self, forKey: .bonusOpens) ?? 0
        photos = try c.decodeIfPresent([String: String].self, forKey: .photos) ?? [:]
        skips = try c.decodeIfPresent(Int.self, forKey: .skips) ?? 0
    }
}

nonisolated struct Habits: Codable, Equatable, Sendable {
    var on = false
    var list: [Habit] = []
    var day = HabitDay()

    static let MAX = 3
    static let LENGTHS = [10, 20, 30, 45, 60]
    /// "custom" minutes stay in here
    static let MIN_MINS = 1
    static let MAX_MINS = 180
    /// at most this much earned a day
    static let CAP_MINS = 60
    static let CAP_OPENS: Double = 4
    /// the reward choices
    static let REWARD_OPENS: [Double] = [0.5, 1, 2]
    static let REWARD_MINS = [5, 10, 15, 20]
    /// xp for each finished habit
    static let XP = 15

    /// "read my bible, 20 min"
    static func label(_ h: Habit) -> String { "\(h.name), \(h.mins) min" }

    // MARK: tracking

    static let TRACKS = ["app", "timer", "health"]

    /// it happens in an app → iOS can count it
    private static let APP_WORDS = "bible|podcast|duolingo|kindle|audiobook|audible|libby|spanish|french|german|language|headspace|calm app|meditat|khan|quizlet|anki|youversion"
    /// a workout / sport → Apple Health (soon)
    private static let HEALTH_WORDS = "workout|work out|\\brun|running|jog|walk|steps|gym|lift|pushup|push-up|squat|swim|bike|cycling|yoga|basketball|soccer|football|baseball|tennis|golf|hockey|volleyball|shots|sprint|cardio|stretch"

    /// picked from the name: "read my bible" → app, "basketball" → health,
    /// "read my book" → timer
    static func guessTrack(_ name: String) -> String {
        let n = name.lowercased()
        if JS.test(APP_WORDS, n) { return "app" }
        if JS.test(HEALTH_WORDS, n) { return "health" }
        return "timer"
    }

    /// the card's "how it's tracked" line
    static func trackLine(_ track: String) -> String {
        switch track {
        case "app": return "counts your time in the app"
        case "health": return "apple health · coming soon"
        default: return "rilo timer"
        }
    }

    /// the editor's chip for each way
    static func trackChip(_ track: String) -> String {
        switch track {
        case "app": return "app time"
        case "health": return "apple health"
        default: return "timer"
        }
    }

    // MARK: rewards (the plan's own unit)

    /// "½", "1", "2", "1½"
    static func half(_ x: Double) -> String {
        let whole = Int(x.rounded(.down))
        let h = x - Double(whole) >= 0.5
        return whole == 0 && h ? "½" : "\(whole)\(h ? "½" : "")"
    }

    /// Rilo's suggested reward for a habit this long (total time): about
    /// half its minutes. 10 → +5, 15 or 20 → +10, 30 → +15, 45+ → +20
    static func suggestedMins(_ mins: Int) -> Int {
        mins <= 10 ? 5 : mins <= 20 ? 10 : mins <= 30 ? 15 : 20
    }

    /// …and on the open limit: up to 15 min → +½, up to 30 → +1, more → +2
    static func suggestedOpens(_ mins: Int) -> Double {
        mins <= 15 ? 0.5 : mins <= 30 ? 1 : 2
    }

    /// total time's reward, never more than the habit's own minutes
    static func rewardMins(_ h: Habit) -> Int {
        let fit = REWARD_MINS.filter { $0 <= h.mins }
        return min(h.rewardMins, fit.last ?? REWARD_MINS[0])
    }

    /// "earns +1 open" / "earns +10 min of scrolling" / "" (block time)
    static func rewardLine(_ h: Habit, plan: String) -> String {
        switch plan {
        case "opens": return "earns +\(half(h.rewardOpens)) open\(h.rewardOpens > 1 ? "s" : "")"
        case "daily": return "earns +\(rewardMins(h)) min of scrolling"
        default: return ""
        }
    }

    /// a habit tile for each hobby word they picked in onboarding
    /// (AboutModel.hobbies): short name + minutes. Not here (gaming,
    /// friends) = not a habit.
    static let FROM_HOBBY: [String: (String, Int)] = [
        "basketball": ("basketball", 20), "soccer": ("soccer", 20), "football": ("football", 20),
        "golf": ("golf", 20), "baseball": ("baseball", 20), "tennis": ("tennis", 20),
        "gym": ("gym", 30), "running": ("run", 20), "home workouts": ("workout", 20),
        "guitar": ("guitar", 20), "piano": ("piano", 20), "singing": ("sing", 20), "making beats": ("make beats", 30),
        "drawing": ("draw", 20), "painting": ("paint", 20), "photography": ("photos", 20),
        "filming": ("film", 20), "editing": ("edit", 20), "making videos": ("make a video", 30),
        "coding": ("code", 30), "lego/models": ("build", 30), "building stuff": ("build", 30),
        "reading": ("read", 20), "cooking": ("cook", 30), "outside": ("go outside", 20),
    ]
    /// …and for the goals they picked
    static let FROM_GOAL: [String: (String, Int)] = [
        "better grades": ("homework", 30), "build something": ("build", 30),
    ]

    /// a little picture for the card, from the name
    static func emoji(_ name: String) -> String {
        let n = name.lowercased()
        let map: [(String, String)] = [
            ("bible|pray|church|devotion", "🙏"), ("podcast|audiobook|audible", "🎧"),
            ("duolingo|spanish|french|german|language", "🦉"), ("kindle|read|book|chapter|pages", "📖"),
            ("basketball|shots|hoop|free throw", "🏀"), ("soccer", "⚽"), ("football", "🏈"), ("baseball", "⚾"),
            ("tennis", "🎾"), ("golf", "⛳"), ("\\brun|jog|mile", "🏃"), ("walk|steps", "🚶"),
            ("gym|lift|pushup|push-up|squat|workout|work out", "💪"), ("stretch|yoga", "🧘"),
            ("guitar", "🎸"), ("piano", "🎹"), ("sing|music|song|instrument|drum", "🎵"),
            ("draw|sketch|paint|art", "🎨"), ("photo", "📷"), ("film|video", "🎥"), ("\\bedit", "✂️"),
            ("beats", "🎧"), ("lego|\\bbuild", "🛠️"), ("outside", "🌳"), ("code|coding|app", "💻"), ("homework|study|flash card|math", "📚"),
            ("chore|clean|dishes|laundry|room", "🧹"), ("meditat|breath|calm", "🌿"), ("cook|bake", "🍳"),
        ]
        return map.first { JS.test($0.0, n) }?.1 ?? "✅"
    }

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

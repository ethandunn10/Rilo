import Foundation

/// HABITS FIRST: the blocked apps start every day LOCKED until today's 1-3
/// habits are done ("read 1 chapter of your bible · 15 min"). Then the
/// normal plan runs (open limit / total time / block time). The emergency
/// pass still works.
///
/// Each habit earns a reward in the PLAN's own unit, picked when it's made
/// (RILO_RULES.md §9):
///   open limit   +½ or +1 open (15 min an open, so never more than 15 min)
///   total time   +5, +10 or +15 min on today's limit (never more than the
///                habit's own minutes)
///   block time   nothing: finishing them just unlocks the day
/// At most 45 earned min (3 opens) a day. Finishing one shows the reward
/// screen; the reward counts once they tap "claim". Gone at midnight.
///
/// How each habit is tracked (picked from its name, they can change it):
///   app      it happens in an app (bible, podcast, duolingo, kindle…): they
///            pick that app once, iOS counts the real minutes in it (a
///            DeviceActivity threshold), done on its own, even Rilo closed
///   timer    Rilo's timer, honor system (paper book, prayer, chores…)
///   health   workouts, runs, sports: the timer, AND Rilo checks Apple
///            Health. A workout today (not typed in by hand) at least the
///            habit's length checks it off: "verified ✓"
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
    /// open limit's reward: 0.5 or 1
    var rewardOpens: Double = 1
    /// total time's reward: 5, 10 or 15 (never more than `mins`)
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
    /// finished habits whose reward hasn't been claimed yet (gone at midnight)
    var toClaim: [String] = []
    /// timer habits that started over because they left to scroll (the
    /// card and the timer say so until it's started again)
    var resetIds: [String] = []
    /// done because Apple Health has a workout for it (not typed in by
    /// hand): the row says "verified ✓"
    var verified: [String] = []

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
        toClaim = try c.decodeIfPresent([String].self, forKey: .toClaim) ?? []
        resetIds = try c.decodeIfPresent([String].self, forKey: .resetIds) ?? []
        verified = try c.decodeIfPresent([String].self, forKey: .verified) ?? []
    }
}

nonisolated struct Habits: Codable, Equatable, Sendable {
    var on = false
    var list: [Habit] = []
    var day = HabitDay()

    static let MAX = 3
    static let LENGTHS = [10, 20, 30, 45, 60]
    /// "custom" minutes stay in here
    static let MIN_MINS = 5
    static let MAX_MINS = 180
    /// at most this much earned a day (45 min = 3 opens of 15 min)
    static let CAP_MINS = 45
    static let CAP_OPENS: Double = 3
    /// the reward choices (never more than 15 min a habit)
    static let REWARD_OPENS: [Double] = [0.5, 1]
    static let REWARD_MINS = [5, 10, 15]
    /// xp for each finished habit
    static let XP = 15

    /// "read my bible, 20 min"
    static func label(_ h: Habit) -> String { "\(h.name), \(h.mins) min" }

    /// a name that's just one vague word gets made specific ("piano" →
    /// "practice piano"); anything they typed with 2+ words stays theirs
    static func specific(_ name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !n.contains(" ") else { return n }
        return SPECIFIC[n] ?? n
    }
    static let SPECIFIC: [String: String] = [
        "piano": "practice piano", "guitar": "practice guitar", "drums": "practice drums",
        "violin": "practice violin", "sing": "practice singing", "singing": "practice singing",
        "basketball": "shoot hoops", "soccer": "practice soccer", "football": "practice football",
        "baseball": "practice baseball", "tennis": "practice tennis", "golf": "practice golf",
        "volleyball": "practice volleyball", "hockey": "practice hockey",
        "gym": "work out at the gym", "workout": "do a workout", "run": "go for a run",
        "running": "go for a run", "walk": "go for a walk", "draw": "draw something",
        "drawing": "draw something", "paint": "paint something", "painting": "paint something",
        "photos": "take photos outside", "photography": "take photos outside",
        "film": "film a video", "filming": "film a video", "edit": "edit a video",
        "editing": "edit a video", "code": "work on a coding project", "coding": "work on a coding project",
        "build": "build something", "read": "read a book", "reading": "read a book",
        "cook": "cook something", "cooking": "cook something", "outside": "go outside",
        "homework": "do homework", "study": "study for school", "stretch": "do a stretch routine",
        "yoga": "do yoga", "meditate": "meditate quietly", "pray": "take time to pray",
        "bible": "read my bible", "chores": "do chores", "podcast": "listen to a podcast",
        "duolingo": "do a duolingo lesson", "journal": "write in a journal", "write": "write something",
    ]

    // MARK: tracking

    static let TRACKS = ["app", "timer", "health"]

    /// it happens in an app → iOS can count it
    private static let APP_WORDS = "bible|podcast|duolingo|kindle|audiobook|audible|libby|spanish|french|german|language|headspace|calm app|meditat|khan|quizlet|anki|youversion"
    /// a workout / sport people record as a workout → Apple Health
    /// (steps, shots, pushups, stretching: the timer, no workout to check)
    private static let HEALTH_WORDS = "workout|work out|\\brun|running|jog|walk|gym|lift|swim|bike|cycling|yoga|basketball|soccer|football|baseball|tennis|golf|hockey|volleyball|sprint|cardio"

    /// picked from the name: "read my bible" → app, "basketball" → health,
    /// "read my book" → timer
    static func guessTrack(_ name: String) -> String {
        let n = name.lowercased()
        if JS.test(APP_WORDS, n) { return "app" }
        if JS.test(HEALTH_WORDS, n) { return "health" }
        return "timer"
    }

    /// the card's "how it's tracked" line. `counted`: iOS is really counting
    /// its app (an app picked, real Screen Time); otherwise it's the timer,
    /// and the line never claims more than that.
    static func trackLine(_ track: String, counted: Bool = false) -> String {
        switch track {
        case "app" where counted: return "counts your real time in its app"
        case "health" where counted: return "timer, or a workout in apple health"
        case "health": return "timer · on your honor"
        default: return "timer · on your honor"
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
    /// half its minutes. 10 → +5, 15 or 20 → +10, 30+ → +15
    static func suggestedMins(_ mins: Int) -> Int {
        mins <= 10 ? 5 : mins <= 20 ? 10 : 15
    }

    /// …and on the open limit: up to 20 min → +½ open, more → +1 open
    static func suggestedOpens(_ mins: Int) -> Double {
        mins <= 20 ? 0.5 : 1
    }

    /// the open choices this long a habit can earn, never more than the
    /// habit's own time: +½ open (7½ min) from 8 min, +1 open (15 min) from
    /// 15 min; shorter habits earn no opens
    static func rewardOpensFit(_ mins: Int) -> [Double] { mins >= 15 ? REWARD_OPENS : mins >= 8 ? [0.5] : [] }

    /// the opens reward, never more than the habit's own time (0 = none)
    static func rewardOpens(_ h: Habit) -> Double { min(h.rewardOpens, rewardOpensFit(h.mins).last ?? 0) }

    /// one vague word Rilo can't make specific ("math", "stuff")
    static func tooVague(_ name: String) -> Bool {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return !n.isEmpty && !n.contains(" ") && SPECIFIC[n] == nil
    }

    /// total time's reward, never more than the habit's own minutes
    static func rewardMins(_ h: Habit) -> Int {
        let fit = REWARD_MINS.filter { $0 <= h.mins }
        return min(h.rewardMins, fit.last ?? REWARD_MINS[0])
    }

    /// "+1 open", "+½ open", "+10 min" (nothing on block time)
    static func rewardAmount(_ h: Habit, plan: String) -> String {
        switch plan {
        case "opens": let o = rewardOpens(h); return o > 0 ? opensText(o) : ""
        case "daily": return "+\(rewardMins(h)) min"
        default: return ""
        }
    }

    /// "+½ open", "+1 open", "+1½ opens"
    static func opensText(_ o: Double) -> String { "+\(half(o)) open\(o > 1 ? "s" : "")" }

    /// "earns +1 open" / "earns +10 min" / "" (block time)
    static func rewardLine(_ h: Habit, plan: String) -> String {
        let a = rewardAmount(h, plan: plan)
        return a.isEmpty ? "" : "earns " + a
    }

    /// a habit tile for each hobby word they picked in onboarding
    /// (AboutModel.hobbies): short name + minutes. Not here (gaming,
    /// friends) = not a habit.
    static let FROM_HOBBY: [String: (String, Int)] = [
        "basketball": ("shoot hoops", 20), "soccer": ("practice soccer", 20), "football": ("practice football", 20),
        "golf": ("practice golf", 20), "baseball": ("practice baseball", 20), "tennis": ("practice tennis", 20),
        "gym": ("work out at the gym", 30), "running": ("go for a run", 20), "home workouts": ("do a home workout", 20),
        "guitar": ("practice guitar", 20), "piano": ("practice piano", 20), "singing": ("practice singing", 20),
        "making beats": ("make a beat", 30),
        "drawing": ("draw something", 20), "painting": ("paint something", 20), "photography": ("take photos outside", 20),
        "filming": ("film a video", 20), "editing": ("edit a video", 20), "making videos": ("film a video", 30),
        "coding": ("work on a coding project", 30), "lego/models": ("build a model", 30), "building stuff": ("build something", 30),
        "reading": ("read a book", 20), "cooking": ("cook something", 30), "outside": ("go outside", 20),
    ]
    /// …and for the goals they picked
    static let FROM_GOAL: [String: (String, Int)] = [
        "better grades": ("do homework", 30), "build something": ("build something", 30),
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
            ("draw|sketch|paint|art", "🎨"), ("photo", "📷"), ("\\bedit", "✂️"), ("film|video", "🎥"),
            ("\\bbeat", "🎧"), ("lego|\\bbuild", "🛠️"), ("outside", "🌳"), ("code|coding|app", "💻"), ("homework|study|flash card|math", "📚"),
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

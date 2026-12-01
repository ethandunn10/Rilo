import Foundation

/// The shapes of everything App.jsx keeps in state (see lib/storage.js
/// DEFAULT_STATE for what each one means). Codable so they can be saved.

nonisolated struct AboutExtra: Codable, Equatable, Sendable {
    var hobby: [String] = []
    var goal: [String] = []
}

/// what Rilo knows about them. Since round 8 the source of truth is
/// `tiles` (what they'd rather be doing: "sports", "music"…), `details`
/// (per tile: "basketball", "practice at home", "guitar"…; tile "other"
/// holds what they typed) and `why` (their one reason for less screen
/// time). `on` / `extra` are the old chip picks, kept so old saves decode,
/// and moved onto tiles once (AboutModel.migrate).
nonisolated struct About: Codable, Equatable, Sendable {
    var on: [String: Bool]
    var extra = AboutExtra()
    /// '' = not asked, then 'yes' | 'sometimes' | 'no'
    var creator = ""
    /// set by the first-week "when do you scroll the most?" question
    var scrollWhen: [String]? = nil
    var tiles: [String] = []
    var details: [String: [String]] = [:]
    /// their FIRST reason for less screen time (kept for older code and
    /// saves; always `whys.first`)
    var why: String? = nil {
        didSet {
            guard why != whys.first else { return }
            if let w = why { whys = Array(([w] + whys.filter { $0 != w }).prefix(About.MAX_WHYS)) } else { whys = [] }
        }
    }
    /// every reason they picked, up to 3 (onboarding + what rilo knows)
    var whys: [String] = [] { didSet { if why != whys.first { why = whys.first } } }
    static let MAX_WHYS = 3
    /// calendar things they deleted from "what rilo knows" (never shown again)
    var hiddenCal: [String] = []
    /// facts they deleted (never re-learned or used again)
    var forgotten: [String] = []
    /// the old picks were moved onto tiles
    var migrated = false
    /// short things Rilo learned in check-ins ("practice: tuesdays 6-8")
    var facts: [String] = []
    /// check-in questions already answered (never asked again)
    var answeredQs: [String] = []
    /// the last check-in's topic (the next one picks another)
    var lastQTopic: String? = nil

    init(on: [String: Bool], extra: AboutExtra = AboutExtra(), creator: String = "", scrollWhen: [String]? = nil,
         tiles: [String] = [], details: [String: [String]] = [:], why: String? = nil, migrated: Bool = false,
         facts: [String] = [], answeredQs: [String] = [], lastQTopic: String? = nil) {
        self.on = on; self.extra = extra; self.creator = creator; self.scrollWhen = scrollWhen
        self.tiles = tiles; self.details = details; self.why = why; self.whys = why.map { [$0] } ?? []
        self.migrated = migrated
        self.facts = facts; self.answeredQs = answeredQs; self.lastQTopic = lastQTopic
    }

    /* every field optional on the way in, so saves from before any of
       them existed still load */
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        on = (try? c.decodeIfPresent([String: Bool].self, forKey: .on)) ?? [:]
        extra = (try? c.decodeIfPresent(AboutExtra.self, forKey: .extra)) ?? AboutExtra()
        creator = (try? c.decodeIfPresent(String.self, forKey: .creator)) ?? ""
        scrollWhen = try? c.decodeIfPresent([String].self, forKey: .scrollWhen)
        tiles = (try? c.decodeIfPresent([String].self, forKey: .tiles)) ?? []
        details = (try? c.decodeIfPresent([String: [String]].self, forKey: .details)) ?? [:]
        why = try? c.decodeIfPresent(String.self, forKey: .why)
        whys = (try? c.decodeIfPresent([String].self, forKey: .whys)) ?? (why.map { [$0] } ?? [])
        hiddenCal = (try? c.decodeIfPresent([String].self, forKey: .hiddenCal)) ?? []
        forgotten = (try? c.decodeIfPresent([String].self, forKey: .forgotten)) ?? []
        migrated = (try? c.decodeIfPresent(Bool.self, forKey: .migrated)) ?? false
        facts = (try? c.decodeIfPresent([String].self, forKey: .facts)) ?? []
        answeredQs = (try? c.decodeIfPresent([String].self, forKey: .answeredQs)) ?? []
        lastQTopic = try? c.decodeIfPresent(String.self, forKey: .lastQTopic)
    }
}

/// which apps they picked: the starting five toggled + any they added
nonisolated struct PickedApps: Codable, Equatable, Sendable {
    var on: [String: Bool] = [:]
    var extra: [String] = []
}

/// hours: now = what they're on today, goal = the daily goal
nonisolated struct TimeGoal: Codable, Equatable, Sendable {
    var now: Double
    var goal: Double
}

/// real "4th time today" counts, per app
nonisolated struct OpenCounts: Codable, Equatable, Sendable {
    var date: String
    var counts: [String: Int] = [:]
}

nonisolated struct Stats: Codable, Equatable, Sendable {
    var savedMinutes: Double = 0
    var saidNo: Int = 0
}

nonisolated struct Program: Codable, Equatable, Sendable {
    var week = 1
    var daysDone = 0
    var daysOver = 0
    var done = false
}

nonisolated struct BorrowedToday: Codable, Equatable, Sendable { var app: String }

/// the last session that ended, so reopening inside two minutes carries it on
nonisolated struct LastSession: Codable, Equatable, Sendable {
    var app: String
    var endedAt: Double
    var mins: Double
    var charged: Double
}

/// everything that resets at midnight
nonisolated struct DayState: Codable, Equatable, Sendable {
    var date: String
    var used: [String: Double] = [:]
    var opensUsed: [String: Double] = [:]
    var passes = 0
    var borrowed: BorrowedToday? = nil
    var lastSession: LastSession? = nil
    var sinceBlocked: Double = 999
    var lastBlockedAt: Double? = nil
    /// habits first: opens earned today (AppState+Habits), ONE pool for
    /// every blocked app
    var bonusOpens: Double = 0
    /// how much of that pool each app has used (charged when its session
    /// ends), so switching an app's mode mid-day never gives it back
    var bonusUsed: [String: Double] = [:]
}

/// A save from before `bonusOpens` existed still loads (field by field).
extension DayState {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        used = try c.decodeIfPresent([String: Double].self, forKey: .used) ?? [:]
        opensUsed = try c.decodeIfPresent([String: Double].self, forKey: .opensUsed) ?? [:]
        passes = try c.decodeIfPresent(Int.self, forKey: .passes) ?? 0
        borrowed = try c.decodeIfPresent(BorrowedToday.self, forKey: .borrowed)
        lastSession = try c.decodeIfPresent(LastSession.self, forKey: .lastSession)
        sinceBlocked = try c.decodeIfPresent(Double.self, forKey: .sinceBlocked) ?? 999
        lastBlockedAt = try c.decodeIfPresent(Double.self, forKey: .lastBlockedAt)
        bonusOpens = try c.decodeIfPresent(Double.self, forKey: .bonusOpens) ?? 0
        bonusUsed = try c.decodeIfPresent([String: Double].self, forKey: .bonusUsed) ?? [:]
    }
}

/// tomorrow's IOU: the app half an open comes off, and the day it's due
nonisolated struct BorrowIOU: Codable, Equatable, Sendable {
    var date = ""
    var app = ""
}

nonisolated struct StepState: Codable, Equatable, Sendable {
    var week = 0
    var app = ""
    /// 'idle' | 'offered' | 'accepted' | 'skipped'
    var status = "idle"
    var done = false
    var skipAt: Double? = nil
}

nonisolated struct FocusBlock: Codable, Equatable, Sendable {
    var on = false
    var until = ""
    /// when it really ends (ms): a focus block is "the next N minutes",
    /// so it ends once, never again the next morning, and works past midnight
    var endsAt: Double? = nil

    /// on, and its time isn't up (a block saved without an end is over)
    func active(nowMs: Double = JS.nowMs) -> Bool {
        on && (endsAt.map { nowMs < $0 } ?? false)
    }

    static func starting(_ mins: Int) -> FocusBlock {
        FocusBlock(on: true, until: ScheduleCard.endsIn(mins), endsAt: JS.nowMs + Double(mins) * 60_000)
    }
}

nonisolated struct HistoryDay: Codable, Equatable, Sendable {
    var date: String
    var used: Double
    var goal: Double
    var hit: Bool
}

nonisolated struct Checkin: Codable, Equatable, Sendable {
    var app: String
    var reason: String
    var why: String
    var promised: Double
    var length: String
    var cost: Double
    var at: Double
    var date: String
    var used: Double? = nil
    var gone: Double? = nil
    var over: Bool? = nil
}

/// The one blocking rule they picked on the plan screen (AppState+Plan):
///   opens      X opens a day, Y min each, per app (the Limited apps)
///   daily      X minutes a day in total on the picked apps, then all lock
///   blocktime  the picked apps lock during school hours / after 10pm
///              (Bedtime + School, which already lock any app)
nonisolated struct PlanRule: Codable, Equatable, Sendable {
    var kind = "opens"
    /// daily: the total, in minutes
    var dailyMins = 120
    /// picked yet? (until then the plan screen applies Rilo's pick)
    var chosen = false
    /// the per-app opens while another rule is on, so switching back
    /// gives them back
    var opensSettings: [String: AppSetting] = [:]
}

nonisolated struct Bedtime: Codable, Equatable, Sendable {
    var on = false
    var from = "22:30"
    var to = "07:00"
}

nonisolated struct School: Codable, Equatable, Sendable {
    var on = false
    var days = ["mon", "tue", "wed", "thu", "fri"]
    var from = "08:15"
    var to = "15:00"
}

nonisolated struct Friend: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var name: String
    var skin: String
    var mood: String
    var streak: Int
    var nudged: Bool
    var code: String? = nil
}

nonisolated struct Buddies: Codable, Equatable, Sendable {
    var code = ""
    var friends: [Friend] = []
}

nonisolated struct ScheduleRow: Codable, Equatable, Sendable {
    var at: String
    var title: String
    var note: String
}

/// Something on their plan that THEY added (the edit button) or told Rilo
/// ("i have practice tuesdays 6-8"). `days` = the weekdays it repeats on
/// ("mon"…"sun"); empty = just `date` (YYYY-MM-DD).
nonisolated struct PlanItem: Codable, Equatable, Identifiable, Sendable {
    var id = UUID().uuidString
    var title: String
    /// "HH:MM", 24-hour
    var start: String
    var end: String? = nil
    var days: [String] = []
    var date: String? = nil

    func isOn(dateKey: String, weekday: String) -> Bool {
        days.isEmpty ? date == dateKey : days.contains(weekday)
    }
}

nonisolated struct SchedulePlan: Codable, Equatable, Sendable {
    /// 'rilo' | 'own'
    var mode = "rilo"
    var rows: [ScheduleRow] = []
}

nonisolated struct CreatorActive: Codable, Equatable, Sendable {
    var task: String
    var duration: Double?
    var startedAt: Double
}

/// Creator Mode time, tracked separately from recreational screen time
nonisolated struct CreatorStats: Codable, Equatable, Sendable {
    var date: String
    var todayMinutes: Double = 0
    var totalMinutes: Double = 0
    var sessions = 0
    var active: CreatorActive? = nil
}

nonisolated struct CalendarLink: Codable, Equatable, Sendable {
    var on = false
    var which = ""
    var sources: [String] = []
}

nonisolated struct NightSaid: Codable, Equatable, Sendable {
    var today = ""
    var tomorrow = ""
}

nonisolated struct NightTask: Codable, Equatable, Sendable {
    var title: String
    var note: String
}

/// the nightly check-in: `at` is the time they picked
nonisolated struct NightCheck: Codable, Equatable, Sendable {
    var date = ""
    var said: NightSaid? = nil
    var tasks: [NightTask] = []
    var at = "21:00"
}

/// the first week of questions (FirstWeek)
nonisolated struct Drip: Codable, Equatable, Sendable {
    var day = 1
    var done: [String] = []
    var askedOn = 0
}

nonisolated struct StrictState: Codable, Equatable, Sendable {
    var on = false
    /// 1 | 3 | 7
    var days = 7
    /// 'all' | 'school' | 'night'
    var when = "all"
    /// set when they ask to turn it off: it runs for another 24h (ms)
    var endingAt: Double? = nil
    /// "how long?": when it ends by itself (ms); nil = until they turn it off
    var until: Double? = nil
    var declined = 0
    var suggestedOn = ""
}

/// The session being "opened" right now (App.jsx `session`).
nonisolated struct Session: Equatable, Sendable {
    var app: String? = nil
    /// how many more minutes it may run
    var cap: Double = 5
    /// minutes already spent in this session before a reopen
    var carried: Double = 0
    /// opens this session has already cost
    var charged: Double = 0
    /// 'open' | 'pass' | 'free' | 'always'
    var kind = "open"
    /// the app's per-open length
    var minutes = 15
    /// ms since 1970 when the shield came down (real Screen Time's
    /// "go ahead" screen counts the wall clock from here)
    var startedAt: Double = 0
}

/// "you closed 7 min early" — shown on Home once
nonisolated struct SavedNote: Equatable, Sendable {
    var app: String
    var mins: Int
    /// what that early relock cost (the toast only shows for ½)
    var cost: Double = 0.5
}

/// what the day summary shows
nonisolated struct DayResult: Equatable, Sendable {
    var used: Double
    var goal: Double
    var hit: Bool
    var xp: Int
    var streak: Int
    var under: Double
    var repeated: Bool
}

/// a loosening change waiting on rilo's "are you sure"
nonisolated struct LoosenAsk: Equatable, Sendable {
    var app: String
    var next: AppSetting
}

/// what startCheckedIn() takes from the check-in
nonisolated struct CheckinPick: Equatable, Sendable {
    var reason: String
    var why: String = ""
    var mins: Double
    /// 'quick' | 'full'
    var length: String
    var cost: Double
}

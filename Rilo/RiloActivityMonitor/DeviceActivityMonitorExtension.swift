import Foundation
import DeviceActivity
import ManagedSettings
import WidgetKit

/// Target: RiloActivityMonitor (Device Activity Monitor Extension).
/// Also needs Shared/AppGroup.swift, Shared/RiloShared.swift, Shared/RiloTokens.swift.
///
/// iOS runs this even when Rilo is closed:
///   rilo.daily   intervalDidStart at midnight → fresh day, every shield back up
///   rilo.session the open's window: thresholds at half the minutes (halves)
///                and all of them (time's up → shield again); the window
///                ending means they left → shield again
///   rilo.block.* bedtime / school / focus windows: start → every picked
///                app locks ("<kind>. locked till <end>" on the shield);
///                end → the lock lifts, giving back habits / daily limit /
///                no-opens locks that still hold
/// Each ended session is written to the App Group for the app to charge.
nonisolated final class DeviceActivityMonitorExtension: DeviceActivityMonitor {
    private let store = ManagedSettingsStore(named: .rilo)

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        /* the backup relock: the open's time is up by the clock. If the
           usage event already did it, there's nothing left to do. */
        if activity == .riloRelock {
            guard let key = RiloShared.pendingRelock else { return }
            relock(key)
            return
        }
        /* a school / bedtime / focus window starts: the picked apps lock,
           and the shield says which lock and till when */
        if let kind = RiloTokens.blockKind(activity) {
            /* a focus block's window only counts on its own day */
            guard RiloTokens.blockIsToday(activity) else { return }
            lockWindow(kind, until: RiloTokens.blockUntil(activity))
            return
        }
        guard activity == .riloDaily else { return }
        /* only on a real new day: the app re-registers this schedule mid-day
           (when its Shortcuts apps change) and that can start it again */
        guard RiloShared.rules.dateKey != RiloShared.todayKey() else { return }
        /* fresh day: no session carries over midnight, nobody stays kicked out */
        if let s = RiloShared.session { endSession(s, timeUp: false) }
        RiloShared.kicked = []
        /* yesterday's habit bonus minutes expire: lock at the plan's base */
        RiloShared.dailyLockAt = RiloShared.dailyBaseLimit
        var rules = RiloShared.rules
        rules.dateKey = RiloShared.todayKey()
        /* fresh opens even if Rilo isn't opened today: out-of-opens locks
           lift, and apps whose check-in is the Shortcuts automation drop
           their shield again (the app redoes all of this when it opens) */
        for (k, var a) in rules.apps {
            if a.lockKind == "dailylimit" {
                /* the daily limit starts over */
                a.lockKind = nil
                a.shielded = RiloShared.baseShielded(a, rules)
            } else if a.lockKind == "noopens" || a.lockKind == "halfstranded" {
                a.lockKind = nil
                if let fresh = a.opensPerDay { a.opensLeft = fresh }
            } else if a.lockKind == nil || Self.WINDOW_RANK[a.lockKind ?? ""] != nil, let fresh = a.opensPerDay {
                /* (an app under bedtime gets its fresh opens too, for 7am) */
                a.opensLeft = fresh
            }
            rules.apps[k] = a
        }
        /* yesterday's habit bonus opens expire at midnight (RILO_RULES §9) */
        rules.bonusOpensLeft = nil
        RiloShared.rules = rules
        reshield()
        /* habits first: every blocked app starts the day locked again,
           till today's habits are done */
        var w = RiloShared.habitWatch
        if w.on && !w.ids.isEmpty {
            w.date = RiloShared.todayKey()
            w.done = []
            RiloShared.habitWatch = w
            lockAll("habits")
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        /* the window's over, its locks lift (not at 11:59pm in the middle
           of a bedtime that crosses midnight: its morning part follows) */
        if let kind = RiloTokens.blockKind(activity) {
            guard !RiloTokens.blockContinues(activity) else { return }
            unlockWindow(kind)
            return
        }
        /* the session's window closed before its minutes ran out: they left */
        guard activity == .riloSession, let s = RiloShared.session else { return }
        /* only if it's THIS session's window (not one the app just replaced) */
        let endsAt = s.startedAt + RiloShared.windowMinutes(for: s.minutes) * 60_000
        if RiloShared.nowMs >= endsAt - 30_000 { endSession(s, timeUp: false) }
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        /* the Shortcuts safety net: an app whose check-in is the automation
           got 2 minutes of use today with no Rilo session behind it. The
           automation is gone (or off), so put its shield back. */
        /* the daily-limit rule: the picked apps' total ran out */
        /* the daily-limit rule: 15-minute progress, and the limit itself.
           The limit only locks if it's the limit Rilo is set to right now
           (a stale event from an older, lower limit is ignored). */
        if activity == .riloDaily, let mins = RiloTokens.dailyUsedMins(event) {
            RiloShared.noteDailyUsed(mins)
            return
        }
        /* the daily limit: the plan's BLOCKED apps together (never the
           whole phone), a mark every 5 minutes, and the limit itself (only
           if it's the limit Rilo is set to right now; a stale event from an
           older, lower one is ignored) */
        if activity == .riloDaily, let mins = RiloTokens.totalUsedMins(event) {
            RiloShared.noteTotalUsed(mins)
            /* the 5-minute marks also lock at today's lock point (the base
               after midnight, even if iOS still has yesterday's bonus limit) */
            let at = RiloShared.dailyLockAt
            if at > 0 && mins >= at {
                RiloShared.noteTotalLimitHit(at)
                lockAll("dailylimit")
            }
            return
        }
        if activity == .riloDaily, let limit = RiloTokens.totalLimitMins(event) {
            guard limit > 0, limit == RiloShared.dailyArmedLimit else { return }
            RiloShared.noteTotalLimitHit(limit)
            lockAll("dailylimit")
            return
        }
        /* habits first: a habit's minutes reached in its app → done; the
           last one unlocks the day (Rilo gives the reward when it opens) */
        if activity == .riloHabits, let id = RiloTokens.habitEvent(event) {
            if RiloShared.noteHabitDoneByApp(id) { unlockAll("habits") }
            return
        }
        guard activity == .riloSession, let (kind, key) = RiloTokens.sessionEvent(event) else { return }
        if kind == "half" {
            if var s = RiloShared.session, s.app == key {
                s.halfReached = true
                RiloShared.session = s
            }
            return
        }
        /* time's up: shield it again, whatever else is or isn't saved */
        relock(key)
    }

    /// The open on `key` is over by its time: the shield goes back up on
    /// top of the app right away (first, before anything that could fail),
    /// then the session is charged and the timer taken down.
    private func relock(_ key: String) {
        if RiloShared.rules.apps[key]?.mode != "always" { RiloShared.kicked.insert(key) }
        RiloShared.pendingRelock = nil
        if let s = RiloShared.session, s.app == key {
            endSession(s, timeUp: true)
        } else {
            reshield()
            /* another app's open is running now (an old event for this one):
               its timer and its monitoring stay */
            if RiloShared.session != nil { return }
            RiloLiveActivity.endAllAndWait()
        }
        DeviceActivityCenter().stopMonitoring([.riloSession, .riloRelock])
    }

    /// Shield it again and tell the app what to charge. Opens are charged in
    /// halves by the app (Limits.opensSpent), so all this needs is a fair
    /// guess at the minutes: all of them, past half, or under half.
    private func endSession(_ s: SharedSession, timeUp: Bool) {
        let minutes: Double
        if timeUp { minutes = s.minutes }
        else if s.halfReached { minutes = s.minutes / 2 + 1 }
        else { minutes = min(1, s.minutes / 2) }

        RiloShared.session = nil
        /* shield it now, first: that's the only way to get them out of the
           app (the app lifts it again when they check in) */
        if s.kind != "always" { RiloShared.kicked.insert(s.app) }
        reshield()
        RiloShared.addUsage(app: s.app, minutes: minutes)
        RiloShared.post(SharedEvent(kind: "sessionEnded", app: s.app, minutes: minutes, at: RiloShared.nowMs))
        /* the Live Activity's timer goes stale on its own at the end time;
           take it down now too */
        RiloLiveActivity.endAllAndWait()
    }

    /// every picked app (but always-allowed) locks for `kind`
    private func lockAll(_ kind: String) {
        var rules = RiloShared.rules
        /* the daily limit hit during bedtime / school / focus: the window
           keeps showing, and the limit comes back when it ends */
        let today = RiloShared.todayKey()
        let d = AppGroup.defaults
        var under = d.string(forKey: Self.UNDER_DATE) == today
            ? (d.dictionary(forKey: Self.UNDER) as? [String: String] ?? [:]) : [:]
        for (k, var a) in rules.apps where a.mode != "always" {
            a.shielded = true
            if a.lockKind == nil { a.lockKind = kind }
            else if kind != "habits", Self.WINDOW_RANK[a.lockKind ?? ""] != nil { under[k] = kind }
            rules.apps[k] = a
        }
        d.set(under, forKey: Self.UNDER)
        d.set(today, forKey: Self.UNDER_DATE)
        RiloShared.rules = rules
        reshield()
    }

    // MARK: bedtime / school / focus windows

    /// bedtime beats school beats focus (Addons.lockReason's order)
    static let WINDOW_RANK = ["focus": 1, "school": 2, "bedtime": 3]
    /// what each app was locked for before a window took over (the daily
    /// limit, no opens left), and the day that was, so the window's end
    /// gives that lock back instead of wiping it
    private static let UNDER = "rilo.blockUnder"
    private static let UNDER_DATE = "rilo.blockUnderDate"

    /// a window starts: every picked app (but always-allowed and fully
    /// blocked) locks for it, over a habits / daily-limit / no-opens lock
    /// (which comes back when the window ends), and the shield says
    /// "<kind>. locked till <until>"
    private func lockWindow(_ kind: String, until: String?) {
        let rank = Self.WINDOW_RANK[kind] ?? 0
        var rules = RiloShared.rules
        let today = RiloShared.todayKey()
        let d = AppGroup.defaults
        var under = d.string(forKey: Self.UNDER_DATE) == today
            ? (d.dictionary(forKey: Self.UNDER) as? [String: String] ?? [:]) : [:]
        for (k, var a) in rules.apps where a.mode != "always" {
            a.shielded = true
            let was = a.lockKind ?? ""
            if was == "blocked" || (Self.WINDOW_RANK[was] ?? 0) > rank { rules.apps[k] = a; continue }
            if Self.WINDOW_RANK[was] == nil && !was.isEmpty && was != "habits" { under[k] = was }
            a.lockKind = kind
            rules.apps[k] = a
        }
        /* (no end time known: the app's lock kind still says which lock) */
        if let until, (Self.WINDOW_RANK[rules.scheduleKind ?? ""] ?? 0) <= rank {
            rules.scheduleKind = kind
            rules.scheduleUntil = until
        }
        d.set(under, forKey: Self.UNDER)
        d.set(today, forKey: Self.UNDER_DATE)
        RiloShared.rules = rules
        reshield()
        refreshWidget(lock: rules.scheduleKind ?? kind)
    }

    /// The home-screen widget says the lock (or that it's over) even with
    /// Rilo closed; Rilo redoes the full line next time it opens.
    private func refreshWidget(lock kind: String?) {
        guard var w = RiloShared.widget else { return }
        switch kind {
        case "bedtime": w.mood = "sleepy"; w.note = "bedtime lock is on. get some sleep."; w.word = "bedtime lock"
        case "school": w.mood = "coach"; w.note = "school lock is on. focus up."; w.word = "school lock"
        case "focus": w.mood = "coach"; w.note = "focus lock is on. you got this."; w.word = "focus lock"
        default:
            /* only undo a lock line this monitor put up */
            guard ["bedtime lock", "school lock", "focus lock"].contains(w.word ?? "") else { return }
            w.mood = "coach"; w.note = "the lock is off. open rilo to see where you're at."; w.word = "lock's off"
        }
        w.updatedAt = RiloShared.nowMs
        RiloShared.widget = w
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// a window ends: its locks lift, and each app gets back what still
    /// holds today (habits not done, the daily limit hit, no opens left)
    private func unlockWindow(_ kind: String) {
        var rules = RiloShared.rules
        let today = RiloShared.todayKey()
        let d = AppGroup.defaults
        var under = d.string(forKey: Self.UNDER_DATE) == today
            ? (d.dictionary(forKey: Self.UNDER) as? [String: String] ?? [:]) : [:]
        let w = RiloShared.habitWatch
        let habitsLeft = w.on && !w.ids.isEmpty && !Set(w.ids).isSubset(of: Set(w.done))
        for (k, var a) in rules.apps where a.lockKind == kind {
            if habitsLeft && a.mode != "always" {
                a.lockKind = "habits"
                a.shielded = true
            } else if let back = under[k] ?? a.underKind {
                a.lockKind = back
                a.shielded = true
            } else {
                a.lockKind = nil
                a.shielded = RiloShared.baseShielded(a, rules)
            }
            under[k] = nil
            rules.apps[k] = a
        }
        if rules.scheduleKind == kind {
            rules.scheduleKind = nil
            rules.scheduleUntil = nil
        }
        d.set(under, forKey: Self.UNDER)
        RiloShared.rules = rules
        reshield()
        refreshWidget(lock: rules.scheduleKind)
    }

    /// the `kind` locks lift; each app goes back to its rule's usual shield
    private func unlockAll(_ kind: String) {
        var rules = RiloShared.rules
        /* habits still not done today: the apps stay locked for habits
           (so the shield says "habits first", not "tap to unlock") */
        let w = RiloShared.habitWatch
        let habitsLeft = kind != "habits" && w.on && !w.ids.isEmpty && !Set(w.ids).isSubset(of: Set(w.done))
        for (k, var a) in rules.apps where a.lockKind == kind {
            if habitsLeft && a.mode != "always" {
                a.lockKind = "habits"
                a.shielded = true
            } else {
                a.lockKind = nil
                a.shielded = RiloShared.baseShielded(a, rules)
            }
            rules.apps[k] = a
        }
        RiloShared.rules = rules
        reshield()
    }

    private func reshield() {
        RiloTokens.applyShields(rules: RiloShared.rules, session: RiloShared.session, store: store)
    }
}

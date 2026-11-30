import Foundation
import os

/// The one check-in, however they got there (real Screen Time):
///   the shield             "rilo locked tiktok" → they open Rilo within 10
///                          minutes → here (openFromRecentShield)
///   Shortcuts automation   optional "extra strict setup"
///                          (RiloCheckInIntent → CheckInRouter → here)
///   Rilo's own app list    tapping an app on Home
/// All of them land on CheckInView for that app ("unlock tiktok?"), once.
/// The open is counted only when they really open it.
nonisolated enum UnlockStep: String, Sendable { case unlock, instead, reason, breathe, open }

/// What the unlock flow did, step by step: to Xcode's console (Logger,
/// category "unlock") and the last 60 lines on the phone, readable in
/// You ▸ advanced ▸ unlock log. Each step's screen also logs when it's
/// really on screen ("shown …"), so a step that ran without being seen
/// shows up as a gap.
nonisolated enum UnlockLog {
    private static let KEY = "rilo.unlockLog"
    private static let logger = Logger(subsystem: "com.ethandunn.Rilo", category: "unlock")

    static func add(_ line: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        let stamped = "\(f.string(from: Date())) \(line)"
        logger.notice("\(stamped, privacy: .public)")
        var list = UserDefaults.standard.stringArray(forKey: KEY) ?? []
        list.append(stamped)
        UserDefaults.standard.set(Array(list.suffix(60)), forKey: KEY)
    }

    static var lines: [String] { UserDefaults.standard.stringArray(forKey: KEY) ?? [] }

    static func clear() { UserDefaults.standard.removeObject(forKey: KEY) }
}

extension AppState {
    /// two routes firing for the same app inside this window are one check-in
    static let CHECKIN_DEDUPE_MS: Double = 20_000
    /// "never mind" / "ok, i'll do that" are wins, but not ones to farm:
    /// xp for the first few a day
    static let NEVER_MIND_XP = 10
    static let NEVER_MIND_XP_PER_DAY = 3
    /// the breathing wait before each open of an app today: 1st, 2nd, 3rd, 4th+

    /// Open the check-in for `app` (a token key).
    func checkIn(_ app: String, via: String) {
        guard onboarded, tracked.contains(app) else {
            track("checkin", "ignored \(via): \(onboarded ? "not a picked app" : "still onboarding")")
            return
        }
        let now = JS.nowMs
        if let last = lastCheckIn, last.app == app, now - last.at < Self.CHECKIN_DEDUPE_MS,
           screen == .checkin || screen == .whyopen {
            return
        }
        /* a session already running on it: back to its screen */
        if screen == .appopen && session.app == app { return }
        lastCheckIn = (app, now)
        /* the unlock flow's own app (session.app belongs to a running open) */
        unlockApp = app
        /* every check-in starts at the top of the flow */
        setUnlockStep(.unlock, "checkIn via \(via)")
        unlockReason = nil
        unlockIsPass = false
        /* the shield opened Rilo a moment ago: iOS shows "◀ <app>" */
        unlockFromApp = via == "shield" && JS.nowMs - RiloShared.directOpenAt < 10_000
        banner = false
        track("checkin", "via \(via)")
        /* straight there: no slide to wait out (a slide in progress would
           otherwise drop the move) */
        jump(to: .checkin)
    }

    /// Rilo came to the front: if a shield showed in the last 10 minutes,
    /// straight to "unlock <app>?" (the shield saved it in the App Group)
    @discardableResult
    func openFromRecentShield() -> Bool {
        guard let app = RiloShared.takeRecentShieldHit() else { return false }
        UnlockLog.add("opened from the shield")
        checkIn(app, via: "shield")
        return true
    }

    /// the shield's notification, tapped: that app's unlock screen (and the
    /// saved hit is used up, so it isn't opened twice)
    func unlockFromNotification(_ app: String) {
        _ = RiloShared.takeRecentShieldHit()
        checkIn(app, via: "notification")
    }

    /// opens of `app` they've really taken today
    func opensTakenToday(_ app: String) -> Int {
        opens.date == dateKey ? (opens.counts[app] ?? 0) : 0
    }

    /// The breathing before an open: always 5 seconds (15 in strict mode).
    func checkInWait(_ app: String) -> Int {
        strict.on ? Limits.WAIT_STRICT : Limits.WAIT_NORMAL
    }

    /// Rilo's face during the wait: coach, then let down, then angry
    static func breatheMood(_ wait: Int) -> String {
        wait <= 10 ? "coach" : wait < 45 ? "letdown" : "angry"
    }

    /// The one place the step changes, logged (UnlockLog) with why.
    func setUnlockStep(_ next: UnlockStep, _ why: String) {
        UnlockLog.add("\(unlockStep.rawValue) → \(next.rawValue) (\(why))")
        unlockStep = next
        unlockStepAt = JS.nowMs
    }

    // MARK: the unlock flow, one step at a time
    // unlock → instead → reason → breathe → open. Each step only moves on
    // from the one before it, so nothing can be skipped.

    /// "unlock": Rilo's one thing to do instead first
    func unlockTapped() {
        guard unlockStep == .unlock else { UnlockLog.add("unlock tap ignored on \(unlockStep)"); return }
        /* a locked app (no opens, daily limit, block time) only has the pass */
        let lock = lockOf(unlockApp)
        guard (!lock.locked || borrowedHalfLeft(unlockApp)) && settingOf(unlockApp).mode != .blocked else {
            UnlockLog.add("unlock tap ignored: locked (\(lock.kind ?? "blocked"))")
            return
        }
        setUnlockStep(.instead, "unlock tapped")
    }

    /// the breathing before any emergency pass (both modes)
    static let PASS_BREATHE = 15

    /// Rilo gets madder with each pass today (0 = the first one)
    /// (at bedtime "go outside" makes no sense at midnight: go to sleep)
    static func passMood(_ usedToday: Int, bedtime: Bool = false, habits: Bool = false) -> (mood: String, line: String, shake: Bool) {
        /* habits first: the pass skips their habits, so that's what he says */
        if habits {
            switch usedToday {
            case 0: return ("letdown", "bro. habits first!", false)
            case 1: return ("angry", "again?? do your habits!!!", false)
            default: return ("angry", "DO YOUR HABITS!!!", true)
            }
        }
        let go = bedtime ? "go to sleep" : "go outside"
        switch usedToday {
        case 0: return ("letdown", "bro. \(go)!", false)
        case 1: return ("angry", "again?? we talked about this. \(go)!!!", false)
        default: return ("angry", "\(go.uppercased())!!!", true)
        }
    }

    /// strict mode: ½ an open off tomorrow instead of the pass, then on
    /// through the normal unlock (reason → breathing)
    func borrowTapped() {
        guard unlockStep == .unlock, borrowableFor(unlockApp) else { UnlockLog.add("borrow tap ignored"); return }
        borrowFromTomorrow(unlockApp, why: nil, thenCheckIn: false)
        setUnlockStep(.reason, "borrowed ½ open")
    }

    /// A locked app's "use an emergency pass": what for (optional), then 30
    /// seconds of breathing, then half an open.
    func passTapped() {
        guard unlockStep == .unlock else { UnlockLog.add("pass tap ignored on \(unlockStep)"); return }
        let lock = lockOf(unlockApp)
        guard lock.passable, passesLeft > 0 else { UnlockLog.add("pass tap: none left"); return }
        unlockIsPass = true
        if lock.kind == "habits" {
            /* skipping their habits: no reason, straight to 15s of breathing,
               then the short pass session. Logged for the night check-in. */
            logHabitSkip()
            unlockReason = CheckinReason(id: "custom", label: "skipped habits", sub: "")
            breatheWait = Self.PASS_BREATHE
            breatheStartedAt = JS.nowMs
            setUnlockStep(.breathe, "skipped habits, wait \(breatheWait)s")
            return
        }
        setUnlockStep(.reason, "emergency pass")
    }

    /// "i still need it": what for
    func insteadStillNeed() {
        guard unlockStep == .instead else { UnlockLog.add("still-need tap ignored on \(unlockStep)"); return }
        setUnlockStep(.reason, "i still need it")
    }

    /// a reason: the breathing, as long as today's opens of this app say
    func unlockReasonPicked(_ r: CheckinReason) {
        guard unlockStep == .reason else { UnlockLog.add("reason tap ignored on \(unlockStep)"); return }
        unlockReason = r
        breatheWait = unlockIsPass ? Self.PASS_BREATHE : checkInWait(unlockApp)
        breatheStartedAt = JS.nowMs
        track("checkin", "\(r.label) · wait \(breatheWait)s")
        setUnlockStep(.breathe, "reason \(r.id), wait \(breatheWait)s")
    }

    /// the breathing ran its whole length (checked against the clock)
    func breatheFinished(now: Double = JS.nowMs) {
        guard unlockStep == .breathe,
              now - breatheStartedAt >= Double(breatheWait) * 1000 - 50 else {
            UnlockLog.add("breathe finish ignored on \(unlockStep) after \(Int(now - breatheStartedAt))ms of \(breatheWait)s")
            return
        }
        setUnlockStep(.open, "breathed \(breatheWait)s")
        /* done: unlock it and start the timer now */
        let app = unlockApp
        guard checkInOpen(app) else { jump(to: .checkin); return }
        /* straight INTO the app when Rilo knows its URL scheme (no
           canOpenURL: that needs every scheme listed in Info.plist; open()'s
           own result says if it worked). Rilo goes home underneath either
           way; if it didn't open: "you're all set for <app>. go open it 👋" */
        holdSessionScreen = true
        jump(to: .home)
        holdSessionScreen = false
        if AppLaunch.urls(for: app).isEmpty {
            UnlockLog.add("no url for \(app): home + banner")
            showOpenBanner(app)
        } else {
            AppLaunch.open(app) { [weak self] ok in
                UnlockLog.add(ok ? "opened the app" : "couldn't open the app: home + banner")
                if !ok { self?.showOpenBanner(app) }
            }
        }
    }

    /// Home's "you're all set for instagram. go open it 👋" (a few seconds)
    func showOpenBanner(_ app: String) {
        openBanner = app
        let shownAt = JS.nowMs
        openBannerAt = shownAt
        if Toast.stays { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Toast.SECONDS + 0.5))
            if self?.openBannerAt == shownAt { self?.openBanner = nil }
        }
    }

    /// they left during the breathing: it starts over, from home
    func breatheCancelled() {
        guard unlockStep == .breathe else { return }
        track("checkin", "left during the breathing")
        setUnlockStep(.unlock, "left during the breathing")
        go(.home, dir: .back)
    }

    /// The end of the unlock flow, right when the breathing is done: one
    /// open (the app's minutes, or 5 for "5 more"; or the emergency pass),
    /// the shield comes off and the timer starts. Rilo stays on "you're
    /// in" (no jump to the timer screen); they switch back to the app.
    @discardableResult
    func checkInOpen(_ app: String) -> Bool {
        guard unlockStep == .open, let reason = unlockReason else {
            UnlockLog.add("open tap ignored on \(unlockStep)")
            return false
        }
        /* the time ran out during the breathing (the pool, the opens, a
           window started): no open spent, back to the locked screen */
        let borrowedHalf = borrowedHalfLeft(app)
        if !unlockIsPass && ((lockOf(app).locked && !borrowedHalf) || planOpenMinutes(app) <= 0
                             || (settingOf(app).mode == .limited && availOf(app) <= 0)) {
            UnlockLog.add("ran out during the breathing: back to locked")
            setUnlockStep(.unlock, "nothing left to open")
            unlockReason = nil
            return false
        }
        /* another app's open still running (instagram, while youtube is being
           unlocked): relock and charge it first, so it's never silently
           replaced (uncharged, unshielded). The SAME app too: unlocking it
           again mid-session used to start a fresh one for free (no open
           spent, the pool given back) */
        if let running = runningSession(), let other = running.app {
            let used = max(0, min(running.cap, (JS.nowMs - running.startedAt) / 60_000))
            finishSession(other, minutesUsed: used, goHome: false)
        }
        let minutes: Double
        holdSessionScreen = true
        defer { holdSessionScreen = false }
        if unlockIsPass {
            /* the pass: half an open, no opens spent, costs xp */
            minutes = passMinutes(app)
            spendEmergencyPass(app, why: reason.label)
        } else {
            /* a full open, or half when only half is left (borrowed) */
            let full = planOpenMinutes(app)
            minutes = borrowedHalf ? Limits.halfOf(settingOf(app).minutes)
                : max(0, min(full, lockOf(app).cap ?? full))
            countOpen(app)
            startCheckedIn(app, CheckinPick(reason: reason.id, why: reason.label, mins: minutes, length: "full", cost: 1))
        }
        openMinutes = Int(minutes)
        UnlockLog.add("unlocked \(Int(minutes)) min\(unlockIsPass ? " (pass)" : ""), timer started")
        unlockReason = nil
        unlockIsPass = false
        return true
    }

    /// minutes this open got ("you've got 10 min")
    func unlockMinutes(_ app: String) -> Int {
        if unlockStep == .open && openMinutes > 0 { return openMinutes }
        if unlockIsPass { return Int(passMinutes(app)) }
        return Int(planOpenMinutes(app))
    }

    /// the emergency pass from the out-of-opens check-in
    func checkInPass(_ app: String) {
        countOpen(app)
        spendEmergencyPass(app, why: "from the check-in")
    }

    /// "ok, i'll do that": the app stays locked, small xp
    func checkInDidInstead(_ app: String, task: String) {
        saidNo()
        neverMindWin()
        track("checkin", "doing instead: \(task)")
        go(.home, dir: .back)
    }

    /// "never mind": that's a win
    func checkInNeverMind(_ app: String, win: Bool = true) {
        /* out of opens there was nothing to say no to: no win, no "time saved" */
        if win { interceptReason("never mind"); neverMindWin() }
        track("checkin", "never mind")
        go(.home, dir: .back)
    }

    /// xp for not opening it, the first few times a day (check-in or shield)
    func neverMindWin() { winXp(Self.NEVER_MIND_XP) }

    /// xp for saying no (never mind, "i'm going", "put it down"…): the
    /// first few a day only, all of them together, so it can't be farmed
    func winXp(_ amount: Int) {
        let d = UserDefaults.standard
        let today = winsToday
        if today < Self.NEVER_MIND_XP_PER_DAY { awardXp(amount) }
        d.set(dateKey, forKey: "rilo.neverMind.date")
        d.set(today + 1, forKey: "rilo.neverMind.count")
    }

    var winsToday: Int {
        let d = UserDefaults.standard
        return d.string(forKey: "rilo.neverMind.date") == dateKey ? d.integer(forKey: "rilo.neverMind.count") : 0
    }
    /// saying no still pays xp today
    var winXpLeft: Bool { winsToday < Self.NEVER_MIND_XP_PER_DAY }
}


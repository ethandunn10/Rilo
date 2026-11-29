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
    static let BREATHE_WAITS = [Limits.WAIT_NORMAL, 15, 30, 60]

    /// Open the check-in for `app` (a token key).
    func checkIn(_ app: String, via: String) {
        guard onboarded, tracked.contains(app) else {
            track("checkin", "ignored \(via): \(onboarded ? "not a picked app" : "still onboarding")")
            return
        }
        let now = JS.nowMs
        if let last = lastCheckIn, last.app == app, now - last.at < Self.CHECKIN_DEDUPE_MS,
           screen == .checkin || screen == .whyopen || screen == .appopen {
            return
        }
        /* a session already running on it: back to its screen */
        if screen == .appopen && session.app == app { return }
        lastCheckIn = (app, now)
        session.app = app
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

    /// The breathing wait before this open: 5s, 15s, 30s, then 60s, by how
    /// many opens of this app they've taken today. Strict mode adds 10s.
    func checkInWait(_ app: String) -> Int {
        let base = Self.BREATHE_WAITS[min(opensTakenToday(app), Self.BREATHE_WAITS.count - 1)]
        return base + (strict.on ? Limits.WAIT_STRICT - Limits.WAIT_NORMAL : 0)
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
        let lock = lockOf(currentApp)
        guard !lock.locked && settingOf(currentApp).mode != .blocked else {
            UnlockLog.add("unlock tap ignored: locked (\(lock.kind ?? "blocked"))")
            return
        }
        setUnlockStep(.instead, "unlock tapped")
    }

    /// the breathing before the emergency pass: always a full minute
    static let PASS_BREATHE = 60

    /// A locked app's "use my emergency pass": what for, then a minute of
    /// breathing, then the pass. Only while there's one left today.
    func passTapped() {
        guard unlockStep == .unlock else { UnlockLog.add("pass tap ignored on \(unlockStep)"); return }
        let lock = lockOf(currentApp)
        guard lock.passable, passesLeft > 0 else { UnlockLog.add("pass tap: none left"); return }
        unlockIsPass = true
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
        breatheWait = unlockIsPass ? Self.PASS_BREATHE : checkInWait(currentApp)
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
        /* done: unlock it and start the timer now ("you're in") */
        checkInOpen(currentApp)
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
    func checkInOpen(_ app: String) {
        guard unlockStep == .open, let reason = unlockReason else {
            UnlockLog.add("open tap ignored on \(unlockStep)")
            return
        }
        let minutes: Double
        holdSessionScreen = true
        defer { holdSessionScreen = false }
        if unlockIsPass {
            /* the pass: PASS_MINUTES, no opens spent, costs xp */
            minutes = Limits.PASS_MINUTES
            spendEmergencyPass(app, why: reason.label)
        } else {
            let full = Double(settingOf(app).minutes)
            minutes = reason.id == "5more" ? min(5, full) : full
            countOpen(app)
            startCheckedIn(app, CheckinPick(reason: reason.id, why: reason.label, mins: minutes, length: "full", cost: 1))
        }
        openMinutes = Int(minutes)
        UnlockLog.add("unlocked \(Int(minutes)) min\(unlockIsPass ? " (pass)" : ""), timer started")
        unlockReason = nil
        unlockIsPass = false
    }

    /// minutes this open got ("you've got 10 min")
    func unlockMinutes(_ app: String) -> Int {
        if unlockStep == .open && openMinutes > 0 { return openMinutes }
        if unlockIsPass { return Int(Limits.PASS_MINUTES) }
        let full = settingOf(app).minutes
        return unlockReason?.id == "5more" ? min(5, full) : full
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
    func neverMindWin() {
        let d = UserDefaults.standard
        let today = d.string(forKey: "rilo.neverMind.date") == dateKey ? d.integer(forKey: "rilo.neverMind.count") : 0
        if today < Self.NEVER_MIND_XP_PER_DAY { awardXp(Self.NEVER_MIND_XP) }
        d.set(dateKey, forKey: "rilo.neverMind.date")
        d.set(today + 1, forKey: "rilo.neverMind.count")
    }

    /// The Shortcuts check-in, once Rilo is in front. `name` is the app the
    /// automation was made for ("instagram").
    func checkInFromShortcut(_ name: String) {
        guard let key = AppMatch.key(for: name, among: tracked) else {
            track("checkin", "shortcut for \(name): no matching app")
            return
        }
        Automation.markSeen(key)
        /* the setup step's "test it": show the tick, not a check-in */
        if !onboarded || screen == .automation {
            syncScreenTime(force: true)
            return
        }
        syncScreenTime(force: true)
        checkIn(key, via: "shortcut")
    }
}

/// Which apps the user's Shortcuts automation is doing the check-in for.
/// Rilo can't see the Shortcuts app, so an app counts as set up the first
/// time its check-in actually runs (the setup step's "test it"). Saved in
/// the App Group on the phone.
nonisolated enum Automation {
    private static let KEY = "rilo.automationSeen"

    static var seen: [String: Double] {
        get { (AppGroup.defaults.dictionary(forKey: KEY) as? [String: Double]) ?? [:] }
        set { AppGroup.defaults.set(newValue, forKey: KEY) }
    }

    static func isOn(_ key: String) -> Bool { seen[key] != nil }

    static func markSeen(_ key: String) {
        var s = seen
        s[key] = Date().timeIntervalSince1970 * 1000
        seen = s
    }

    /// "use the shield instead" (or the automation was deleted)
    static func turnOff(_ key: String) {
        var s = seen
        s.removeValue(forKey: key)
        seen = s
    }

    /// For the Shortcuts check-in, before Rilo comes to the front: should it
    /// open at all? No while that app's session is running (they're going
    /// back in) and no while its shield is up (the shield is already the
    /// check-in; both must never show at once).
    static func shouldOpenRilo(forName name: String) -> Bool {
        let keys = Array(RiloShared.rules.apps.keys)
        guard let key = AppMatch.key(for: name, among: keys) else { return true }
        if let s = RiloShared.session, s.app == key,
           RiloShared.nowMs - s.startedAt < RiloShared.windowMinutes(for: s.minutes) * 60_000 { return false }
        if RiloShared.kicked.contains(key) { return false }
        if let rule = RiloShared.rules.apps[key], rule.shielded { return false }
        return true
    }
}

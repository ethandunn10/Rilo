import Foundation

/// Opening apps, sessions, the emergency pass, borrowing, XP and Creator
/// Mode (App.jsx). Opens are charged when a session ENDS, because the cost
/// depends on how long it actually ran, and reopening inside two minutes
/// carries the same session on.
extension AppState {
    /// how much time saying no is worth
    static let SAID_NO_MINUTES: Double = 15
    /// what going around a limit costs, and what leaving on time is worth
    static let PASS_XP = 20
    static let ON_TIME_XP = 5
    /// breaking their own word: a minute of xp per minute over, capped
    static let OVER_XP_CAP: Double = 30

    /// Start (or carry on) a session on a Limited app. `wanted` is the
    /// length they asked for; the real cap is what their opens buy.
    func startOpenSession(_ appName: String, wanted: Double?) {
        let setting = settingOf(appName)

        /* a carried session that has already spent its whole open is over */
        var carry = continuationFor(appName)
        if let c = carry {
            let roomInCarry = Limits.sessionCapMins(avail: availOf(appName) + c.charged,
                                                    minutes: setting.minutes, strictOn: strict.on) - c.mins
            if roomInCarry <= 0 { carry = nil }
        }
        let carried = carry?.mins ?? 0
        let charged = carry?.charged ?? 0

        /* a plan app with no opens to count: daily limit → a "daily"
           session that runs down the shared pool; block time (outside the
           windows) → 15 min */
        if setting.mode == .free || onPool(appName) {
            let len = planOpenMinutes(appName)
            if len <= 0 {
                track("session", "\(appName): daily limit used up")
                checkIn(appName, via: "used up")
                return
            }
            let mins = max(1, min(wanted ?? len, len))
            let daily = onPool(appName)
            beginAppSession(Session(app: appName, cap: mins, carried: 0, charged: 0, kind: daily ? "daily" : "free",
                                    minutes: setting.minutes))
            return
        }

        let avail = availOf(appName) + charged
        /* strict mode's borrowed ½ open is half the minutes (strict opens
           are otherwise whole ones, so ½ left would be 0 min) */
        let full = borrowedHalfLeft(appName) ? Limits.halfOf(setting.minutes)
            : Limits.sessionCapMins(avail: avail, minutes: setting.minutes, strictOn: strict.on)
        /* one session never runs past one whole open */
        let cap = min(wanted ?? full, full) - carried

        if cap <= 0 {
            track("session", "\(appName): no opens left")
            checkIn(appName, via: "used up")
            return
        }
        beginAppSession(Session(app: appName, cap: cap, carried: carried, charged: charged, kind: "open", minutes: setting.minutes))
    }

    /// They said why and which length they wanted. Rilo keeps both.
    func startCheckedIn(_ appName: String, _ pick: CheckinPick) {
        let entry = Checkin(app: appName, reason: pick.reason, why: pick.why, promised: pick.mins,
                            length: pick.length, cost: pick.cost, at: JS.nowMs, date: dateKey)
        promise = entry
        checkins = (checkins + [entry]).suffixJS(60)
        track("checkin", "\(pick.length) · \(pick.reason == "custom" ? "custom: \(pick.why)" : pick.reason)")
        startOpenSession(appName, wanted: pick.mins)
    }

    /// the emergency pass: HALF an open (half the per-open minutes), no
    /// opens spent, costs xp. Leaving early gives nothing back.
    func spendEmergencyPass(_ appName: String, why: String?) {
        if passesLeft <= 0 { return }
        day.passes += 1
        awardXp(-Self.PASS_XP)
        track("pass", "\((why?.isEmpty == false) ? why! : "no reason given") · -\(Self.PASS_XP) xp")
        beginAppSession(Session(app: appName, cap: passMinutes(appName), carried: 0, charged: 0, kind: "pass",
                                minutes: settingOf(appName).minutes))
    }

    /// borrow half an open off tomorrow
    func borrowFromTomorrow(_ appName: String, why: String? = nil, thenCheckIn: Bool = true) {
        if !borrowableFor(appName) { return }
        day.borrowed = BorrowedToday(app: appName)
        borrow = BorrowIOU(date: Storage.tomorrow(), app: appName)
        track("borrow", "\(appName): ½ open off tomorrow · \((why?.isEmpty == false) ? why! : "no reason given")")
        /* the half open is theirs now — straight to the check-in */
        if thenCheckIn { go(.whyopen) }
    }

    /// Strict mode, after borrowing ½ an open off tomorrow: only that half
    /// is left, and strict needs a whole open, so the app reads as locked
    /// ("halfstranded"). The borrowed half is still theirs to use, as half
    /// the minutes (it used to be eaten: borrow, breathe, then "locked").
    func borrowedHalfLeft(_ app: String) -> Bool {
        strict.on && day.borrowed?.app == app && lockOf(app).kind == "halfstranded"
    }

    /// `byRilo`: Rilo relocked it (starting a habit), not the user: no
    /// "on time" xp for that
    func finishSession(_ appName: String, minutesUsed: Double, goHome: Bool = true, byRilo: Bool = false) {
        /* real Screen Time can end one session two ways at once (Rilo's own
           clock and iOS's timer event): charge it once */
        if session.startedAt > 0 {
            if session.startedAt == finishedSessionAt { return }
            finishedSessionAt = session.startedAt
        }
        let used = max(0, minutesUsed)
        /* the shield goes back up */
        screenTimeService.endSession(app: appName, minutesUsed: used)
        let total = session.carried + used
        /* every xp change in here reads the xp from before it, like the
           web's handler (the last award wins) */
        let base = (xp: xp, level: level)
        let now = JS.nowMs

        if session.kind == "open" {
            let spend = Limits.opensSpent(mins: total, minutes: session.minutes, strictOn: strict.on)
            /* never charge more than was there: strict mode counts whole
               opens, but a borrowed ½ open is only ½ (and must not eat the
               habit bonus pool) */
            let delta = min(max(0, spend - session.charged), ownAvailOf(appName) + bonusOpensLeft)
            /* past this app's own opens: the rest comes out of the shared
               habit bonus pool (once, for every app) */
            let fromPool = min(bonusOpensLeft, max(0, delta - ownAvailOf(appName)))
            var d = day
            d.used[appName] = (d.used[appName] ?? 0) + used
            d.opensUsed[appName] = (d.opensUsed[appName] ?? 0) + delta
            if fromPool > 0 { d.bonusUsed[appName] = (d.bonusUsed[appName] ?? 0) + fromPool }
            d.lastSession = LastSession(app: appName, endedAt: now, mins: total, charged: spend)
            d.lastBlockedAt = now
            d.sinceBlocked = 0
            day = d
            track("session", "\(appName): \(JS.roundInt(total))m, cost \(JS.num(spend)) open\(spend == 1 ? "" : "s")")
        } else {
            /* a pass session spends no opens, and never becomes a continuation */
            var d = day
            d.used[appName] = (d.used[appName] ?? 0) + used
            d.lastSession = nil
            d.lastBlockedAt = now
            d.sinceBlocked = 0
            day = d
        }

        /* getting off when the timer is up pays xp */
        /* (not the daily pool: its "time" is all that's left today, so
           every daily session would be "on time" and it'd be free xp) */
        if session.kind == "open" && used <= session.cap + 0.5 && !byRilo {
            awardXp(Self.ON_TIME_XP, base: base)
        }

        /* relocked early: say what it really cost (½ an open), nothing else.
           The minutes left over are NOT kept: the next unlock is a new session */
        let unspent = max(0, session.cap - used)
        /* (the "minutes saved" stat on Progress still counts them) */
        /* (not on the daily limit: the unused minutes stay in the pool) */
        if unspent >= 1 && session.kind != "daily" { stats.savedMinutes += JS.round(unspent) }
        let cost = session.kind == "open" ? Limits.opensSpent(mins: total, minutes: session.minutes, strictOn: strict.on) : 0
        if session.kind == "open" && cost == 0.5 && unspent >= 0.5 {
            track("early", "\(appName): relocked early, ½ an open")
            savedNote = SavedNote(app: appName, mins: JS.roundInt(unspent), cost: 0.5)
        } else if session.kind == "daily" && unspent >= 1 {
            /* the pool: what they didn't use stays for later today */
            savedNote = SavedNote(app: appName, mins: JS.roundInt(unspent), cost: 0)
        } else {
            savedNote = nil
        }

        /* did they do what they said? */
        if let promise {
            let gone = JS.round(total)
            let over = session.kind == "open" && gone > promise.promised
            checkins = checkins.map { c in
                guard c.at == promise.at else { return c }
                var c = c; c.used = used; c.gone = gone; c.over = over
                return c
            }
            if over {
                let spill = Int(max(1, min(Self.OVER_XP_CAP, JS.round(gone - promise.promised))))
                awardXp(-spill, base: base)
                /* (the net change is a loss: no "+5 xp" toast left up) */
                XpToast.shared.clear()
                track("checkin", "over: said \(JS.num(promise.promised))m, took \(JS.num(gone))m · -\(spill) xp")
                savedNote = nil
                overNote = MockAI.overLine(reason: promise.reason, why: promise.why, promised: promise.promised,
                                           gone: gone, fmt: Plan.fmtMins, cost: spill)
            }
            self.promise = nil
        }

        if goHome { goToSoon(.home, dir: .back) }
    }

    /// "pretend you opened X": bump that app's real count for today
    func openApp(_ label: String) {
        /* real Screen Time: tapping an app in Rilo is a check-in from Rilo
           (the open is counted when they really open it) */
        if realScreenTime && settingOf(label).mode != .always { checkIn(label, via: "rilo"); return }
        countOpen(label)

        /* an always-allowed app has no shield and no pop-up — it just opens */
        if settingOf(label).mode == .always {
            beginAppSession(Session(app: label, cap: 15, carried: 0, charged: 0, kind: "always", minutes: 15))
            return
        }
        /* the demo draws its own shield; with real Screen Time iOS already
           showed one, so straight to Rilo's questions */
        go(screenTimeService.drawsShieldInApp ? .shield : .intercept)
    }

    /// today's count for an app, and it becomes the current app
    func countOpen(_ label: String) {
        let fresh = opens.date != dateKey
        var counts = fresh ? [:] : opens.counts
        counts[label] = (counts[label] ?? 0) + 1
        opens = OpenCounts(date: dateKey, counts: counts)
        session.app = label
    }

    /// The reason screens (bored / tired / a break / need it) ARE the reason,
    /// so they open the app rather than asking again.
    func startSession(_ wanted: Double?, reason: String = "something") {
        let setting = settingOf(currentApp)
        if setting.mode == .blocked { go(.intercept); return }
        if setting.mode != .limited && setting.mode != .free { openApp(currentApp); return }
        let mins = max(1, min(wanted ?? Double(setting.minutes), Double(setting.minutes)))
        startCheckedIn(currentApp, CheckinPick(reason: reason, why: "", mins: mins, length: "full", cost: 1))
    }

    /// "said no": counted every time; the minutes it's worth only for the
    /// first few a day (like the xp), so the "time back" can't be farmed
    func saidNo() {
        let key = "rilo.saidNoDay"
        let d = UserDefaults.standard
        let today = d.string(forKey: key + ".date") == dateKey ? d.integer(forKey: key) : 0
        d.set(dateKey, forKey: key + ".date"); d.set(today + 1, forKey: key)
        let mins = today < Self.NEVER_MIND_XP_PER_DAY ? Self.SAID_NO_MINUTES : 0
        stats = Stats(savedMinutes: stats.savedMinutes + mins, saidNo: stats.saidNo + 1)
    }

    /// XP never goes below 0, and a level once earned is never lost.
    /// Returns true if a Pro unlock is now waiting to be celebrated.
    @discardableResult
    func awardXp(_ amount: Int, base: (xp: Int, level: Int)? = nil) -> Bool {
        let fromXp = base?.xp ?? xp
        let fromLevel = base?.level ?? level
        let next = max(0, fromXp + amount)
        xp = next

        let earned = Levels.levelFor(next)
        /* "+10 xp" on screen every time xp really goes up (only what was added) */
        XpToast.shared.show(next - fromXp, from: fromLevel, to: max(fromLevel, earned))
        if earned <= fromLevel { return false }

        let unlocked = Levels.skinsUnlockedBetween(fromLevel, earned)
        level = earned
        track("levelup", "level \(earned)")

        /* past level 10 most levels don't unlock a skin */
        if unlocked.isEmpty { return false }
        /* with real gating on this is Pro-only */
        if !hasPro { return false }

        pendingSkin = unlocked[0].skin
        return true
    }

    // MARK: Creator Mode

    func startCreatorSession(task: String, duration: Double?) {
        if !hasPro { return }
        creator.active = CreatorActive(task: task, duration: duration, startedAt: JS.nowMs)
        track("creator", "started \(task) · \(duration.flatMap { $0 != 0 ? "\(JS.num($0))m" : nil } ?? "no limit")")
    }

    func finishCreatorSession(task: String, minutes: Double, savedAction: Bool = false) {
        var c = creator
        c.todayMinutes = (c.date == dateKey ? c.todayMinutes : 0) + minutes
        c.date = dateKey
        c.totalMinutes += minutes
        c.sessions += 1
        c.active = nil
        creator = c
        track("creator", "finished \(task) · \(JS.num(minutes))m\(savedAction ? " · task saved" : "")")
    }
}

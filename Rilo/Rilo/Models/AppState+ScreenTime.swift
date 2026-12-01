import Foundation
import UIKit

/// Phase 8: where AppState talks to the phone's Screen Time, through the one
/// seam `ScreenTimeService` (Services/ScreenTimeService.swift). With the demo
/// service (the default) none of this changes anything you can see.
///
/// The points it's called from:
///   openApp / beginAppSession   AppState+Sessions (a session lifts a shield)
///   finishSession               AppState+Sessions (the shield goes back up)
///   settingsChanged             AppState+Saving   (limits, strict, opens left → shields)
///   appBecameActive             AppState+Saving   (what happened while away)
///   startFreshDay               AppState+Days     (midnight)
///   permissionAllow             AppState+Screens  (the real permission prompt)
extension AppState {
    // MARK: the rules, as the service needs them

    /// what still locks this app once its bedtime / school / focus window
    /// ends (nil = nothing, or no window on it now)
    func windowUnder(_ app: String, _ lock: LockInfo) -> String? {
        guard lock.locked, ["bedtime", "school", "focus"].contains(lock.kind ?? "") else { return nil }
        let base = Limits.lockFor(app: app, appSettings: appSettings, day: dayForOpens(app), borrow: borrow,
                                  dateKey: dateKey, strictOn: strict.on, schedule: ScheduleLock())
        if base.locked { return base.kind }
        let m = lock.setting.mode
        if habitsLocked && m != .always && m != .blocked { return "habits" }
        if dailyLimitHit && m != .always { return "dailylimit" }
        return nil
    }

    var screenTimeRules: ScreenTimeRules {
        var apps: [String: ScreenTimeRules.App] = [:]
        for app in tracked {
            let lock = lockOf(app)
            let mode = lock.setting.mode
            /* the shield is up when the app asks "what for?" (every mode but
               always-allowed). With the user's Shortcuts automation doing the
               check-in, only when it's locked outright (no opens, blocked,
               bedtime / school / focus), so the two never show at once.
               No shields until onboarding is done (the setup step's "test
               it" has to reach the automation, not a shield). */
            /* EVERY plan: the picked apps are always shielded, so every
               open goes through Rilo (daily limit and block time too; it
               used to leave them open till the limit ran out) */
            let shielded = onboarded && ScreenTimeRules.shields(mode)
            apps[app] = ScreenTimeRules.App(mode: mode,
                                            shielded: shielded,
                                            /* without the shared bonus pool (sent once, below) */
                                            opensLeft: ownAvailOf(app),
                                            minutesPerOpen: mode == .free || onPool(app) ? Int(planOpenMinutes(app)) : lock.setting.minutes,
                                            lockKind: lock.locked ? lock.kind : nil,
                                            automated: false,
                                            /* the monitor's midnight reset: tomorrow's opens,
                                               minus a borrowed ½ falling due then */
                                            opensPerDay: Double(lock.setting.opens)
                                                - (borrow.app == app && borrow.date == Storage.tomorrow() ? Limits.BORROW_OPENS : 0),
                                            underKind: windowUnder(app, lock))
        }
        let sched = schedule
        return ScreenTimeRules(dateKey: dateKey, apps: apps, strict: strict.on,
                               scheduleKind: sched.locked ? sched.kind : nil,
                               scheduleUntil: sched.locked ? sched.until : nil,
                               mood: riloMood, note: riloNote, skin: chosenRilo,
                               planRule: planRule.kind,
                               dailyMins: planRule.kind == "daily" ? dailyLimitToday : 0,
                               /* bedtime / school mode lock at their times with
                                   ANY rule (iOS runs them as schedules, with
                                   Rilo closed and after a restart) */
                               blocks: onboarded ? ScreenTimeRules.blockWindows(bedtime: bedtime, school: school, focus: focus) : [],
                               bonusOpensLeft: planRule.kind == "opens" ? bonusOpensLeft : 0,
                               dailyBaseMins: planRule.kind == "daily" ? planRule.dailyMins : 0)
    }

    /// Hand the service the rules when they've changed (after every save).
    func syncScreenTime(force: Bool = false) {
        let rules = screenTimeRules
        /* the RiloReport card compares today's total against this */
        if RiloShared.goalMins != Double(goalMins) { RiloShared.goalMins = Double(goalMins) }
        if !force && rules == lastScreenTimeRules { return }
        lastScreenTimeRules = rules
        screenTimeService.apply(rules)
    }

    // MARK: sessions

    /// Start a session: the shield comes down for its length, then the
    /// timer screen. (Every `session = …; goTo(.appopen)` goes through here.)
    func beginAppSession(_ s: Session) {
        var s = s
        s.startedAt = JS.nowMs
        session = s
        if let app = s.app {
            screenTimeService.startSession(ScreenTimeSession(app: app, minutes: s.cap, kind: s.kind, startedAt: s.startedAt))
            UserDefaults.standard.set(s.kind, forKey: Self.lastKindKey(app))
            /* they left to scroll (a blocked app, not an always-allowed one):
               a timer habit that's going starts over */
            if s.kind != "always" { resetHabitTimersForUnlock() }
        }
        /* the unlock flow's "you're in" stays up; otherwise the timer screen */
        if !holdSessionScreen { goToSoon(.appopen) }
    }

    /// what a session on `app` is, by the plan: opens, the daily pool, or
    /// a plain 15 min (block time)
    func sessionKind(_ app: String) -> String {
        if onPool(app) { return "daily" }
        return settingOf(app).mode == .free ? "free" : "open"
    }

    /// the kind of the last session Rilo started on this app (so one that
    /// ends while Rilo is closed is charged the right way)
    static func lastKindKey(_ app: String) -> String { "rilo.lastSessionKind.\(app)" }

    /// true when Rilo is really blocking (not the DEBUG demo)
    var realScreenTime: Bool { ScreenTime.isReal(screenTimeService) }

    // MARK: things that happened while Rilo wasn't on screen

    /// Real Screen Time only (the demo never has any).
    func handleScreenTimeEvents() {
        for event in screenTimeService.takeEvents() {
            switch event {
            case .shieldTapped(let app):
                openedFromShield(app)
            case .sessionEnded(let app, let minutes):
                /* the session ran out (or they left) while Rilo was away:
                   charge it, wherever Rilo is now. If Rilo was closed in the
                   meantime the session itself is gone, so rebuild a plain
                   one from the app's own numbers: the open still counts. */
                guard tracked.contains(app) else { break }
                if session.app != app || session.startedAt <= 0 {
                    let m = settingOf(app).minutes
                    /* a pass that ran out while Rilo was closed is still a
                       pass: it never costs an open */
                    let wasPass = UserDefaults.standard.string(forKey: Self.lastKindKey(app)) == "pass"
                    let kind = wasPass ? "pass" : sessionKind(app)
                    /* the daily pool's open is as long as the pool was, not the app's own minutes */
                    let cap = wasPass ? passMinutes(app) : kind == "daily" ? max(planOpenMinutes(app), minutes) : Double(m)
                    session = Session(app: app, cap: cap, carried: 0, charged: 0,
                                      kind: kind,
                                      minutes: m, startedAt: JS.nowMs - minutes * 60_000)
                }
                finishSession(app, minutesUsed: minutes, goHome: screen == .appopen)
            case .automationMissing:
                break
            case .shieldUnlocked(let app, let minutes, let at):
                /* the shield's own "open" after its countdown: the shield is
                   down and iOS's timer runs. Rilo records the session (so
                   the relock screen, Home and the charge at the end all see
                   it) and counts the open. */
                guard onboarded, tracked.contains(app) else { break }
                countOpen(app)
                session = Session(app: app, cap: minutes, carried: 0, charged: 0, kind: sessionKind(app),
                                  minutes: Int(minutes.rounded()), startedAt: at)
                track("shield", "unlocked after the wait")
            case .shieldNeverMind(let app):
                if onboarded && tracked.contains(app) {
                    interceptReason("never mind")
                    neverMindWin()
                }
            }
        }
    }

    /// Real Screen Time: an open the shield unlocked is still running. Show
    /// the relock screen ("done? relock it") and make sure its Live
    /// Activity is up (iOS only lets Rilo start one while it's on screen,
    /// so if the shield couldn't, it starts here).
    func showRunningShieldSession() {
        guard realScreenTime, onboarded, let s = RiloShared.session, ["open", "daily", "free", "pass"].contains(s.kind),
              tracked.contains(s.app), JS.nowMs < s.startedAt + s.minutes * 60_000 else { return }
        /* (a newer open on the same app counts as a different session) */
        if session.app != s.app || session.startedAt <= 0 || session.startedAt != s.startedAt {
            session = Session(app: s.app, cap: s.minutes, carried: 0, charged: 0, kind: s.kind,
                              minutes: Int(s.minutes.rounded()), startedAt: s.startedAt)
        }
        /* start() skips it when this app's timer to this end time is already
           up, and ends any other app's. Opens left: Rilo's own count, from
           before this open (the shield already took it off the shared rules) */
        RiloLiveActivity.start(s, from: "app", opensLeft: s.kind == "open" ? availOf(s.app) : nil,
                               opensTotal: s.kind == "open" ? totalOpensFor(s.app) : nil)
        /* Rilo opens on Home like normal; the session bar on every tab
           shows the countdown and leads to the timer screen */
    }

    /// The real shield's button → Rilo's notification → here. Same as the
    /// demo's openApp → shield → banner tap: count the open, then Intercept.
    func openedFromShield(_ app: String) {
        checkIn(app, via: "shield")
    }

    // MARK: permission

    /// PermissionView's "allow": the real system prompt (demo: instant yes).
    /// Saying no in the real prompt is the same as the fake sheet's "don't allow".
    func requestScreenTimeAuth() {
        let service = screenTimeService
        Task { @MainActor [weak self] in
            let answer = await service.requestAuthorization()
            if answer == .denied { self?.screenTime = false; track("screentime", "denied by ios") }
        }
    }
}

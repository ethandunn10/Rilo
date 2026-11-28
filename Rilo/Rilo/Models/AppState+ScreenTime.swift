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

    var screenTimeRules: ScreenTimeRules {
        var apps: [String: ScreenTimeRules.App] = [:]
        for app in tracked {
            let lock = lockOf(app)
            let mode = lock.setting.mode
            let automated = Automation.isOn(app)
            /* the shield is up when the app asks "what for?" (every mode but
               always-allowed). With the user's Shortcuts automation doing the
               check-in, only when it's locked outright (no opens, blocked,
               bedtime / school / focus), so the two never show at once.
               No shields until onboarding is done (the setup step's "test
               it" has to reach the automation, not a shield). */
            /* daily limit / block time: the apps are free until something
               locks them (the limit ran out, a block window) */
            let byRule = planRule.kind == "opens" || lock.locked || mode == .blocked
            let shielded = onboarded && ScreenTimeRules.shields(mode)
                && (!automated || lock.locked || mode == .blocked) && byRule
            apps[app] = ScreenTimeRules.App(mode: mode,
                                            shielded: shielded,
                                            opensLeft: availOf(app),
                                            minutesPerOpen: lock.setting.minutes,
                                            lockKind: lock.locked ? lock.kind : nil,
                                            automated: automated,
                                            opensPerDay: Double(lock.setting.opens))
        }
        let sched = schedule
        return ScreenTimeRules(dateKey: dateKey, apps: apps, strict: strict.on,
                               scheduleKind: sched.locked ? sched.kind : nil,
                               scheduleUntil: sched.locked ? sched.until : nil,
                               mood: riloMood, note: riloNote, skin: chosenRilo,
                               planRule: planRule.kind,
                               dailyMins: planRule.kind == "daily" ? planRule.dailyMins : 0,
                               blocks: planRule.kind == "blocktime"
                                   ? ScreenTimeRules.blockWindows(bedtime: bedtime, school: school) : [])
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
        }
        goToSoon(.appopen)
    }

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
                    session = Session(app: app, cap: Double(m), carried: 0, charged: 0, kind: "open",
                                      minutes: m, startedAt: JS.nowMs - minutes * 60_000)
                }
                finishSession(app, minutesUsed: minutes, goHome: screen == .appopen)
            case .automationMissing(let app):
                Automation.turnOff(app)
                track("automation", "missing for an app: back on the shield")
                syncScreenTime(force: true)
            case .shieldUnlocked(let app, let minutes, let at):
                /* the shield's own "open" after its countdown: the shield is
                   down and iOS's timer runs. Rilo records the session (so
                   the relock screen, Home and the charge at the end all see
                   it) and counts the open. */
                guard onboarded, tracked.contains(app) else { break }
                countOpen(app)
                session = Session(app: app, cap: minutes, carried: 0, charged: 0, kind: "open",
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
        guard realScreenTime, onboarded, let s = RiloShared.session, s.kind == "open",
              tracked.contains(s.app), JS.nowMs < s.startedAt + s.minutes * 60_000 else { return }
        if session.app != s.app || session.startedAt <= 0 {
            session = Session(app: s.app, cap: s.minutes, carried: 0, charged: 0, kind: "open",
                              minutes: Int(s.minutes.rounded()), startedAt: s.startedAt)
        }
        if !RiloLiveActivity.running { RiloLiveActivity.start(s, from: "app") }
        if screen != .appopen { jump(to: .appopen) }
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

// MARK: - back into the real app

extension AppState {
    /// is there a URL to send them straight back into this app?
    func canReopen(_ app: String) -> Bool { !AppMatch.urls(for: AppMatch.name(for: app)).isEmpty }

    /// Open the real app (its URL scheme). Tries each known scheme in turn;
    /// apps with none just stay on Rilo's session screen, which says to
    /// open it from the home screen.
    func reopenApp(_ app: String) {
        let urls = AppMatch.urls(for: AppMatch.name(for: app))
        func attempt(_ i: Int) {
            guard i < urls.count else { track("session", "no url worked for \(Apps.name(app))"); return }
            UIApplication.shared.open(urls[i]) { ok in
                if !ok { Task { @MainActor in attempt(i + 1) } }
            }
        }
        attempt(0)
    }
}

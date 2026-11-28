import Foundation

/// The plan screen's one blocking rule (PlanRule), and what it does:
///
///   opens      the picked apps are Limited: X opens a day, Y min each.
///              The shield is up all the time; every open is a check-in.
///   daily      the picked apps are Free (no shield) until their TOTAL
///              today reaches the limit. iOS counts it (a DeviceActivity
///              event on all of them, even with Rilo closed); the monitor
///              then locks them all until midnight ("dailylimit").
///   blocktime  the picked apps are Free except during school hours and
///              after 10pm (School + Bedtime). iOS runs those windows as
///              DeviceActivity schedules, so the shields go up and down
///              with Rilo closed; inside one, the unlock screen only offers
///              the emergency pass.
extension AppState {
    static let PLAN_KINDS = ["daily", "opens", "blocktime"]

    /// Rilo's pick from their answers: lots of phone → one total to aim
    /// at; sleep or school goals → lock the hours; otherwise opens.
    var recommendedRule: String {
        let goals = Set(Profile.GOALS.filter { about.on[$0] == true })
        if goals.contains("sleep more") || goals.contains("better grades") { return "blocktime" }
        if time.now >= 5 { return "daily" }
        return "opens"
    }

    /// a starting daily limit: half what they said goes to the picked
    /// apps, in 15-minute steps, between 30 minutes and 4 hours
    var suggestedDailyMins: Int {
        let picked = breakdown?.blocked ?? 0
        guard picked > 0 else { return 60 }
        let half = (picked / 2 / 15).rounded() * 15
        return Int(min(240, max(30, half)))
    }

    /// Turn a rule on. Switching away from opens keeps the per-app opens,
    /// so switching back gives them back.
    func applyPlanRule(_ kind: String) {
        guard Self.PLAN_KINDS.contains(kind) else { return }
        var rule = planRule
        let apps = tracked.filter { settingOf($0).mode != .always && settingOf($0).mode != .blocked }
        if rule.kind == "opens" || !rule.chosen {
            for a in apps where settingOf(a).mode == .limited { rule.opensSettings[a] = settingOf(a) }
        }
        if !rule.chosen && kind == "daily" { rule.dailyMins = suggestedDailyMins }
        rule.kind = kind
        rule.chosen = true
        planRule = rule
        for a in apps {
            if kind == "opens" {
                applySetting(a, rule.opensSettings[a]
                    ?? AppSetting(mode: .limited, opens: Limits.DEFAULT_OPENS, minutes: Limits.DEFAULT_MINUTES))
            } else {
                var s = settingOf(a)
                s.mode = .free
                applySetting(a, s)
            }
        }
        /* block time: the two presets, on (editable on the plan screen) */
        if kind == "blocktime" && !bedtime.on && !school.on {
            var b = bedtime
            b.on = true
            b.from = "22:00"
            bedtime = b
            var sc = school
            sc.on = true
            school = sc
        }
        track("plan", "rule: \(kind)")
        syncScreenTime(force: true)
    }

    func setDailyLimit(_ mins: Int) {
        var rule = planRule
        rule.dailyMins = min(8 * 60, max(15, mins))
        planRule = rule
        syncScreenTime(force: true)
    }

    /// iOS said the picked apps' total today reached the daily limit
    /// (the monitor saves the day it happened)
    var dailyLimitHit: Bool {
        guard planRule.kind == "daily" else { return false }
        let u = RiloShared.dailyUse
        /* only a hit at THIS limit, today: raising the limit unlocks */
        return u.date == dateKey && planRule.dailyMins > 0 && u.hitLimit == planRule.dailyMins
    }

    /// minutes of the daily limit left today (in 15-minute steps, from
    /// what iOS reported)
    var dailyLimitLeft: Int {
        max(0, planRule.dailyMins - RiloShared.dailyUse.usedMins)
    }

    /// Home's one line under an app: what's left, or until when it's locked
    func homeStatus(_ app: String) -> String {
        let setting = settingOf(app)
        let lock = lockOf(app)
        if setting.mode == .blocked { return "blocked" }
        if setting.mode == .always { return "always allowed" }
        if lock.locked {
            switch lock.kind {
            case "dailylimit": return "locked till midnight"
            case "bedtime": return "unlocks at \(Addons.fmtClock(lock.until))"
            case "school", "focus": return "locked till \(Addons.fmtClock(lock.until))"
            default: return "no opens left today"
            }
        }
        switch planRule.kind {
        case "daily":
            return "daily limit · \(Plan.fmtMins(Double(dailyLimitLeft))) left"
        case "blocktime":
            if let next = nextBlockStart { return "free till \(Addons.fmtClock(next))" }
            return "free right now"
        default:
            if setting.mode != .limited { return "free right now" }
            let left = availOf(app)
            return "\(Limits.fmtOpens(left)) \(left == 1 ? "open" : "opens") left · \(setting.minutes) min each"
        }
    }

    /// "HH:MM" the next school / bedtime lock starts today, if one does
    var nextBlockStart: String? {
        var starts: [Int] = []
        if bedtime.on { starts.append(Addons.toMins(bedtime.from)) }
        if school.on {
            let key = Addons.SCHOOL_DAYS[Addons.dayIndexOf(Date())]
            if school.days.contains(key) { starts.append(Addons.toMins(school.from)) }
        }
        guard let next = starts.filter({ $0 > nowMins }).min() else { return nil }
        return String(format: "%02d:%02d", next / 60, next % 60)
    }

    /// one line for each rule's card
    func planLine(_ kind: String) -> String {
        switch kind {
        case "daily":
            return "\(Plan.fmtMins(Double(planRule.dailyMins))) a day on your picked apps. then they lock till tomorrow."
        case "blocktime":
            var parts: [String] = []
            if school.on { parts.append("school hours") }
            if bedtime.on { parts.append("after \(Addons.fmtClock(bedtime.from))") }
            return parts.isEmpty ? "pick the hours your apps stay locked."
                : "your apps lock during \(parts.joined(separator: " and "))."
        default:
            let s = tracked.compactMap { planRule.opensSettings[$0] ?? (settingOf($0).mode == .limited ? settingOf($0) : nil) }.first
                ?? AppSetting(mode: .limited, opens: Limits.DEFAULT_OPENS, minutes: Limits.DEFAULT_MINUTES)
            return "\(Limits.fmtOpens(s.opens)) opens a day, \(s.minutes) min each. rilo checks in every time."
        }
    }
}

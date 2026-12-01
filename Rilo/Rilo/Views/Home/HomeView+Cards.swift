import SwiftUI
import DeviceActivity

/// Home's three rows under Rilo: today against the goal, one thing to do
/// instead, and their apps with the opens left on each.
extension HomeView {
    /// the apps that can actually be locked — always-allowed ones never
    /// stop you, so they aren't interesting here
    var watchedApps: [String] { state.tracked.filter { state.settingOf($0).mode != .always } }

    // MARK: 2. the one number that matters: today against the goal (§8)

    /// THE first card under Rilo, on every plan (RILO_RULES §7): the WHOLE
    /// phone's screen time today, info only (iOS draws the number; Rilo
    /// itself never sees it), with one short line under it for the plan.
    /// While habits lock the apps, the habits card says so (no line here).
    var scoreCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            cardLabel(state.realScreenTime ? "TOTAL SCREEN TIME" : "YOUR APPS TODAY (DEMO)")
            if state.realScreenTime && !RiloReportContext.installed {
                Text("update iOS to see your total screen time here.")
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink2)
            } else if state.realScreenTime {
                /* iOS draws it (the number never reaches Rilo): the total,
                   a bar against their goal and "1h left of your 4h goal".
                   A fixed height, since iOS's view can't size itself. */
                ScreenTimeReport(context: RiloReportContext.totalToday, filter: RiloReportContext.today)
                    .frame(height: state.goalMins > 0 ? 88 : 44)
            } else {
                /* DEBUG demo Screen Time only: Rilo's own count, drawn the
                   same way as the real card */
                TotalBarDemo(used: state.usedTotalToday, goal: Double(state.goalMins))
            }
            if let line = planLine {
                Text(line)
                    .font(.inter(13, 600))
                    .foregroundStyle(Color(hex: "#52715A"))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .homeCard()
        .tourTarget("score", radius: 22)
        .rise(0.12, distance: 14, duration: 0.5)
    }

    /// the plan's one line under the total, in its own terms
    private var planLine: String? {
        /* a bedtime / school / focus window locks everything, on every plan */
        if state.schedule.locked, let until = state.schedule.until {
            let what = state.schedule.kind == "school" ? "school" : state.schedule.kind == "focus" ? "focus time" : "bedtime"
            return "\(what): your blocked apps are locked till \(Addons.fmtClock(until))"
        }
        if state.habitsLocked { return nil }
        switch state.planRule.kind {
        case "daily":
            return "your blocked apps: \(Plan.fmtMins(Double(state.dailyLimitLeft))) left of \(Plan.fmtMins(Double(state.dailyLimitToday)))"
                + (state.habitBonusToday > 0 ? " (+\(state.habitBonusToday) min bonus)" : "")
        case "blocktime":
            let mins = StartPlan.SESSION_MINS
            if state.schedule.locked, let until = state.schedule.until {
                return "your blocked apps are locked till \(Addons.fmtClock(until))"
            }
            if let next = state.nextBlockStart {
                return "your blocked apps lock at \(Addons.fmtClock(next)). unlocks are \(mins) min each."
            }
            return "unlocks are \(mins) min each"
        default:
            let apps = watchedApps.filter { state.settingOf($0).mode == .limited }
            guard !apps.isEmpty else { return nil }
            /* the habit bonus is one shared pool: counted once, not per app */
            let left = state.opensLeftTogether(apps)
            if left <= 0 { return "no opens left today" }
            return "\(Limits.fmtOpens(left)) \(left <= 1 ? "open" : "opens") left today · \(StartPlan.SESSION_MINS) min each"
        }
    }

    /// the small caps label on a Home card ("DO THIS INSTEAD" style)
    func cardLabel(_ text: String) -> some View {
        Text(text)
            .font(.inter(11.5, 700))
            .tracking(11.5 * 0.08)
            .foregroundStyle(Color(hex: "#52715A"))
            .accessibilityHidden(true)
    }

    // MARK: 3. one thing to do instead of picking the phone back up

    var nextCard: some View {
        HomeInsteadCard()
            .tourTarget("next", radius: 22)
            .rise(0.18, distance: 14, duration: 0.5)
    }

    // MARK: 4. their apps, with the opens they have left on each

    var appsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            if watchedApps.isEmpty {
                Text("pick apps to block on the you tab.")
                    .font(.inter(13, 600))
                    .foregroundStyle(Color(hex: "#52715A"))
            }
            ForEach(watchedApps, id: \.self) { label in
                appRow(label)
            }
        }
        .tourTarget("home-apps")
        .rise(0.24, distance: 14, duration: 0.5)
    }

    private func appRow(_ label: String) -> some View {
        let lock = state.lockOf(label)
        let setting = state.settingOf(label)
        let locked = lock.locked
        let total = state.totalOpensFor(label)
        let used = lock.used ?? 0

        return Button { state.openApp(label) } label: {
            HStack(alignment: .center, spacing: 12) {
                AppLogo(label: label, size: 38, radius: 11)
                VStack(alignment: .leading, spacing: 3) {
                    AppName(app: label)
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink)
                    if setting.mode == .limited && state.planRule.kind == "opens" {
                        Opens(total: total, used: used, minutes: setting.minutes, size: 11, note: false)
                    }
                    /* plain status for the plan's rule: what's left, or until when.
                       a pool session running: the live countdown to the SAME
                       end date as the session bar and the Live Activity */
                    if state.onPool(label), let end = state.dailySessionEnd, !locked {
                        PoolCountdown(end: end)
                    } else {
                        rowNote(state.homeStatus(label))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .homeCard(v: 12, h: 14)
            .opacity(locked ? 0.55 : 1)
        }
        .buttonStyle(.tap)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("unlock \(Apps.name(label))")
        .accessibilityValue(state.homeStatus(label))
    }

    private func rowNote(_ text: String) -> some View {
        Text(text)
            .font(.inter(12, 600))
            .foregroundStyle(Color(hex: "#52715A"))
    }
}

/// "1:29:42 left today · all blocked apps", ticking (iOS draws it)
struct PoolCountdown: View {
    let end: Double
    var body: some View {
        let endDate = Date(timeIntervalSince1970: end / 1000)
        HStack(spacing: 0) {
            Text(timerInterval: Date()...max(Date(), endDate), countsDown: true)
                .monospacedDigit()
                .fixedSize()
            Text(" left today · all blocked apps")
        }
        .font(.inter(12, 600))
        .foregroundStyle(Color(hex: "#52715A"))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

/// Home's link to the RiloReport extension (RiloReport-files/)
enum RiloReportContext {
    /// the same names the extension answers to
    static let totalToday = DeviceActivityReport.Context("rilo.totalToday")
    static let weekAverage = DeviceActivityReport.Context("rilo.weekAverage")
    static let weekHint = DeviceActivityReport.Context("rilo.weekHint")

    /// the last 7 days (today included), all apps, this iPhone
    static var lastWeek: DeviceActivityFilter {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -6, to: today) ?? today
        let end = cal.date(byAdding: .day, value: 1, to: today) ?? Date()
        return DeviceActivityFilter(segment: .daily(during: DateInterval(start: start, end: end)),
                                    users: .all, devices: .init([.iPhone]))
    }

    /// today, all apps, this iPhone
    static var today: DeviceActivityFilter {
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? Date()
        return DeviceActivityFilter(segment: .daily(during: DateInterval(start: start, end: end)),
                                    users: .all, devices: .init([.iPhone]))
    }

    /// Why iOS won't run the extension on this phone, if it won't: the
    /// extension needs a newer iOS than the phone has (its minimum is a
    /// setting on the RiloReport target in Xcode). nil = it can run.
    static let cantRun: String? = {
        let url = Bundle.main.bundleURL.appendingPathComponent("Extensions/RiloReport.appex")
        guard let need = Bundle(url: url)?.object(forInfoDictionaryKey: "MinimumOSVersion") as? String else { return nil }
        let have = UIDevice.current.systemVersion
        guard have.compare(need, options: .numeric) == .orderedAscending else { return nil }
        return "update iOS to see screen time here."
    }()

    /// the extension is inside Rilo.app. Xcode made RiloReport an
    /// ExtensionKit extension, which lives in Rilo.app/Extensions (not
    /// PlugIns, where this used to look, so Home never showed it)
    static let installed: Bool = {
        let app = Bundle.main.bundleURL
        return ["Extensions", "PlugIns"].contains { folder in
            FileManager.default.fileExists(atPath: app.appendingPathComponent(folder)
                .appendingPathComponent("RiloReport.appex").path)
        }
    }()
}

/// demo builds only: the same total + bar as the RiloReport card
/// (TotalBar in RiloReportExtension.swift). Green under the goal, orange past it.
struct TotalBarDemo: View {
    let used: Double
    let goal: Double

    private var note: String {
        let g: String = Plan.fmtMins(goal)
        if used > goal { return Plan.fmtMins(used - goal) + " over your " + g + " goal" }
        return Plan.fmtMins(goal - used) + " left of your " + g + " goal"
    }

    var body: some View {
        let over = goal > 0 && used > goal
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Plan.fmtMins(used))
                    .font(.fredoka(34, 700))
                    .webLineHeight(34, 1)
                    .foregroundStyle(over ? Color(hex: "#C2541F") : RC.ink)
                Text("today")
                    .font(.fredoka(15, 600))
                    .foregroundStyle(RC.ink2)
            }
            if goal > 0 {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(RC.ink.opacity(0.09))
                        Capsule().fill(over ? Color(hex: "#D9643A") : RC.green)
                            .frame(width: Swift.max(CGFloat(10), g.size.width * CGFloat(Swift.min(1.0, used / goal))))
                    }
                }
                .frame(height: 12)
                Text(note)
                    .font(.fredoka(14, 600))
                    .foregroundStyle(over ? Color(hex: "#C2541F") : RC.greenDeep)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("total screen time, \(Plan.fmtMins(used)) today")
    }
}

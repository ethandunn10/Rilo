import SwiftUI
import DeviceActivity

/// Home's three rows under Rilo: today against the goal, one thing to do
/// instead, and their apps with the opens left on each.
extension HomeView {
    /// the apps that can actually be locked — always-allowed ones never
    /// stop you, so they aren't interesting here
    var watchedApps: [String] { state.tracked.filter { state.settingOf($0).mode != .always } }

    // MARK: 2. the one number that matters: today against the goal (§8)

    /// Daily limit with real Screen Time and the RiloReport extension
    /// installed: iOS draws TOTAL screen time today (info only; Rilo
    /// itself never sees the number) with the blocked apps' limit under
    /// it. Open limit and block time always get their own card (RILO_RULES
    /// §7: each plan shows only its own thing).
    @ViewBuilder var scoreCard: some View {
        if state.planRule.kind == "daily" && state.realScreenTime && RiloReportContext.installed {
            /* THE FINAL RULE: the WHOLE phone, info only ("6h 54m today"),
               and under it the blocked apps' limit, the one that locks */
            VStack(alignment: .leading, spacing: 6) {
                cardLabel("TOTAL SCREEN TIME")
                /* at least 44pt, taller for a 2-line note (never cut off) */
                ScreenTimeReport(context: RiloReportContext.totalToday, filter: RiloReportContext.today)
                    .frame(minHeight: 44)
                    .fixedSize(horizontal: false, vertical: true)
                blockedLine
            }
                .homeCard()
                .tourTarget("score", radius: 22)
                .rise(0.12, distance: 14, duration: 0.5)
        } else {
            lockedAppsCard
        }
    }

    /// "your blocked apps: 1h 12m left of 3h" (the daily limit's one line)
    var blockedLine: some View {
        Text("your blocked apps: \(Plan.fmtMins(Double(state.dailyLimitLeft))) left of \(Plan.fmtMins(Double(state.dailyLimitToday)))"
             + (state.habitBonusToday > 0 ? " (+\(state.habitBonusToday) min bonus)" : ""))
            .font(.inter(13, 600))
            .foregroundStyle(Color(hex: "#52715A"))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// what Rilo can count itself, in the plan's own terms (RILO_RULES §7:
    /// each plan shows only its own thing)
    @ViewBuilder private var lockedAppsCard: some View {
        switch state.planRule.kind {
        case "daily": dailyAppsCard
        case "blocktime": planSummaryCard(blockTimeSummary)
        /* habits first: nothing opens till they're done, so no "opens left" */
        default: planSummaryCard(state.habitsLocked ? habitsLockedSummary : opensSummary)
        }
    }

    /// habits first: every blocked app waits for today's habits
    private var habitsLockedSummary: (big: String, side: String, note: String?, a11y: String) {
        ("locked", "till your habits are done", state.habitsProgressText,
         "locked till your habits are done. \(state.habitsProgressText)")
    }

    /// open limit: the opens left on the blocked apps, in words
    /// ("4½ opens left · today · 15 min each")
    private var opensSummary: (big: String, side: String, note: String?, a11y: String) {
        let apps = watchedApps.filter { state.settingOf($0).mode == .limited }
        /* the habit bonus is one shared pool: counted once, not per app */
        let left = state.opensLeftTogether(apps)
        let word = left > 0 && left <= 1 ? "open" : "opens"
        let mins = StartPlan.SESSION_MINS
        let big = left <= 0 ? "no opens" : "\(Limits.fmtOpens(left)) \(word)"
        let note: String? = apps.count > 1 ? "all your apps together. each app's opens are below." : nil
        return (big, "left today · \(mins) min each", note, "\(big) left today, \(mins) minutes each")
    }

    /// block time: locked now (till when), or the next lock window
    private var blockTimeSummary: (big: String, side: String, note: String?, a11y: String) {
        let mins = StartPlan.SESSION_MINS
        let s = state.schedule
        if state.habitsLocked { return habitsLockedSummary }
        if s.locked, let until = s.until {
            return ("locked", "till \(Addons.fmtClock(until))", nil, "locked till \(Addons.fmtClock(until))")
        }
        if let next = state.nextBlockStart {
            return ("open", "locks at \(Addons.fmtClock(next))", "unlocks are \(mins) min each.",
                    "open, locks at \(Addons.fmtClock(next)). unlocks are \(mins) minutes each")
        }
        return ("open", "unlocks are \(mins) min each", nil, "open, unlocks are \(mins) minutes each")
    }

    private func planSummaryCard(_ s: (big: String, side: String, note: String?, a11y: String)) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            cardLabel("YOUR BLOCKED APPS")
                .padding(.bottom, 6)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(s.big)
                    .font(.fredoka(34, 700))
                    .webLineHeight(34, 1)
                    .foregroundStyle(RC.ink)
                Text(s.side)
                    .font(.inter(14, 600))
                    .foregroundStyle(Color(hex: "#52715A"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = s.note {
                Text(note)
                    .font(.inter(13, 600))
                    .foregroundStyle(Color(hex: "#52715A"))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(s.a11y)
        .homeCard()
        .tourTarget("score", radius: 22)
        .rise(0.12, distance: 14, duration: 0.5)
    }

    /// daily limit: today's real time on the blocked apps against the limit
    private var dailyAppsCard: some View {
        let used = state.blockedUsedToday
        /* (daily limit: today's limit, habits first bonus included) */
        let goal = Double(state.dailyLimitToday)
        /* a scoreboard, never a lock */
        let pct = goal != 0 ? min(100, (used / goal * 100).rounded()) : 0
        let over = used > goal

        return VStack(alignment: .leading, spacing: 0) {
            /* Rilo's own count: only the apps it locks */
            cardLabel("YOUR BLOCKED APPS")
                .padding(.bottom, 6)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Plan.fmtMins(used))
                    .font(.fredoka(34, 700))
                    .webLineHeight(34, 1)
                    .foregroundStyle(over ? Color(hex: "#C2541F") : RC.ink)
                /* real Screen Time: Rilo only sees the apps it locks */
                Text("of \(Plan.fmtMins(goal)) today, all together")
                    .font(.inter(14, 600))
                    .foregroundStyle(Color(hex: "#52715A"))
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.rgba(18, 48, 26, 0.09))
                    Capsule()
                        .fill(over ? Color(hex: "#D9643A") : RC.greenDeep)
                        .frame(width: g.size.width * pct / 100)
                        .animation(.easeInOut(duration: 0.4), value: pct)
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())
            .padding(.top, 12)
            .accessibilityHidden(true)
        }
        /* "1 hour 20 minutes of 2 hours today, 67 percent" */
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(A11ySpeak.mins(used)) of \(A11ySpeak.mins(goal)) on your apps today")
        .accessibilityValue(over ? "over your limit" : "\(Int(pct)) percent used")
        .homeCard()
        .tourTarget("score", radius: 22)
        .rise(0.12, distance: 14, duration: 0.5)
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

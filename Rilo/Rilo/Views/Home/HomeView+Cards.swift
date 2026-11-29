import SwiftUI
import DeviceActivity

/// Home's three rows under Rilo: today against the goal, one thing to do
/// instead, and their apps with the opens left on each.
extension HomeView {
    /// the apps that can actually be locked — always-allowed ones never
    /// stop you, so they aren't interesting here
    var watchedApps: [String] { state.tracked.filter { state.settingOf($0).mode != .always } }

    // MARK: 2. the one number that matters: today against the goal (§8)

    /// Real Screen Time with the RiloReport extension installed: iOS draws
    /// TOTAL screen time today against the goal (Rilo itself never sees
    /// the number). Without it, the locked-apps card below.
    @ViewBuilder var scoreCard: some View {
        if state.realScreenTime && RiloReportContext.installed {
            ZStack(alignment: .leading) {
                /* behind the report: if iOS hasn't drawn it yet, this shows
                   instead of an empty box (the report covers it when it's in) */
                Text("screen time loads in a few minutes")
                    .font(.fredoka(17, 600))
                    .foregroundStyle(RC.ink2)
                DeviceActivityReport(RiloReportContext.totalToday, filter: RiloReportContext.today)
            }
                .frame(height: 64)
                .homeCard()
                .tourTarget("score", radius: 22)
                .rise(0.12, distance: 14, duration: 0.5)
        } else {
            lockedAppsCard
        }
    }

    /// what Rilo can count itself: time in the apps it locks
    private var lockedAppsCard: some View {
        let used = state.usedTotalToday
        let goal = Double(state.goalMins)
        /* a scoreboard, never a lock */
        let pct = goal != 0 ? min(100, (used / goal * 100).rounded()) : 0
        let over = used > goal

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Plan.fmtMins(used))
                    .font(.fredoka(34, 700))
                    .webLineHeight(34, 1)
                    .foregroundStyle(over ? Color(hex: "#C2541F") : RC.ink)
                /* real Screen Time: Rilo only sees the apps it locks */
                Text(state.realScreenTime ? "on locked apps today" : "of \(Plan.fmtMins(goal)) today")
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
        .accessibilityLabel(state.realScreenTime ? "\(A11ySpeak.mins(used)) on locked apps today"
                                                 : "\(A11ySpeak.mins(used)) of \(A11ySpeak.mins(goal)) today")
        .accessibilityValue(over ? "over your goal" : "\(Int(pct)) percent of your goal")
        .homeCard()
        .tourTarget("score", radius: 22)
        .rise(0.12, distance: 14, duration: 0.5)
    }

    // MARK: 3. one thing to do instead of picking the phone back up

    var nextCard: some View {
        Button { state.go(.plan) } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("DO THIS INSTEAD")
                        .font(.inter(11.5, 700))
                        .tracking(11.5 * 0.08)
                        .foregroundStyle(Color(hex: "#52715A"))
                    Text(Profile.suggestion(state.about).task)
                        .font(.fredoka(20, 600))
                        .foregroundStyle(RC.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                SVGPath("M9 5 L16 12 L9 19")
                    .stroke(Color(hex: "#1F6B2E"), style: .svg(2.5))
                    .frame(width: 20, height: 20)
                    .accessibilityHidden(true)
            }
            .homeCard()
        }
        .buttonStyle(.tap)
        .tourTarget("next", radius: 22)
        .rise(0.18, distance: 14, duration: 0.5)
    }

    // MARK: 4. their apps, with the opens they have left on each

    var appsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            if watchedApps.isEmpty {
                Text("set some limits on the you tab to see them here")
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
                    /* plain status for the plan's rule: what's left, or until when */
                    rowNote(state.homeStatus(label))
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

/// Home's link to the RiloReport extension (RiloReport-files/)
enum RiloReportContext {
    /// the same names the extension answers to
    static let totalToday = DeviceActivityReport.Context("rilo.totalToday")
    static let weekAverage = DeviceActivityReport.Context("rilo.weekAverage")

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

import DeviceActivity
import SwiftUI
import CoreText
import ExtensionKit
import os

/// what the extension does, in Console / Xcode (subsystem com.ethandunn.Rilo,
/// category "report"): every scene it's asked for, and what it read
nonisolated let reportLog = Logger(subsystem: "com.ethandunn.Rilo", category: "report")

/// Target: RiloReport (Device Activity Report Extension),
/// bundle ID com.ethandunn.Rilo.RiloReport.
///
/// Rilo's real screen time, drawn by iOS from the phone's own Screen Time.
/// Apple only lets this extension see the numbers: they never reach Rilo
/// itself, so everything worked out from them is worked out (and drawn)
/// here. Nothing leaves the phone.
///
///   rilo.totalToday     Home: TOTAL screen time today (every app) vs goal
///   rilo.weekAverage    onboarding: the daily average over the last 7 days,
///                       what that is in days a year and years of life, and
///                       Rilo's suggestion (about half)
///
/// No data from iOS (App & Website Activity off, or a brand-new phone):
/// "no screen time from iphone yet" and what to check, never a blank box
/// and never the app's "loading" words.
@main
struct RiloReportExtension: DeviceActivityReportExtension {
    init() {
        /* Rilo's font, bundled in this target too */
        for name in ["Fredoka-Medium", "Fredoka-SemiBold", "Fredoka-Bold"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    var body: some DeviceActivityReportScene {
        TotalTodayReport { TotalTodayView(today: $0) }
        WeekAverageReport { WeekAverageView(week: $0) }
        WeekHintReport { WeekHintView(week: $0) }
    }
}

extension DeviceActivityReport.Context {
    /// the same names Rilo asks for (RiloReportContext in HomeView+Cards)
    static let totalToday = Self("rilo.totalToday")
    static let weekAverage = Self("rilo.weekAverage")
    /// onboarding's one-line hint under "about how much screen time a day?"
    static let weekHint = Self("rilo.weekHint")
}

// MARK: - reading iOS's numbers
// `nonisolated`: iOS calls these off the main thread. Tied to the main
// actor (this target's default), the extension could stop before drawing,
// which is a blank box on Home.

nonisolated struct TotalToday: Sendable {
    /// nil = iOS has no data for today yet
    var minutes: Double?
    var goal: Double
}

nonisolated struct WeekAverage: Sendable {
    /// nil = iOS has no data yet
    var dailyMinutes: Double?
    var days: Int
}

nonisolated enum Read {
    /// the goal Rilo saved in the App Group (RiloShared.goalMins)
    static var goal: Double {
        UserDefaults(suiteName: "group.com.ethandunn.Rilo")?.double(forKey: "rilo.goalMins") ?? 0
    }

    /// Seconds per calendar day, each day counted ONCE. iOS can hand the
    /// same phone's time back in more than one DeviceActivityData entry
    /// (users: .all), and adding them all up counted the same minutes
    /// twice (the "~8h 30m" hint vs Apple's 6h 17m). So each entry is
    /// totalled on its own and a day takes the biggest entry, not the sum.
    static func secondsByDay(_ data: DeviceActivityResults<DeviceActivityData>) async -> [Date: TimeInterval] {
        let cal = Calendar.current
        var entries: [[Date: TimeInterval]] = []
        for await d in data {
            var m: [Date: TimeInterval] = [:]
            for await segment in d.activitySegments {
                m[cal.startOfDay(for: segment.dateInterval.start), default: 0] += segment.totalActivityDuration
            }
            entries.append(m)
        }
        var out: [Date: TimeInterval] = [:]
        for m in entries { for (day, secs) in m { out[day] = max(out[day] ?? 0, secs) } }
        reportLog.notice("secondsByDay: \(entries.count, privacy: .public) entries, \(out.count, privacy: .public) days")
        return out
    }

    /// Apple's daily average: the last 7 days' total (today included) ÷ 7.
    /// A phone with less than a week of Screen Time divides by the days
    /// since its first day of data instead (not by "days with data", which
    /// skipped quiet days and pushed the average up).
    static func dailyAverage(_ byDay: [Date: TimeInterval], now: Date = Date()) -> (minutes: Double, days: Int)? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let start = cal.date(byAdding: .day, value: -6, to: today) ?? today
        let week = byDay.filter { $0.key >= start && $0.key <= today }
        guard let first = week.filter({ $0.value > 0 }).keys.min() else { return nil }
        let span = min(7, (cal.dateComponents([.day], from: first, to: today).day ?? 0) + 1)
        return (week.values.reduce(0, +) / 60 / Double(span), span)
    }
}

nonisolated struct TotalTodayReport: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context = .totalToday
    let content: (TotalToday) -> TotalTodayView

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> TotalToday {
        reportLog.notice("totalToday: asked")
        let days = await Read.secondsByDay(data)
        let total = days.values.reduce(0, +)
        reportLog.notice("totalToday: \(days.count, privacy: .public) days, \(Int(total / 60), privacy: .public) min")
        return TotalToday(minutes: days.isEmpty ? nil : total / 60, goal: Read.goal)
    }
}

nonisolated struct WeekAverageReport: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context = .weekAverage
    let content: (WeekAverage) -> WeekAverageView

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> WeekAverage {
        guard let avg = Read.dailyAverage(await Read.secondsByDay(data)) else { return WeekAverage(dailyMinutes: nil, days: 0) }
        return WeekAverage(dailyMinutes: avg.minutes, days: avg.days)
    }
}

nonisolated struct WeekHintReport: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context = .weekHint
    let content: (WeekAverage) -> WeekHintView

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> WeekAverage {
        reportLog.notice("weekHint: asked")
        guard let avg = Read.dailyAverage(await Read.secondsByDay(data)) else { return WeekAverage(dailyMinutes: nil, days: 0) }
        return WeekAverage(dailyMinutes: avg.minutes, days: avg.days)
    }
}

/// "iphone says ~3h 40m a day" (rounded to 10 minutes: it's a hint)
struct WeekHintView: View {
    let week: WeekAverage
    var body: some View {
        Group {
            if let avg = week.dailyMinutes {
                Text("iphone says ~\(Look.fmt((avg / 10).rounded() * 10)) a day")
                    .font(Look.fredoka(17, 700))
                    .foregroundStyle(Look.greenDeep)
            } else {
                Text("no screen time from iphone yet")
                    .font(Look.fredoka(15, 600))
                    .foregroundStyle(Look.ink2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.card)
    }
}

// MARK: - drawing them, in Rilo's look

nonisolated enum Look {
    static let ink = Color(red: 0x12 / 255, green: 0x30 / 255, blue: 0x1A / 255)
    static let ink2 = Color(red: 0x52 / 255, green: 0x71 / 255, blue: 0x5A / 255)
    static let card = Color(red: 0xFF / 255, green: 0xFB / 255, blue: 0xF1 / 255)
    static let greenDeep = Color(red: 0x2E / 255, green: 0x8B / 255, blue: 0x3E / 255)
    static let over = Color(red: 0xC2 / 255, green: 0x54 / 255, blue: 0x1F / 255)
    static let overBar = Color(red: 0xD9 / 255, green: 0x64 / 255, blue: 0x3A / 255)

    /// Plan.fmtMins: "45m", "2h", "2h 10m"
    static func fmt(_ mins: Double) -> String {
        let m = Int(mins.rounded())
        if m < 60 { return "\(m)m" }
        return m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m"
    }

    static func fredoka(_ size: CGFloat, _ weight: Int = 600) -> Font {
        .custom(weight >= 700 ? "Fredoka-Bold" : weight >= 600 ? "Fredoka-SemiBold" : "Fredoka-Medium", size: size)
    }
}

/// "screen time loads in a few minutes", instead of an empty box
struct NoDataNote: View {
    /* iOS answered, with nothing for this time. Said plainly (it used to
       read "loads in a few minutes", the same words as the app's waiting
       text, so a working extension with no data looked like loading
       forever). The usual reason: App & Website Activity is off. */
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("no screen time from iphone yet")
                .font(Look.fredoka(17, 700))
                .foregroundStyle(Look.ink)
            Text("check settings ▸ screen time ▸ app & website activity is on.")
                .font(Look.fredoka(13, 600))
                .foregroundStyle(Look.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Look.card)
    }
}

/// Home's score card, the same look: "2h 10m of 3h today" and a bar.
struct TotalTodayView: View {
    let today: TotalToday

    var body: some View {
        if let used = today.minutes {
            let goal = today.goal
            let isOver = goal > 0 && used > goal
            let pct = goal > 0 ? min(1, used / goal) : 0
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Look.fmt(used))
                        .font(Look.fredoka(34, 700))
                        .foregroundStyle(isOver ? Look.over : Look.ink)
                    Text(goal > 0 ? "of \(Look.fmt(goal)) today" : "on your phone today")
                        .font(Look.fredoka(15, 600))
                        .foregroundStyle(Look.ink2)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Look.ink.opacity(0.09))
                        Capsule().fill(isOver ? Look.overBar : Look.greenDeep)
                            .frame(width: g.size.width * pct)
                    }
                }
                .frame(height: 8)
                .clipShape(Capsule())
                .padding(.top, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Look.card)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(goal > 0 ? "total screen time, \(Look.fmt(used)) of \(Look.fmt(goal)) today" : "total screen time, \(Look.fmt(used)) today")
        } else {
            NoDataNote()
        }
    }
}

/// Onboarding: their real daily average, what it adds up to, and Rilo's
/// suggestion. All worked out here (Rilo itself can't see the number).
struct WeekAverageView: View {
    let week: WeekAverage

    var body: some View {
        if let avg = week.dailyMinutes {
            let daysAYear = Int((avg * 365 / (60 * 24)).rounded())
            /* 16 waking hours a day, over the next 60 years */
            let years = 60 * min(avg / 60, 16) / 16
            let yearsText = (years * 2).rounded() / 2
            let suggest = max(30, ((avg / 2) / 30).rounded() * 30)
            VStack(spacing: 6) {
                Text(week.days >= 7 ? "your daily average, last 7 days" : "your daily average, last \(week.days) day\(week.days == 1 ? "" : "s")")
                    .font(Look.fredoka(16, 600))
                    .foregroundStyle(Look.ink2)
                Text(Look.fmt(avg))
                    .font(Look.fredoka(54, 700))
                    .foregroundStyle(Look.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("that's \(daysAYear) days a year. \(yearsText == yearsText.rounded() ? "\(Int(yearsText))" : String(format: "%.1f", yearsText)) years of your life at this rate.")
                    .font(Look.fredoka(16, 600))
                    .foregroundStyle(Look.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("rilo suggests about \(Look.fmt(suggest)).")
                    .font(Look.fredoka(16, 700))
                    .foregroundStyle(Look.greenDeep)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Look.card)
            .accessibilityElement(children: .combine)
        } else {
            NoDataNote()
                .multilineTextAlignment(.center)
        }
    }
}

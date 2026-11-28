import DeviceActivity
import SwiftUI
import CoreText

/// Target: RiloReport (Device Activity Report Extension),
/// bundle ID com.ethandunn.Rilo.RiloReport.
///
/// Home's "today" card, drawn by iOS from the phone's own Screen Time:
/// TOTAL screen time today (every app, not just the locked ones) against
/// the goal. Apple only lets this extension see the numbers; they never
/// reach Rilo itself, and nothing leaves the phone.
@main
struct RiloReportExtension: DeviceActivityReportExtension {
    init() {
        /* Rilo's font, bundled in this target too */
        for name in ["Fredoka-SemiBold", "Fredoka-Bold"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    var body: some DeviceActivityReportScene {
        TotalTodayReport { TotalTodayView(today: $0) }
    }
}

extension DeviceActivityReport.Context {
    /// the same name Home asks for (HomeView+Cards, RiloReportContext)
    static let totalToday = Self("rilo.totalToday")
}

struct TotalToday {
    var minutes: Double
    var goal: Double
}

struct TotalTodayReport: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context = .totalToday
    let content: (TotalToday) -> TotalTodayView

    func makeConfiguration(representing data: DeviceActivityResults<DeviceActivityData>) async -> TotalToday {
        var seconds: TimeInterval = 0
        for await d in data {
            for await segment in d.activitySegments { seconds += segment.totalActivityDuration }
        }
        /* the goal Rilo saved in the App Group (RiloShared.goalMins) */
        let goal = UserDefaults(suiteName: "group.com.ethandunn.Rilo")?.double(forKey: "rilo.goalMins") ?? 0
        return TotalToday(minutes: seconds / 60, goal: goal)
    }
}

/// Home's score card, the same look: "2h 10m of 3h today" and a bar.
struct TotalTodayView: View {
    let today: TotalToday

    private static let ink = Color(red: 0x12 / 255, green: 0x30 / 255, blue: 0x1A / 255)
    private static let ink2 = Color(red: 0x52 / 255, green: 0x71 / 255, blue: 0x5A / 255)
    private static let greenDeep = Color(red: 0x2E / 255, green: 0x8B / 255, blue: 0x3E / 255)
    private static let over = Color(red: 0xC2 / 255, green: 0x54 / 255, blue: 0x1F / 255)
    private static let overBar = Color(red: 0xD9 / 255, green: 0x64 / 255, blue: 0x3A / 255)

    var body: some View {
        let used = today.minutes
        let goal = today.goal
        let isOver = goal > 0 && used > goal
        let pct = goal > 0 ? min(1, used / goal) : 0

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Self.fmt(used))
                    .font(.custom("Fredoka-Bold", size: 34))
                    .foregroundStyle(isOver ? Self.over : Self.ink)
                Text(goal > 0 ? "of \(Self.fmt(goal)) today" : "today")
                    .font(.custom("Fredoka-SemiBold", size: 15))
                    .foregroundStyle(Self.ink2)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Self.ink.opacity(0.09))
                    Capsule().fill(isOver ? Self.overBar : Self.greenDeep)
                        .frame(width: g.size.width * pct)
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Self.fmt(used)) of \(Self.fmt(goal)) on your phone today")
    }

    /// Plan.fmtMins: "45m", "2h", "2h 10m"
    static func fmt(_ mins: Double) -> String {
        let m = Int(mins.rounded())
        if m < 60 { return "\(m)m" }
        return m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h \(m % 60)m"
    }
}

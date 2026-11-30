import SwiftUI

/// Onboarding, right after "what's your screen time right now?": what
/// their pick adds up to. Real math only, from the middle of the range
/// they picked (EstimateView.CHIPS: under 2h → 1.5h, 2-4h → 3h, 4-6h → 5h,
/// 6-8h → 7h, 8h+ → 9h):
///   days a year   = hours × 365 / 24, rounded
///   waking share  = hours / 16 waking hours, rounded to a whole percent
/// The 365-dot year fills exactly that many days.
struct LifeMathView: View {
    @Environment(AppState.self) private var state

    /// the hours their pick stands for (5h if they somehow got here without one)
    private var hours: Double { state.time.now > 0 ? state.time.now : 5 }

    static func daysAYear(_ hours: Double) -> Int { Int((hours * 365 / 24).rounded()) }
    static func wakingPct(_ hours: Double) -> Int { Int((hours / 16 * 100).rounded()) }
    /// "7 hours a day", "1.5 hours a day"
    static func hoursText(_ hours: Double) -> String {
        let n = hours == hours.rounded() ? String(Int(hours)) : String(format: "%.1f", hours)
        return "\(n) hours a day"
    }

    var body: some View {
        let days = Self.daysAYear(hours)
        GeometryReader { geo in
            let small = geo.size.height < 700
            ZStack {
                SkyView(hills: .low)
                VStack(spacing: small ? 10 : 14) {
                    BackButton { state.goTo(.hours, dir: .back) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 0)
                    RiloView(skin: AppState.OG_SKIN, mood: "letdown", size: small ? 90 : 120, talks: true)
                    Text("that's a lot of life. let's get some back.")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Self.hoursText(hours))
                        .font(.fredoka(small ? 36 : 42, 700))
                        .foregroundStyle(RC.ink)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 4) {
                        Text("that's \(days) days a year on your phone")
                            .font(.fredoka(19, 700))
                            .foregroundStyle(Color(hex: "#C2541F"))
                        Text("about \(Self.wakingPct(hours))% of your waking hours")
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    YearDots(filled: days)
                        .padding(.top, 4)
                    Text("each dot is a day. orange = on your phone.")
                        .font(.inter(12, 600))
                        .foregroundStyle(RC.ink2)
                    Spacer(minLength: 0)
                    PillButton(title: "continue", fill: RC.greenDeep, textColor: .white) {
                        state.lifeMathDone()
                    }
                }
                .padding(.top, WebLayout.top(56))
                .padding(.horizontal, 24)
                .padding(.bottom, WebLayout.bottom(34))
            }
        }
    }
}

/// A year as 365 dots (25 a row), the first `filled` of them orange.
struct YearDots: View {
    let filled: Int
    static let PER_ROW = 25

    var body: some View {
        Canvas { ctx, size in
            let rows = Int((365.0 / Double(Self.PER_ROW)).rounded(.up))
            let step = min(size.width / CGFloat(Self.PER_ROW), size.height / CGFloat(rows))
            let d = step * 0.72
            for i in 0..<365 {
                let x = CGFloat(i % Self.PER_ROW) * step + (step - d) / 2
                let y = CGFloat(i / Self.PER_ROW) * step + (step - d) / 2
                let c: Color = i < filled ? Color(hex: "#D9643A") : Color.rgba(18, 48, 26, 0.13)
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(c))
            }
        }
        .aspectRatio(CGFloat(Self.PER_ROW) / 15, contentMode: .fit)
        .frame(maxWidth: 320)
        .accessibilityElement()
        .accessibilityLabel("\(filled) of 365 days filled in")
    }
}

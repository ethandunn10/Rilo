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
    /// their range in words, never a made-up exact number:
    /// "under 2 hours a day", "about 5 hours a day", "8+ hours a day"
    static func hoursText(_ hours: Double) -> String {
        if hours < 2 { return "under 2 hours a day" }
        if hours > 8 { return "8+ hours a day" }
        let n = hours == hours.rounded() ? String(Int(hours)) : String(format: "%.1f", hours)
        return "about \(n) hours a day"
    }

    /// the end of their range the math is honest about: under 2h → "up
    /// to" 2h, 8h+ → "at least" 8h, the rest → "about" the middle
    static func mathHours(_ hours: Double) -> (hours: Double, word: String) {
        if hours < 2 { return (2, "up to") }
        if hours > 8 { return (8, "at least") }
        return (hours, "about")
    }

    var body: some View {
        let math = Self.mathHours(hours)
        let days = Self.daysAYear(math.hours)
        GeometryReader { geo in
            let small = geo.size.height < 700
            ZStack {
                SkyView(hills: .low)
                VStack(spacing: small ? 10 : 14) {
                    BackButton { state.goTo(.hours, dir: .back) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: 0)
                    RiloView(skin: AppState.OG_SKIN, mood: "letdown", size: small ? 90 : 120, talks: true)
                    Text(hours < 2 ? "let's keep it that way." : "that's a lot of life. let's get some back.")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.ink2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(Self.hoursText(hours))
                        .font(.fredoka(small ? 36 : 42, 700))
                        .foregroundStyle(RC.ink)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 4) {
                        Text("that's \(math.word) \(days) days a year on your phone")
                            .font(.fredoka(19, 700))
                            .foregroundStyle(Color(hex: "#C2541F"))
                        Text("\(math.word) \(Self.wakingPct(math.hours))% of your waking hours")
                            .font(.fredoka(16, 600))
                            .foregroundStyle(RC.ink2)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    /* a light card behind the year, so the bottom rows
                       stay readable where they sit on the hills (SE) */
                    VStack(spacing: 6) {
                        YearDots(filled: days)
                        Text("each dot is a day. orange = on your phone.")
                            .font(.inter(12, 600))
                            .foregroundStyle(RC.ink2)
                    }
                    .padding(small ? 8 : 10)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.85)))
                    .padding(.top, 4)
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

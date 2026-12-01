import SwiftUI

/// Progress.jsx's middle card: time you got back, the share-card button,
/// and this week's bars. The bars, the streak and the "times you said no"
/// are all scored against the DAILY GOAL (§8). Over-goal days stay grey;
/// the colour of a "good" day follows the app theme.
struct ProgressWeekCard: View {
    @Environment(AppState.self) private var state
    @Environment(\.riloTheme) private var theme

    /// BAR_COLOR: the gradient of a good day per theme, and its name
    static func barColor(_ id: String) -> (name: String, top: Color, bottom: Color) {
        switch id {
        case "bamboo": return ("green", Color(hex: "#9ED48C"), Color(hex: "#5FA552"))
        case "sakura": return ("pink", Color(hex: "#FFA9C6"), Color(hex: "#E9719B"))
        case "sunset": return ("orange", Color(hex: "#FFB347"), Color(hex: "#FF7A45"))
        case "snow": return ("blue", Color(hex: "#8FD0F5"), Color(hex: "#4A9BD6"))
        default: return ("green", Color(hex: "#4CC160"), Color(hex: "#2E8B3E"))
        }
    }

    /// monday-first labels under the bars, oldest day on the left
    static let DAY_LABELS = ["m", "t", "w", "t", "f", "s", "s"]
    static let DAY_NAMES = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    /// `today`: still running, so neither good nor bad yet (drawn neutral)
    struct Bar { var mins: Double; var goal: Double; var hit: Bool; var real: Bool; var today = false }

    /// only the daily limit is measured in minutes; open limit and block
    /// time days are just good or not (a dot each, no minute bars under
    /// an opens title)
    private var minuteBars: Bool { state.planRule.kind == "daily" }

    /// the bars end on today, so bar i is (6 - i) days ago: its real
    /// weekday (monday-first index into DAY_LABELS)
    static func dayIndex(_ i: Int, today: Date = Date()) -> Int {
        let day = Calendar.current.date(byAdding: .day, value: i - 6, to: today) ?? today
        return Addons.dayIndexOf(day)
    }

    /// the last six finished days, with today tacked on the end; days they
    /// haven't lived yet are left empty rather than invented
    private var weekBars: [Bar] {
        let goal = Double(state.appsGoalMins)
        /* each finished day was judged its plan's way when it ended (endDay) */
        let week = state.history.suffix(6).map { Bar(mins: $0.used, goal: $0.goal, hit: $0.hit, real: true) }
        let used = state.usedTotalToday
        let bars = Array((week + [Bar(mins: used, goal: goal, hit: false, real: true, today: true)]).suffix(7))
        let pad = Array(repeating: Bar(mins: 0, goal: goal, hit: false, real: false), count: max(0, 7 - bars.count))
        return pad + bars
    }

    private var kept: [Checkin] { state.checkins.filter { $0.gone != nil } }

    /// "this week · 2h a day on your apps" / "· 4 opens a day per app" /
    /// "· your blocked apps"
    private var weekTitle: String {
        switch state.planRule.kind {
        case "daily": return "this week · \(Plan.fmtMins(Double(state.appsGoalMins))) a day on your apps"
        case "blocktime": return "this week · your blocked apps"
        default: return "this week · \(state.planNumber("opens"))\(state.planOpensVary ? " in all" : " per app")"
        }
    }

    var body: some View {
        let bars = weekBars
        /* the tallest bar sets the scale, so a bad day doesn't clip */
        let tallest = max(Double(state.appsGoalMins), bars.map(\.mins).max() ?? 0, 1)
        /* today is still running: only finished days count as good */
        let goodDays = bars.dropLast().filter { $0.real && $0.hit }.count
        let finishedDays = bars.dropLast().filter(\.real).count
        let color = Self.barColor(theme.id)

        VStack(alignment: .leading, spacing: 10) {
            if !kept.isEmpty {
                let onTime = kept.filter { $0.over != true }.count
                note("check-ins: \(onTime) of \(kept.count) done on time.")
            }

            Button { state.go(.sharecard) } label: {
                Text("share your week")
                    .font(.fredoka(14, 600))
                    .foregroundStyle(RC.ink)
                    .padding(.horizontal, 14 + 2)
                    .frame(minHeight: 38)
                    .background(Capsule().fill(.white))
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            }
            .buttonStyle(.tap)
            .padding(.bottom, 6)

            HStack(alignment: .firstTextBaseline) {
                /* each plan says its own number (daily: minutes, opens:
                   opens, block time: no number) */
                Text(weekTitle)
                    .font(.fredoka(18, 600))
                Spacer(minLength: 4)
                Text(finishedDays == 0 ? "first day"
                     : state.planRule.kind == "daily" ? "\(goodDays) of \(finishedDays) days under"
                     : "\(goodDays) of \(finishedDays) good days")
                    .font(.fredoka(15, 600))
                    .foregroundStyle(ProgressScreenView.deepGreen)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(bars.enumerated()), id: \.offset) { i, b in
                    VStack(spacing: 6) {
                        if minuteBars {
                            WeekBar(good: b.real && b.hit && !b.today, neutral: b.today, top: color.top, bottom: color.bottom,
                                    height: b.real ? max(4, (b.mins / tallest * 96).rounded()) : 3,
                                    delay: 0.2 + Double(i) * 0.07)
                        } else {
                            /* open limit / block time: one dot a day, good or not */
                            WeekBar(good: b.real && b.hit && !b.today, neutral: b.today || !b.real,
                                    top: color.top, bottom: color.bottom, height: 26, width: 26,
                                    delay: 0.2 + Double(i) * 0.07)
                        }
                        Text(Self.DAY_LABELS[Self.dayIndex(i)])
                            .font(.fredoka(13, 600))
                            .foregroundStyle(RC.ink3)
                    }
                    /* "monday, 1 hour 20 minutes, under your limit" */
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.DAY_NAMES[Self.dayIndex(i)])
                    .accessibilityValue(a11yValue(b))
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: minuteBars ? 120 : 52, alignment: .bottom)
            .tourTarget("progress-week")

            Text(minuteBars
                 ? "\(color.name) bars = days under \(Plan.fmtMins(Double(state.appsGoalMins))) on your blocked apps. today counts when it ends."
                 : "\(color.name) dots = days you kept your plan. today counts when it ends.")
                .font(.inter(12, 600))
                .foregroundStyle(RC.ink3)
                .fixedSize(horizontal: false, vertical: true)
                /* room for the card's corner decoration: it never covers the words */
                .padding(.leading, ProgressCardDecor.textInset(theme.id).leading)
                .padding(.trailing, ProgressCardDecor.textInset(theme.id).trailing)
        }
        .padding(.vertical, 14 + 2)   // css border sits outside the padding
        .padding(.horizontal, 16 + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(radius: 26, drop: 4)
        .overlay { ProgressCardDecor(theme: theme.id) }
    }

    /// "1 hour 20 minutes, under your limit" / "kept your plan" / "today, still going"
    private func a11yValue(_ b: Bar) -> String {
        if !b.real { return "no data yet" }
        if b.today { return minuteBars ? "\(A11ySpeak.mins(b.mins)) so far, today counts when it ends" : "today counts when it ends" }
        if minuteBars { return "\(A11ySpeak.mins(b.mins)), \(b.hit ? "under your limit" : "over your limit")" }
        return b.hit ? "kept your plan" : "went over"
    }

    private func note(_ s: String) -> some View {
        Text(s)
            .font(.inter(13, 700))
            .foregroundStyle(RC.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 4)
    }
}

/// one plain bar, growing up from the bottom
/// (`grow .7s <delay> cubic-bezier(.2,.8,.3,1) both`)
private struct WeekBar: View {
    let good: Bool
    /// today (still running) or a day with no data: neither good nor bad
    var neutral = false
    let top: Color
    let bottom: Color
    let height: CGFloat
    /// a fixed width makes it a dot (open limit / block time)
    var width: CGFloat? = nil
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var fill: AnyShapeStyle {
        if good { return AnyShapeStyle(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)) }
        return AnyShapeStyle(Color.rgba(18, 48, 26, neutral ? 0.06 : 0.15))
    }

    var body: some View {
        RoundedRectangle(cornerRadius: width.map { $0 / 2 } ?? 10, style: .continuous)
            .fill(fill)
            .overlay {
                if neutral {
                    RoundedRectangle(cornerRadius: width.map { $0 / 2 } ?? 10, style: .continuous)
                        .strokeBorder(Color.rgba(18, 48, 26, 0.18), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                }
            }
            .frame(width: width, height: height)
            .frame(maxWidth: .infinity)
            .scaleEffect(x: 1, y: shown || reduce ? 1 : 0.001, anchor: .bottom)
            .onAppear {
                withAnimation(.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.7).delay(delay)) { shown = true }
            }
    }
}

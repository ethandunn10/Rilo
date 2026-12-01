import SwiftUI

/// Progress.jsx's middle card: time you got back, the share-card button,
/// and this week's bars. The bars, the streak and the "times you said no"
/// are all scored against the DAILY GOAL (§8). The week is the real
/// calendar week, sunday → saturday (AppState.weekSlots). Over days are dark
/// grey, days with no result pale, today an outline; the colour of a "good"
/// day follows the app theme.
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

    /// sunday → saturday, by real dates (AppState.weekSlots)
    static let DAY_LABELS = WeekSlot.LABELS
    static let DAY_NAMES = WeekSlot.NAMES

    /// how a day is drawn:
    ///   good    ended and kept its plan (history `hit`): the theme colour
    ///   over    ended and went over: the darker grey
    ///   today   still running: an outline, judged when it ends
    ///   blank   a day to come, a skipped day, or before they started Rilo
    enum Look { case good, over, today, blank }

    struct Bar {
        var slot: WeekSlot
        var mins: Double
        var look: Look
    }

    /// only the daily limit is measured in minutes; open limit and block
    /// time days are just good or not (a dot each, no minute bars under
    /// an opens title)
    private var minuteBars: Bool { state.planRule.kind == "daily" }

    /// this calendar week; each finished day was judged its plan's way when
    /// it ended (endDay), days with no result are left blank, not invented
    private var weekBars: [Bar] {
        state.thisWeek.map { slot -> Bar in
            /* (the daily limit counts the blocked apps only, like finished days) */
            if slot.isToday {
                return Bar(slot: slot, mins: state.planRule.kind == "daily" ? state.blockedUsedToday : state.usedTotalToday, look: .today)
            }
            guard let log = slot.log else { return Bar(slot: slot, mins: 0, look: .blank) }
            return Bar(slot: slot, mins: log.used, look: log.hit ? .good : .over)
        }
    }

    /// "first day" only before Rilo has ever closed a day; then "2 of 3
    /// days under" for this week's finished days
    private func weekScore(good: Int, finished: Int) -> String {
        if state.history.isEmpty { return "first day" }
        /* sunday: a fresh week; midweek after days away: nothing to score yet */
        if finished == 0 { return state.thisWeek.first?.isToday == true ? "new week" : "no days yet" }
        let days = finished == 1 ? "day" : "days"
        return state.planRule.kind == "daily" ? "\(good) of \(finished) \(days) under"
                                              : "\(good) of \(finished) good \(days)"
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
        /* today is still running: only finished days count */
        let goodDays = bars.filter { $0.look == .good }.count
        let finishedDays = bars.filter { $0.look == .good || $0.look == .over }.count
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
                Text(weekScore(good: goodDays, finished: finishedDays))
                    .font(.fredoka(15, 600))
                    .foregroundStyle(ProgressScreenView.deepGreen)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(bars.enumerated()), id: \.offset) { i, b in
                    VStack(spacing: 6) {
                        if minuteBars {
                            WeekBar(look: b.look, top: color.top, bottom: color.bottom,
                                    height: b.look == .blank ? 3 : max(4, (b.mins / tallest * 96).rounded()),
                                    delay: 0.2 + Double(i) * 0.07)
                        } else {
                            /* open limit / block time: one dot a day, good or not */
                            WeekBar(look: b.look, top: color.top, bottom: color.bottom, height: 26, width: 26,
                                    delay: 0.2 + Double(i) * 0.07)
                        }
                        Text(Self.DAY_LABELS[b.slot.index])
                            .font(.fredoka(13, b.slot.isToday ? 700 : 600))
                            .foregroundStyle(b.slot.isToday ? RC.ink : RC.ink3)
                    }
                    /* "monday, 1 hour 20 minutes, under your limit" */
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(b.slot.isToday ? "today, \(Self.DAY_NAMES[b.slot.index])" : Self.DAY_NAMES[b.slot.index])
                    .accessibilityValue(a11yValue(b))
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: minuteBars ? 120 : 52, alignment: .bottom)
            .tourTarget("progress-week")

            Text(minuteBars
                 ? "\(color.name) = under \(Plan.fmtMins(Double(state.appsGoalMins))) on your blocked apps. dark grey = over. today counts when it ends."
                 : "\(color.name) = kept your plan. dark grey = went over. today counts when it ends.")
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
        switch b.look {
        case .blank:
            if b.slot.future { return "not here yet" }
            return b.slot.beforeStart ? "before you started rilo" : "no data for this day"
        case .today:
            return minuteBars ? "\(A11ySpeak.mins(b.mins)) so far, today counts when it ends" : "today counts when it ends"
        case .good, .over:
            let hit = b.look == .good
            if minuteBars { return "\(A11ySpeak.mins(b.mins)), \(hit ? "under your limit" : "over your limit")" }
            return hit ? "kept your plan" : "went over"
        }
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
    let look: ProgressWeekCard.Look
    let top: Color
    let bottom: Color
    let height: CGFloat
    /// a fixed width makes it a dot (open limit / block time)
    var width: CGFloat? = nil
    let delay: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var fill: AnyShapeStyle {
        switch look {
        case .good: return AnyShapeStyle(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
        case .over: return AnyShapeStyle(Color.rgba(18, 48, 26, 0.28))
        /* today: just the outline */
        case .today: return AnyShapeStyle(Color.clear)
        /* not there yet: a pale blank */
        case .blank: return AnyShapeStyle(Color.rgba(18, 48, 26, 0.07))
        }
    }

    var body: some View {
        RoundedRectangle(cornerRadius: width.map { $0 / 2 } ?? 10, style: .continuous)
            .fill(fill)
            .overlay {
                if look == .today {
                    RoundedRectangle(cornerRadius: width.map { $0 / 2 } ?? 10, style: .continuous)
                        .strokeBorder(Color.rgba(18, 48, 26, 0.45), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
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

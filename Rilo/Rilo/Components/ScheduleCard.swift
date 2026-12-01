import SwiftUI

/// Port of app/src/components/ScheduleCard.jsx: bedtime, school mode and
/// focus blocks. All three lock the same set of apps (blocked and limited
/// go away, always-allowed never do, the emergency pass works through all
/// of it, §14). None is location-based: they're all just windows.
///
/// The web's `style` is the container (You.jsx's `card(delay)`): the caller
/// wraps this view in it. `spacing` is that container's gap (10).
/// `dataTourTarget` = `data-tour-target`.
struct ScheduleCard: View {
    var dataTourTarget: String? = nil
    @Binding var bedtime: Bedtime
    @Binding var school: School
    @Binding var focus: FocusBlock
    var spacing: CGFloat = 10
    /// strict mode is on: turning a window off or making it shorter waits
    /// 24 hours (AppState.setBedtime / setSchool); turning one on or making
    /// it longer is instant. A running focus block can't be ended early.
    var strictLock = false
    @Environment(AppState.self) private var state
    /// the change strict mode is holding back (shown, with "cancel change")
    @State private var wait = AppState.ScheduleWait()

    static let DAY_NAME = ["mon": "monday", "tue": "tuesday", "wed": "wednesday", "thu": "thursday",
                           "fri": "friday", "sat": "saturday", "sun": "sunday"]
    static let DAY_LABEL = ["mon": "m", "tue": "t", "wed": "w", "thu": "t", "fri": "f", "sat": "s", "sun": "s"]
    /// a focus block is "lock it for the next N minutes", from now
    static let FOCUS_LENGTHS = [30, 45, 60, 90]

    static func endsIn(_ mins: Int) -> String {
        let d = Date().addingTimeInterval(Double(mins) * 60)
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// what they picked: a change that's waiting shows as picked
    private var shownBed: Bedtime { wait.bedtime ?? bedtime }
    private var shownSchool: School { wait.school ?? school }
    /// strict mode and a focus block running: it ends on its own
    private var focusStuck: Bool { strictLock && focus.active() }

    private func commitBed(_ b: Bedtime) {
        state.setBedtime(b)
        wait = state.scheduleWait
    }

    private func commitSchool(_ s: School) {
        state.setSchool(s)
        wait = state.scheduleWait
    }

    private func toggleDay(_ d: String) {
        var next = shownSchool
        next.days = next.days.contains(d) ? next.days.filter { $0 != d } : next.days + [d]
        commitSchool(next)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            /* bedtime */
            row("bedtime mode", "your apps lock at night, till morning.",
                on: shownBed.on, label: "bedtime mode") {
                var b = shownBed
                b.on.toggle()
                commitBed(b)
            }

            if shownBed.on {
                window(from: Binding(get: { shownBed.from }, set: { v in var b = shownBed; b.from = v; commitBed(b) }),
                       to: Binding(get: { shownBed.to }, set: { v in var b = shownBed; b.to = v; commitBed(b) }))
                if let bad = Self.windowProblem(shownBed.from, shownBed.to, mustEndAfterStart: false) { note(bad) }
            }
            if let next = wait.bedtime {
                waitNote(next.on ? "the new bedtime starts in \(StrictCard.leftText(wait.bedtimeAt))."
                                 : "bedtime mode turns off in \(StrictCard.leftText(wait.bedtimeAt)).",
                         which: "bedtime")
            }

            divider

            /* school */
            row("school mode", "your apps lock on school days, at the times you set.",
                on: shownSchool.on, label: "school mode") {
                var s = shownSchool
                s.on.toggle()
                commitSchool(s)
            }

            if shownSchool.on {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 5) {
                        ForEach(Addons.SCHOOL_DAYS, id: \.self) { d in
                            let on = shownSchool.days.contains(d)
                            Button { toggleDay(d) } label: {
                                Text((Self.DAY_LABEL[d] ?? "").uppercased())
                                    .font(.fredoka(14, 600))
                                    .foregroundStyle(on ? Color.white : RC.ink)
                                    .frame(maxWidth: .infinity, minHeight: 38)
                                    .background(Capsule().fill(on ? RC.ink : Color.white.opacity(0.9)))
                                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                            }
                            .buttonStyle(.tap)
                            .accessibilityLabel(Self.DAY_NAME[d] ?? d)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    window(from: Binding(get: { shownSchool.from }, set: { v in var s = shownSchool; s.from = v; commitSchool(s) }),
                           to: Binding(get: { shownSchool.to }, set: { v in var s = shownSchool; s.to = v; commitSchool(s) }))
                    if shownSchool.days.isEmpty { note("pick at least 1 school day.") }
                    if let bad = Self.windowProblem(shownSchool.from, shownSchool.to, mustEndAfterStart: true) { note(bad) }
                }
            }
            if let next = wait.school {
                waitNote(next.on ? "the new school hours start in \(StrictCard.leftText(wait.schoolAt))."
                                 : "school mode turns off in \(StrictCard.leftText(wait.schoolAt)).",
                         which: "school")
            }

            divider

            /* focus block: the one you start yourself, right now */
            row("focus block",
                focus.active() ? "on till \(Addons.fmtClock(focus.until)). apps locked." : "lock your apps for a while, starting now.",
                on: focus.active(), label: "focus block", locked: focusStuck) {
                if focusStuck { return }
                focus = focus.active() ? FocusBlock(on: false, until: "") : FocusBlock.starting(45)
                state.syncScreenTime()
            }

            if !focus.active() {
                HStack(spacing: 5) {
                    ForEach(Self.FOCUS_LENGTHS, id: \.self) { m in
                        Button {
                            focus = FocusBlock.starting(m)
                            state.syncScreenTime()
                        } label: {
                            Text("\(m) min")
                                .font(.fredoka(14, 600))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .foregroundStyle(RC.ink)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(Capsule().fill(Color.white.opacity(0.9)))
                                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
                        }
                        .buttonStyle(.tap)
                        .accessibilityLabel("focus for \(m) minutes")
                    }
                }
            }

            if strictLock && (shownBed.on || shownSchool.on || focus.active()) {
                note(focusStuck ? "strict mode: your focus block ends on its own. more lock time is instant, less waits 24 h."
                                : "strict mode: more lock time is instant, less waits 24 h.")
            }

            if bedtime.on || school.on || focus.active() {
                Text("always-allowed apps and your emergency pass still work"
                     + (bedtime.on ? ", even after \(Addons.fmtClock(bedtime.from))" : "") + ".")
                    .font(.inter(12, 600))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(RC.ink)
        .tourTarget(dataTourTarget)
        .onAppear {
            state.landScheduleWait()
            wait = state.scheduleWait
        }
    }

    /// what's wrong with a window's times, in plain words (nil = fine)
    static func windowProblem(_ from: String, _ to: String, mustEndAfterStart: Bool) -> String? {
        if Addons.toMins(from) == Addons.toMins(to) { return "pick two different times." }
        if mustEndAfterStart && Addons.toMins(to) < Addons.toMins(from) { return "school has to end after it starts." }
        if Addons.windowLength(from, to) < Addons.MIN_WINDOW_MINS { return "make it at least \(Addons.MIN_WINDOW_MINS) min long." }
        return nil
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.inter(13, 600))
            .foregroundStyle(RC.ink2)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// strict mode is holding a change back: when it lands, and a way to drop it
    private func waitNote(_ text: String, which: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            note("strict mode: " + text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                state.cancelScheduleWait(which)
                wait = state.scheduleWait
            } label: {
                Text("cancel change")
                    .font(.fredoka(14, 600))
                    .lineLimit(1)
                    .foregroundStyle(RC.ink)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(Capsule().fill(Color.white.opacity(0.9)))
                    .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
            }
            .buttonStyle(.tap)
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.rgba(18, 48, 26, 0.12)).frame(height: 1)
    }

    private func row(_ title: String, _ sub: String, on: Bool, label: String, locked: Bool = false,
                     tap: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.fredoka(19, 600))
                    .accessibilityAddTraits(.isHeader)
                Text(sub)
                    .font(.inter(13, 600))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ScheduleToggle(on: on, label: label, onTap: tap)
                .opacity(locked ? 0.5 : 1)
                .accessibilityHint(locked ? "strict mode is on" : "")
        }
    }

    private func window(from: Binding<String>, to: Binding<String>) -> some View {
        HStack(spacing: 8) {
            TimeField(value: from, a11y: "from")
            Text("to").font(.inter(13, 700)).foregroundStyle(RC.ink2)
                .accessibilityHidden(true)
            TimeField(value: to, a11y: "to")
        }
    }
}

/// ScheduleCard.jsx `Toggle`: the 62x34 switch
struct ScheduleToggle: View {
    let on: Bool
    let label: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Circle()
                .fill(on ? Color.white : RC.ink)
                .frame(width: 24, height: 24)
                .padding(.horizontal, 3 + 2)
                .frame(width: 62, height: 34, alignment: on ? .trailing : .leading)
                .background(Capsule().fill(on ? RC.ink : Color.white.opacity(0.9)))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 2))
        }
        .buttonStyle(.tap)
        .accessibilityLabel(label)
        .accessibilityValue(on ? "on" : "off")
        .accessibilityAddTraits(.isToggle)
    }
}

/// ScheduleCard.jsx `timeInput` (`<input type="time">`, "HH:MM"). Shows the
/// time the way the browser's field does ("10:30 PM"); tapping it opens the
/// system time picker, which sits invisibly on top.
private struct TimeField: View {
    @Binding var value: String
    var a11y = "time"

    private var date: Binding<Date> {
        Binding(get: {
            let p = value.split(separator: ":").compactMap { Int($0) }
            return Calendar.current.date(bySettingHour: p.first ?? 0, minute: p.count > 1 ? p[1] : 0,
                                         second: 0, of: Date()) ?? Date()
        }, set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            value = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        })
    }

    /// "10:00pm", like every other time in the app
    private var shown: String { Addons.fmtClock(value) }

    var body: some View {
        Text(shown)
            .font(.fredoka(15, 600))
            .foregroundStyle(RC.ink)
            .accessibilityHidden(true)   // the picker on top reads the time
            .padding(.horizontal, 10 + 2)
            .frame(maxWidth: .infinity, minHeight: 42, maxHeight: 42, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
            .overlay {
                DatePicker("", selection: date, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .accessibilityLabel(a11y)
                    .scaleEffect(x: 1.6, y: 1.2)
                    .opacity(0.02)
            }
    }
}

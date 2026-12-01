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
    /// strict mode is on: loosening waits, so a window that was on when
    /// strict was can't be turned off or changed here (turning one ON is
    /// tightening, always fine)
    var strictLock = false
    @State private var lockedBed = false
    @State private var lockedSchool = false
    @State private var lockedFocus = false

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

    private func toggleDay(_ d: String) {
        var next = school
        next.days = next.days.contains(d) ? next.days.filter { $0 != d } : next.days + [d]
        school = next
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            /* bedtime */
            row("bedtime mode", "rilo sleeps, your apps lock till morning.",
                on: bedtime.on, label: "bedtime mode", locked: lockedBed && bedtime.on) {
                if lockedBed && bedtime.on { return }
                bedtime.on.toggle()
            }

            if bedtime.on {
                window(from: $bedtime.from, to: $bedtime.to)
                    .disabled(lockedBed)
                    .opacity(lockedBed ? 0.6 : 1)
            }

            divider

            /* school */
            row("school mode", "locks your apps at the times you set.",
                on: school.on, label: "school mode", locked: lockedSchool && school.on) {
                if lockedSchool && school.on { return }
                school.on.toggle()
            }

            if school.on {
                VStack(spacing: 8) {
                    HStack(spacing: 5) {
                        ForEach(Addons.SCHOOL_DAYS, id: \.self) { d in
                            let on = school.days.contains(d)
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
                    window(from: $school.from, to: $school.to)
                }
                .disabled(lockedSchool)
                .opacity(lockedSchool ? 0.6 : 1)
            }

            divider

            /* focus block: the one you start yourself, right now */
            row("focus block",
                focus.active() ? "on till \(Addons.fmtClock(focus.until)). apps locked." : "lock your apps for a while, starting now.",
                on: focus.active(), label: "focus block", locked: lockedFocus && focus.active()) {
                if lockedFocus && focus.active() { return }
                focus = focus.active() ? FocusBlock(on: false, until: "") : FocusBlock.starting(45)
            }

            if !focus.active() {
                HStack(spacing: 5) {
                    ForEach(Self.FOCUS_LENGTHS, id: \.self) { m in
                        Button { focus = FocusBlock.starting(m) } label: {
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

            if (lockedBed && bedtime.on) || (lockedSchool && school.on) || (lockedFocus && focus.active()) {
                Text("strict mode: you can add locks, not take them off.")
                    .font(.inter(13, 600))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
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
        /* what was on when strict mode was: those stay put till it's off */
        .onChange(of: strictLock, initial: true) { _, on in
            lockedBed = on && bedtime.on
            lockedSchool = on && school.on
            lockedFocus = on && focus.active()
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

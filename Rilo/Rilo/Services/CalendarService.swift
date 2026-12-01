import EventKit
import Foundation

/// The ONE seam for reading the user's calendar.
///
/// - `EventKitCalendarService` (the default): Apple's EventKit. One "allow"
///   reads every calendar on the phone, so Google, Outlook, Yahoo, iCloud...
///   all come along whenever that account is added in iPhone Settings ▸
///   Calendar ▸ Accounts. Rilo reads it, and changes an event or reminder
///   ONLY when they tell him to ("move my aligners to 10") or edit it on
///   the Plan tab: today's one, in place. A delete only after they say yes.
///   Free, no account, no API key, nothing leaves the phone.
/// - `DemoCalendarService`: the fixed week in MockAI.DEMO_CALENDAR (no
///   iOS prompt). Used by the DEBUG screenshot seeds and the self/flow
///   checks.
///
/// AppState keeps what was read in `calendarEvents` (not saved; reloaded on
/// launch and whenever the app comes back to the front).
@MainActor
protocol CalendarService: AnyObject {
    /// true → the fake sheet and the demo week
    var isDemo: Bool { get }
    /// already allowed (so a reload can go ahead without asking)
    var hasAccess: Bool { get }
    /// the real iOS prompt. nil = they said no (or said no before).
    func requestAccess() async -> CalendarGrant?
    /// the next 7 days, from every calendar, starting today
    func loadWeek() -> [CalendarEvent]
    /// Reminders: allowed?
    var hasRemindersAccess: Bool { get }
    func requestRemindersAccess() async -> Bool
    /// the not-done reminders due today
    func loadRemindersToday() async -> [TodayItem]
    /// move one event (its EventKit id) to start at `start`, keeping its
    /// length. false = couldn't (no access, gone, iOS said no).
    func moveEvent(_ id: String, to start: Date) -> Bool
    /// move one reminder's due time (its calendarItemIdentifier)
    func moveReminder(_ id: String, to start: Date) -> Bool
    /// delete today's occurrence of an event / a reminder (false = iOS
    /// said no, or it's read-only)
    func deleteEvent(_ id: String) -> Bool
    func deleteReminder(_ id: String) -> Bool
    /// change today's occurrence of an event in place: title (nil = keep
    /// its real title), start, end (nil = keep its length). The SAME
    /// event, never a copy.
    func updateEvent(_ id: String, title: String?, start: Date, end: Date?) -> Bool
    /// today's event is an invite someone else sent: only they can move,
    /// change or delete it (iOS saves it on the phone, then the calendar
    /// server puts it back)
    func isOthersInvite(_ id: String) -> Bool
    /// change a reminder in place: title (nil = keep it), and its due time
    /// (nil = keep it)
    func updateReminder(_ id: String, title: String?, due: Date?) -> Bool
}

/// Changing one day of a repeating event can give that day a new EventKit
/// id (iOS splits it off the series). old id → new id, so the "sync my
/// calendar" baseline swaps it (AppState.calendarWatchNote) instead of
/// later saying "removed practice, added practice".
@MainActor enum CalendarIdChange {
    static var renamed: [String: String] = [:]
}

/// what an "allow" found
nonisolated struct CalendarGrant: Equatable, Sendable {
    /// the accounts the calendars live in ("iCloud", "Gmail", "Outlook")
    var sources: [String]
}

// MARK: - demo

final class DemoCalendarService: CalendarService {
    let isDemo = true
    var hasAccess: Bool { true }
    /// the demo week (checks add today's events and turn writing off)
    var week = MockAI.DEMO_CALENDAR
    var reminders: [TodayItem] = []
    var remindersAccess = false
    /// false = acts like iOS said no to a change
    var writable = true
    func requestAccess() async -> CalendarGrant? { CalendarGrant(sources: []) }
    func loadWeek() -> [CalendarEvent] { week }
    var hasRemindersAccess: Bool { remindersAccess }
    func requestRemindersAccess() async -> Bool { remindersAccess }
    func loadRemindersToday() async -> [TodayItem] { reminders }
    func isOthersInvite(_ id: String) -> Bool { false }
    func moveEvent(_ id: String, to start: Date) -> Bool {
        guard writable, let i = week.firstIndex(where: { $0.id == id }) else { return false }
        let old = week[i]
        let at = TodayItem.hhmm(start)
        if let end = old.end {
            let len = Addons.toMins(end) - Addons.toMins(old.at)
            week[i].end = PlanTell.hhmm(Addons.toMins(at) + max(0, len))
        }
        week[i].at = at
        return true
    }
    func moveReminder(_ id: String, to start: Date) -> Bool {
        guard writable, remindersAccess, let i = reminders.firstIndex(where: { $0.id == "rem-" + id }) else { return false }
        reminders[i].start = TodayItem.hhmm(start)
        return true
    }
    func deleteEvent(_ id: String) -> Bool {
        guard writable, let i = week.firstIndex(where: { $0.id == id }) else { return false }
        week.remove(at: i)
        return true
    }
    func deleteReminder(_ id: String) -> Bool {
        guard writable, remindersAccess, let i = reminders.firstIndex(where: { $0.id == "rem-" + id }) else { return false }
        reminders.remove(at: i)
        return true
    }
    func updateEvent(_ id: String, title: String?, start: Date, end: Date?) -> Bool {
        guard writable, let i = week.firstIndex(where: { $0.id == id }) else { return false }
        let old = week[i]
        let at = TodayItem.hhmm(start)
        if let end { week[i].end = TodayItem.hhmm(end) }
        else if let e = old.end { week[i].end = PlanTell.hhmm(Addons.toMins(at) + max(0, Addons.toMins(e) - Addons.toMins(old.at))) }
        week[i].at = at
        if let title { week[i].title = title }
        return true
    }
    func updateReminder(_ id: String, title: String?, due: Date?) -> Bool {
        guard writable, remindersAccess, let i = reminders.firstIndex(where: { $0.id == "rem-" + id }) else { return false }
        if let title { reminders[i].title = title }
        if let due { reminders[i].start = TodayItem.hhmm(due) }
        return true
    }
}

// MARK: - real (EventKit)

final class EventKitCalendarService: CalendarService {
    let isDemo = false
    private let store = EKEventStore()

    var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func requestAccess() async -> CalendarGrant? {
        let granted: Bool
        do { granted = try await store.requestFullAccessToEvents() } catch { granted = false }
        guard granted else { return nil }
        /* the store caches from before the allow; start fresh */
        store.reset()
        return CalendarGrant(sources: sourceNames())
    }

    func loadWeek() -> [CalendarEvent] {
        guard hasAccess else { return [] }
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        guard let end = cal.date(byAdding: .day, value: 7, to: start) else { return [] }
        let pred = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: pred)
            /* today's too when it started before midnight and runs into
               today; never a cancelled one or one they said no to */
            .filter { !$0.isAllDay && $0.endDate > start && $0.status != .canceled && !Self.declined($0) }
            .sorted { $0.startDate < $1.startDate }
            .map { e in
                var ev = CalendarMapping.event(title: e.title ?? "", start: max(e.startDate, start), calendar: cal)
                if let end = e.endDate { ev.end = TodayItem.hhmm(end) }
                ev.repeats = e.hasRecurrenceRules
                ev.id = e.eventIdentifier
                return ev
            }
    }

    /// they said no to this invite
    private static func declined(_ e: EKEvent) -> Bool {
        e.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false
    }

    /// today's occurrence of this event. A repeating event that has no
    /// occurrence today is NOT looked up by id (that gives the series'
    /// first one, and changing it would change the wrong day).
    /// Rilo may change this event: its calendar allows it AND it isn't
    /// someone else's invite (the server would undo the change)
    private func editable(_ e: EKEvent) -> Bool {
        guard e.calendar.allowsContentModifications else { return false }
        if e.hasAttendees, let org = e.organizer, !org.isCurrentUser { return false }
        return true
    }

    func isOthersInvite(_ id: String) -> Bool {
        let cal = Calendar.current
        let day0 = cal.startOfDay(for: Date())
        guard hasAccess, let day1 = cal.date(byAdding: .day, value: 1, to: day0),
              let e = todays(id, day0: day0, day1: day1), e.hasAttendees, let org = e.organizer else { return false }
        return !org.isCurrentUser
    }

    private func todays(_ id: String, day0: Date, day1: Date) -> EKEvent? {
        if let e = store.events(matching: store.predicateForEvents(withStart: day0, end: day1, calendars: nil))
            .first(where: { $0.eventIdentifier == id }) { return e }
        guard let e = store.event(withIdentifier: id), !e.hasRecurrenceRules,
              e.endDate > day0, e.startDate < day1 else { return nil }
        return e
    }

    var hasRemindersAccess: Bool { EKEventStore.authorizationStatus(for: .reminder) == .fullAccess }

    func requestRemindersAccess() async -> Bool {
        do { return try await store.requestFullAccessToReminders() } catch { return false }
    }

    func loadRemindersToday() async -> [TodayItem] {
        guard hasRemindersAccess else { return [] }
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? Date()
        let pred = store.predicateForIncompleteReminders(withDueDateStarting: start, ending: end, calendars: nil)
        let found: [EKReminder] = await withCheckedContinuation { cont in
            store.fetchReminders(matching: pred) { cont.resume(returning: $0 ?? []) }
        }
        return found.compactMap { r in
            let title = (r.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }
            let due = r.dueDateComponents.flatMap { cal.date(from: $0) }
            let hasTime = r.dueDateComponents?.hour != nil
            return TodayItem(id: "rem-" + r.calendarItemIdentifier, title: title.lowercased(),
                             start: hasTime ? due.map(TodayItem.hhmm) : nil, end: nil, source: .reminder)
        }
    }

    func moveEvent(_ id: String, to start: Date) -> Bool {
        /* TODAY's occurrence, edited in place. event(withIdentifier:) gives
           the FIRST event of a repeating series, so moving that one made a
           second copy today and left the 9:30pm one where it was. */
        let cal = Calendar.current
        let day0 = cal.startOfDay(for: start)
        guard hasAccess, let day1 = cal.date(byAdding: .day, value: 1, to: day0) else { return false }
        guard let e = todays(id, day0: day0, day1: day1), editable(e) else { return false }
        let len = e.endDate.timeIntervalSince(e.startDate)
        e.startDate = start
        e.endDate = start.addingTimeInterval(max(0, len))
        /* a repeating event: only today's one moves */
        do { try store.save(e, span: .thisEvent, commit: true) } catch { return false }
        let newId = e.eventIdentifier ?? id
        if newId != id { CalendarIdChange.renamed[id] = newId }
        /* read it back: "moved" only when the calendar really has it there */
        store.refreshSourcesIfNecessary()
        /* not found again (a repeating event's id can change): iOS took the
           save, so it moved. Only "no" when we SEE it at the old time */
        guard let check = todays(newId, day0: day0, day1: day1) else { return true }
        return abs(check.startDate.timeIntervalSince(start)) < 60
    }

    func moveReminder(_ id: String, to start: Date) -> Bool {
        guard hasRemindersAccess, let r = store.calendarItem(withIdentifier: id) as? EKReminder,
              r.calendar.allowsContentModifications else { return false }
        let oldDue = r.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
        r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: start)
        /* its alert moves with it (or it still buzzes at the old time) */
        if let oldDue, let alarms = r.alarms {
            let shift = start.timeIntervalSince(oldDue)
            for a in alarms { if let d = a.absoluteDate { a.absoluteDate = d.addingTimeInterval(shift) } }
        }
        do { try store.save(r, commit: true) } catch { return false }
        return true
    }

    func deleteEvent(_ id: String) -> Bool {
        /* TODAY's occurrence only (a repeating event keeps the others) */
        let cal = Calendar.current
        let day0 = cal.startOfDay(for: Date())
        guard hasAccess, let day1 = cal.date(byAdding: .day, value: 1, to: day0) else { return false }
        let today = store.events(matching: store.predicateForEvents(withStart: day0, end: day1, calendars: nil))
            .first { $0.eventIdentifier == id }
        guard let e = today, editable(e) else { return false }
        do { try store.remove(e, span: .thisEvent, commit: true) } catch { return false }
        /* read it back: "deleted" only when today doesn't have it any more */
        store.refreshSourcesIfNecessary()
        return todays(id, day0: day0, day1: day1) == nil
    }

    func deleteReminder(_ id: String) -> Bool {
        guard hasRemindersAccess, let r = store.calendarItem(withIdentifier: id) as? EKReminder,
              r.calendar.allowsContentModifications else { return false }
        do { try store.remove(r, commit: true) } catch { return false }
        return true
    }

    func updateEvent(_ id: String, title: String?, start: Date, end: Date?) -> Bool {
        /* TODAY's occurrence, edited in place (like moveEvent) */
        let cal = Calendar.current
        let day0 = cal.startOfDay(for: start)
        guard hasAccess, let day1 = cal.date(byAdding: .day, value: 1, to: day0) else { return false }
        guard let e = todays(id, day0: day0, day1: day1), editable(e) else { return false }
        let len = e.endDate.timeIntervalSince(e.startDate)
        /* the real title only changes when they changed it */
        if let title { e.title = title }
        e.startDate = start
        e.endDate = end.flatMap { $0 > start ? $0 : nil } ?? start.addingTimeInterval(max(0, len))
        do { try store.save(e, span: .thisEvent, commit: true) } catch { return false }
        let newId = e.eventIdentifier ?? id
        if newId != id { CalendarIdChange.renamed[id] = newId }
        /* read it back, like moveEvent: "no" only when we see it unchanged */
        store.refreshSourcesIfNecessary()
        guard let check = todays(newId, day0: day0, day1: day1) else { return true }
        return abs(check.startDate.timeIntervalSince(start)) < 60
    }

    func updateReminder(_ id: String, title: String?, due: Date?) -> Bool {
        guard hasRemindersAccess, let r = store.calendarItem(withIdentifier: id) as? EKReminder,
              r.calendar.allowsContentModifications else { return false }
        if let title { r.title = title }
        if let due {
            let oldDue = r.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
            r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
            if let oldDue, let alarms = r.alarms {
                let shift = due.timeIntervalSince(oldDue)
                for a in alarms { if let d = a.absoluteDate { a.absoluteDate = d.addingTimeInterval(shift) } }
            }
        }
        do { try store.save(r, commit: true) } catch { return false }
        return true
    }

    /// the accounts behind the calendars, e.g. ["Gmail", "iCloud"]
    private func sourceNames() -> [String] {
        var seen: [String] = []
        for c in store.calendars(for: .event) {
            let t = c.source.title.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty && !seen.contains(t) { seen.append(t) }
        }
        return seen
    }
}

/// EKEvent → CalendarEvent, in DEMO_CALENDAR's shape: day "mon"…"sun",
/// at "HH:MM" (24h), lowercase title, kind for MockAI.calendarPlan.
nonisolated enum CalendarMapping {
    static func event(title: String, start: Date, calendar cal: Calendar) -> CalendarEvent {
        /* weekday: 1 = sunday … 7 = saturday */
        let wd = cal.component(.weekday, from: start)
        /* same as MockAI.DAY_ORDER (which is main-actor) */
        let day = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"][(wd + 5) % 7]
        let h = cal.component(.hour, from: start)
        let m = cal.component(.minute, from: start)
        let at = String(format: "%02d:%02d", h, m)
        let t = title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return CalendarEvent(day: day, at: at, title: t.isEmpty ? "something" : t, kind: kind(t))
    }

    /// same words MockAI's nightly check-in looks for. calendarPlan acts on
    /// test (lock apps the night before), practice and work (keep it free).
    private static let KINDS: [(re: String, kind: String)] = [
        ("\\btests?\\b|quiz|exam|\\bfinals?\\b|midterm", "test"),
        ("practice|training|\\bgames?\\b|\\bmatch|tryout|scrimmage|rehearsal|\\bmeet\\b|tournament|\\bvs\\.?\\b", "practice"),
        ("\\bwork\\b|shift|\\bjob\\b", "work"),
        ("tutor|study|homework|\\bclass\\b|lesson|\\bhw\\b", "study"),
    ]

    static func kind(_ title: String) -> String {
        for k in KINDS where JS.test(k.re, title) { return k.kind }
        return "event"
    }
}

// MARK: - THE switch

enum CalendarServices {
    static func make() -> any CalendarService {
        #if DEBUG
        /* the screenshot seeds and checks always run on the demo week */
        if DemoSeed.screenArg != nil || DemoSeed.flag("-selfcheck") || DemoSeed.flag("-flowcheck") {
            return DemoCalendarService()
        }
        #endif
        return EventKitCalendarService()
    }
}

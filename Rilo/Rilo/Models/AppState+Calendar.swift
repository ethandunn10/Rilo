import Foundation
import EventKit

/// the one EKEventStoreChanged observer
@MainActor enum CalendarWatch {
    static var token: NSObjectProtocol? = nil
    /// today's events the last time Rilo synced (dateKey, events): what
    /// "sync my calendar" compares against
    static var seen: (String, [CalendarEvent])? = nil
}

/// The real calendar (Services/CalendarService). Connecting asks iOS for
/// read access; once allowed the week is read on launch and whenever the
/// app comes back. The DEMO "fake calendar" (which == DEMO_CALENDAR_NAME)
/// and the demo service both use MockAI.DEMO_CALENDAR.
extension AppState {
    static let DEMO_CALENDAR_NAME = "Demo Calendar"

    /// the events every calendar reader plans around
    var calendarWeek: [CalendarEvent] {
        guard calendar.on else { return [] }
        if calendarService.isDemo { return calendarService.loadWeek() }
        if calendar.which == Self.DEMO_CALENDAR_NAME {
            /* a fake calendar saved during DEBUG demo testing never shows
               fake events with real Screen Time */
            return realScreenTime ? [] : MockAI.DEMO_CALENDAR
        }
        return calendarEvents
    }

    /// re-read the next 7 days (only when connected to the real one). Runs
    /// on every app open and whenever iOS says the calendar changed
    /// (EKEventStoreChanged). Rilo's schedule always matches the real
    /// calendar (RILO_RULES §10): old Rilo copies of calendar events go.
    func reloadCalendar() {
        watchCalendarChanges()
        guard calendar.on, !calendarService.isDemo, calendar.which != Self.DEMO_CALENDAR_NAME,
              calendarService.hasAccess else { return }
        let next = calendarService.loadWeek()
        if next != calendarEvents { calendarEvents = next }
        if CalendarWatch.seen?.0 != dateKey { CalendarWatch.seen = (dateKey, todayEvents) }
        dropCalendarCopies()
        updateBusy()
    }

    /// Rilo used to keep its own copy when the calendar wouldn't change
    /// (and hide the real one for today). The real calendar wins: copies of
    /// today's calendar events (one-off items with the same name) and the
    /// "hidden today" list go.
    func dropCalendarCopies() {
        let names = Set(calendarWeek.filter { $0.day == weekdayKey }.map { Self.sameName($0.title) })
        if !names.isEmpty {
            let before = planItems.count
            planItems.removeAll { $0.days.isEmpty && $0.date == dateKey && names.contains(Self.sameName($0.title)) }
            if planItems.count != before { track("plan", "dropped \(before - planItems.count) old calendar copies") }
        }
        if UserDefaults.standard.stringArray(forKey: Self.HIDDEN_TODAY)?.isEmpty == false {
            UserDefaults.standard.removeObject(forKey: Self.HIDDEN_TODAY)
            followUpTick += 1
        }
    }

    /// today's calendar events, as the Plan tab shows them
    var todayEvents: [CalendarEvent] { calendarWeek.filter { $0.day == weekdayKey } }

    /// iOS posts EKEventStoreChanged when anything in the calendar changes
    /// (an edit in Apple Calendar, a Google sync): re-read it then too.
    func watchCalendarChanges() {
        guard CalendarWatch.token == nil else { return }
        CalendarWatch.token = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reloadCalendar() }
        }
    }

    /// "sync my calendar" / "i updated my calendar, check it": re-read it
    /// now and say what changed today, in plain words.
    func syncCalendarNow() -> String {
        guard calendar.on else { return "your calendar isn't connected yet. connect it in you ▸ connections." }
        if !calendarService.isDemo && calendar.which != Self.DEMO_CALENDAR_NAME && !calendarService.hasAccess {
            return "rilo can't see your calendar. turn it on in settings ▸ rilo ▸ calendars."
        }
        let before = CalendarWatch.seen?.0 == dateKey ? (CalendarWatch.seen?.1 ?? todayEvents) : todayEvents
        reloadCalendar()
        dropCalendarCopies()
        let after = todayEvents
        CalendarWatch.seen = (dateKey, after)
        track("calendar", "synced from tell rilo")
        return Self.calendarDiff(before: before, after: after)
    }

    /// "checked your calendar: added practice at 5:00pm, moved dentist to
    /// 3:00pm, removed study group." / "…nothing changed today."
    static func calendarDiff(before: [CalendarEvent], after: [CalendarEvent]) -> String {
        func key(_ e: CalendarEvent) -> String { e.id ?? sameName(e.title) }
        let old = Dictionary(before.map { (key($0), $0) }, uniquingKeysWith: { a, _ in a })
        let new = Dictionary(after.map { (key($0), $0) }, uniquingKeysWith: { a, _ in a })
        var said: [String] = []
        for e in after where old[key(e)] == nil { said.append("added \(e.title) at \(Addons.fmtClock(e.at))") }
        for e in after {
            guard let o = old[key(e)] else { continue }
            if o.at != e.at { said.append("moved \(e.title) to \(Addons.fmtClock(e.at))") }
            else if o.title != e.title { said.append("renamed \(o.title) to \(e.title)") }
        }
        for e in before where new[key(e)] == nil { said.append("removed \(e.title)") }
        if said.isEmpty { return "checked your calendar. nothing changed today." }
        return "checked your calendar: " + said.joined(separator: ", ") + "."
    }

    /// the connect button: the real iOS prompt. false = they said no.
    func connectRealCalendar() async -> Bool {
        guard let grant = await calendarService.requestAccess() else {
            track("calendar", "denied")
            return false
        }
        var next = calendar
        next.on = true
        next.which = "your calendars"
        next.sources = grant.sources
        calendarSet(next)
        calendarEvents = calendarService.loadWeek()
        return true
    }
}

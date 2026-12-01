import Foundation
import EventKit

/// the one EKEventStoreChanged observer
@MainActor enum CalendarWatch {
    static var token: NSObjectProtocol? = nil
    static let SEEN_KEY = "rilo.calendarSeen"
    /// today's events the last time Rilo synced (dateKey, events): what
    /// "sync my calendar" compares against. Saved on the phone, so an edit
    /// made in Calendar while Rilo was closed still shows up as changed.
    static var seen: (String, [CalendarEvent])? {
        get {
            guard let data = UserDefaults.standard.data(forKey: SEEN_KEY),
                  let day = try? JSONDecoder().decode(CalendarSeenDay.self, from: data) else { return nil }
            return (day.dateKey, day.events.map(\.event))
        }
        set {
            guard let v = newValue,
                  let data = try? JSONEncoder().encode(CalendarSeenDay(dateKey: v.0, events: v.1.map { CalendarSeenEvent($0) }))
            else { UserDefaults.standard.removeObject(forKey: SEEN_KEY); return }
            UserDefaults.standard.set(data, forKey: SEEN_KEY)
        }
    }
}

/// the saved "sync my calendar" baseline (CalendarEvent itself isn't
/// Codable): only what the diff needs. Stays on the phone.
nonisolated struct CalendarSeenDay: Codable, Sendable {
    var dateKey: String
    var events: [CalendarSeenEvent]
}

nonisolated struct CalendarSeenEvent: Codable, Sendable {
    var day: String
    var at: String
    var title: String
    var kind: String
    var end: String?
    var repeats: Bool
    var id: String?

    init(_ e: CalendarEvent) {
        day = e.day; at = e.at; title = e.title; kind = e.kind; end = e.end; repeats = e.repeats; id = e.id
    }

    var event: CalendarEvent {
        CalendarEvent(day: day, at: at, title: title, kind: kind, end: end, repeats: repeats, id: id)
    }
}

/// The real calendar (Services/CalendarService). Connecting asks iOS for
/// full access; once allowed the week is read on launch and whenever the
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
    /// "hidden today" list go. A copy = a one-off item today with the same
    /// name AND the same start; "practice at 8" next to a calendar
    /// "practice at 4" is their own thing and stays.
    func dropCalendarCopies() {
        let events = todayItems.filter { $0.source == .calendar }
        if !events.isEmpty {
            let before = planItems.count
            planItems.removeAll { p in events.contains { isTodayCopy(p, of: $0) } }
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
        guard calendar.on else { return "your calendar isn't connected. connect it in you ▸ your calendar." }
        if !calendarService.isDemo && calendar.which != Self.DEMO_CALENDAR_NAME && !calendarService.hasAccess {
            return "rilo can't see your calendar. turn it on in settings ▸ rilo ▸ calendars."
        }
        let before = CalendarWatch.seen?.0 == dateKey ? (CalendarWatch.seen?.1 ?? todayEvents) : todayEvents
        reloadCalendar()
        dropCalendarCopies()
        let after = todayEvents
        CalendarWatch.seen = (dateKey, after)
        track("calendar", "synced from tell rilo")
        return Self.calendarDiff(before: before, after: after, week: calendarWeek)
    }

    /// Rilo itself just changed / deleted this event (its EventKit id): the
    /// "sync my calendar" baseline takes Rilo's own change, so it never
    /// shows up later as "changed in your calendar". Anything else they
    /// changed outside still does. A repeating event's day that Rilo
    /// changed can get a new id from iOS: the old one goes, the new one
    /// is the baseline.
    func calendarWatchNote(_ rawId: String) {
        let newId = CalendarIdChange.renamed.removeValue(forKey: rawId) ?? rawId
        guard let seen = CalendarWatch.seen, seen.0 == dateKey else { return }
        let now = todayEvents.filter { $0.id == newId }
        CalendarWatch.seen = (dateKey, seen.1.filter { $0.id != rawId && $0.id != newId } + now)
    }

    /// "checked your calendar: added practice at 5:00pm, moved dentist to
    /// 3:00pm, removed study group." / "…nothing changed today."
    /// `week` = the whole week now, so an event moved to another day says
    /// "moved X to thursday", not "removed X".
    static func calendarDiff(before: [CalendarEvent], after: [CalendarEvent], week: [CalendarEvent] = []) -> String {
        /* by the calendar's id; no id → name + which one of that name, so
           two "practice" events never collapse into one */
        func keyed(_ list: [CalendarEvent]) -> [(String, CalendarEvent)] {
            var count: [String: Int] = [:]
            return list.map { e in
                if let id = e.id { return ("id:" + id, e) }
                let n = sameName(e.title)
                count[n, default: 0] += 1
                return ("name:\(n)#\(count[n] ?? 1)", e)
            }
        }
        let oldList = keyed(before), newList = keyed(after)
        let old = Dictionary(oldList, uniquingKeysWith: { a, _ in a })
        let new = Dictionary(newList, uniquingKeysWith: { a, _ in a })
        var said: [String] = []
        for (k, e) in newList where old[k] == nil { said.append("added \(e.title) at \(Addons.fmtClock(e.at))") }
        for (k, e) in newList {
            guard let o = old[k] else { continue }
            if o.at != e.at { said.append("moved \(e.title) to \(Addons.fmtClock(e.at))") }
            else if o.end != e.end, let end = e.end { said.append("\(e.title) now ends at \(Addons.fmtClock(end))") }
            else if o.end != e.end { said.append("\(e.title) has no end time now") }
            if o.title != e.title { said.append("renamed \(o.title) to \(e.title)") }
        }
        for (k, e) in oldList where new[k] == nil {
            /* (a repeating event shares one id across its days, so only a
               one-off can be "moved to another day") */
            if let id = e.id, !e.repeats, let moved = week.first(where: { $0.id == id && !$0.repeats }), moved.day != e.day {
                said.append("moved \(e.title) to \(MockAI.DAY_NAME[moved.day] ?? moved.day)")
            } else {
                said.append("removed \(e.title)")
            }
        }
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

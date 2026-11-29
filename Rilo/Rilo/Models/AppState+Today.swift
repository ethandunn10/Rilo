import Foundation

/// One thing on today's plan, from wherever it really came from.
nonisolated struct TodayItem: Equatable, Identifiable, Sendable {
    enum Source: String, Sendable { case mine, calendar, reminder }
    var id: String
    var title: String
    /// "HH:MM" 24-hour, nil = sometime today (a reminder with no time)
    var start: String?
    var end: String?
    var source: Source

    static func hhmm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}

/// The Plan tab's "today": ONLY real things. Their own items (added with
/// "edit" or told to Rilo), today's events from the phone's calendars
/// (Apple Calendar, plus Google / Outlook calendars synced to the phone),
/// and reminders due today. Nothing made up.
extension AppState {
    static let REMINDERS_ON = "rilo.remindersOn"

    /// Rilo reads Reminders (they connected it, and can turn it off)
    var remindersOn: Bool {
        get { UserDefaults.standard.bool(forKey: Self.REMINDERS_ON) && calendarService.hasRemindersAccess }
        set { UserDefaults.standard.set(newValue, forKey: Self.REMINDERS_ON); followUpTick += 1 }
    }

    var weekdayKey: String { Addons.SCHOOL_DAYS[Addons.dayIndexOf(Date())] }

    var todayItems: [TodayItem] {
        let mine = planItems.filter { $0.isOn(dateKey: dateKey, weekday: weekdayKey) }
            .map { TodayItem(id: $0.id, title: $0.title, start: $0.start, end: $0.end, source: .mine) }
        let events = calendarWeek.filter { $0.day == weekdayKey }
            .enumerated()
            .map { i, e in TodayItem(id: "cal-\(i)-\(e.at)", title: e.title, start: e.at, end: e.end, source: .calendar) }
        let all = mine + events + (remindersOn ? remindersToday : [])
        return all.sorted { ($0.start ?? "99") < ($1.start ?? "99") }
    }

    /// the next real thing today that starts within `withinMins` (Home's
    /// suggestion timing: "before practice at 6:00pm")
    func nextTodayItem(withinMins: Int = 90, now: Date = Date()) -> TodayItem? {
        let n = Calendar.current.component(.hour, from: now) * 60 + Calendar.current.component(.minute, from: now)
        return todayItems.first { item in
            guard let s = item.start else { return false }
            let m = Addons.toMins(s)
            return m > n && m - n <= withinMins
        }
    }

    /// in something on their plan right now (has a start and an end around
    /// now): Rilo's suggestions stick to 5-minute ideas (IdeaBank.busyNow)
    func updateBusy(now: Date = Date()) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let n = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        IdeaBank.busyNow = todayItems.contains { i in
            guard let s = i.start, let e = i.end else { return false }
            return Addons.toMins(s) <= n && n < Addons.toMins(e)
        }
    }

    func reloadReminders() {
        guard remindersOn else { if !remindersToday.isEmpty { remindersToday = [] }; return }
        let service = calendarService
        Task { @MainActor [weak self] in
            let items = await service.loadRemindersToday()
            if self?.remindersToday != items { self?.remindersToday = items }
        }
    }

    func connectReminders() async -> Bool {
        let ok = await calendarService.requestRemindersAccess()
        UserDefaults.standard.set(ok, forKey: Self.REMINDERS_ON)
        followUpTick += 1
        track("reminders", ok ? "connected" : "denied")
        if ok { reloadReminders() }
        return ok
    }

    // MARK: their own items

    func addPlanItem(_ item: PlanItem) {
        planItems.append(item)
        track("plan", "added an item")
    }

    func updatePlanItem(_ item: PlanItem) {
        guard let i = planItems.firstIndex(where: { $0.id == item.id }) else { return }
        planItems[i] = item
    }

    func deletePlanItem(_ id: String) {
        planItems.removeAll { $0.id == id }
    }
}

extension AppState {
    /// Apply what the on-device model made of "tell rilo what to change".
    /// Only their own items change; calendar events and reminders are
    /// read-only. Returns Rilo's one-line reply.
    @discardableResult
    func applyPlanEdit(_ edit: PlanEdit) -> String {
        for item in edit.add {
            var i = item
            if i.days.isEmpty { i.date = dateKey }
            addPlanItem(i)
        }
        for t in edit.remove {
            planItems.removeAll { $0.title.lowercased().contains(t.lowercased()) || t.lowercased().contains($0.title.lowercased()) }
        }
        for m in edit.move {
            if let i = planItems.firstIndex(where: { $0.title.lowercased().contains(m.title.lowercased()) || m.title.lowercased().contains($0.title.lowercased()) }) {
                planItems[i].start = m.start
            }
        }
        for h in edit.hobbies { addAbout(h, goal: false) }
        for g in edit.goals { addAbout(g, goal: true) }
        track("plan", "told rilo: +\(edit.add.count) -\(edit.remove.count) ~\(edit.move.count)")
        return edit.reply
    }
}

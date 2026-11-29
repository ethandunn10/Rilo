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
    /// "tell rilo what to change": the plain rules first, then the
    /// on-device model (checked by the same rules), else "didn't get that".
    func tellPlan(_ text: String, nowMins: Int? = nil) async -> PlanTell.Outcome {
        if RiloSafety.isCrisis(text) { return .say(RiloSafety.REPLY) }
        let now = nowMins ?? {
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
            return (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }()
        let items = todayItems
        if let out = PlanTell.understand(text, items: items, nowMins: now) { return out }
        guard let edit = await brain.planEdit(text, today: items, context: brainContext) else {
            return .say(PlanTell.DIDNT_GET)
        }
        if edit.reply == RiloSafety.REPLY { return .say(edit.reply) }
        return PlanTell.check(edit, items: items)
    }

    /// Apply a checked edit. Only their own items change; calendar events
    /// and reminders are read-only. The reply says only what is really on
    /// the plan afterwards.
    @discardableResult
    func applyPlanEdit(_ edit: PlanEdit) -> String {
        var said: [String] = []
        var missed = false
        for item in edit.add {
            var i = item
            if i.days.isEmpty { i.date = dateKey }
            addPlanItem(i)
            if let got = planItems.first(where: { $0.id == i.id }) {
                said.append("added \(got.title) at \(Addons.fmtClock(got.start))"
                            + (got.end.map { " till \(Addons.fmtClock($0))" } ?? "")
                            + (got.days.isEmpty ? "" : " every \(got.days.joined(separator: ", "))"))
            } else { missed = true }
        }
        for id in edit.removeIds {
            let title = planItems.first { $0.id == id }?.title
            planItems.removeAll { $0.id == id }
            if let title, !planItems.contains(where: { $0.id == id }) { said.append("deleted \(title)") } else { missed = true }
        }
        if edit.removeIds.isEmpty {
            for t in edit.remove {
                let before = planItems.count
                planItems.removeAll { $0.title.lowercased().contains(t.lowercased()) || t.lowercased().contains($0.title.lowercased()) }
                if planItems.count < before { said.append("deleted \(t)") } else { missed = true }
            }
        }
        for m in edit.move {
            let idx = m.id.flatMap { id in planItems.firstIndex { $0.id == id } }
                ?? planItems.firstIndex { $0.title.lowercased().contains(m.title.lowercased()) || m.title.lowercased().contains($0.title.lowercased()) }
            guard let i = idx else { missed = true; continue }
            /* keep how long it is */
            if let end = planItems[i].end {
                let len = Addons.toMins(end) - Addons.toMins(planItems[i].start)
                if len > 0 { planItems[i].end = PlanTell.hhmm(min(Addons.toMins(m.start) + len, 23 * 60 + 59)) }
            }
            planItems[i].start = m.start
            if planItems[i].start == m.start { said.append("moved \(planItems[i].title) to \(Addons.fmtClock(m.start))") } else { missed = true }
        }
        for h in edit.hobbies { addAbout(h, goal: false); said.append("saved \(h)") }
        for g in edit.goals { addAbout(g, goal: true); said.append("saved \(g)") }
        track("plan", "told rilo: +\(edit.add.count) -\(edit.remove.count) ~\(edit.move.count)")
        if said.isEmpty { return "i couldn't make that change. nothing moved." }
        return said.joined(separator: ", ") + (missed ? ". i couldn't do the rest." : ".")
    }
}

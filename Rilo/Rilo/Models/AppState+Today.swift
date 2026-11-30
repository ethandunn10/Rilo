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
            .map { TodayItem(id: $0.id, title: $0.title, start: $0.start.isEmpty ? nil : $0.start, end: $0.end, source: .mine) }
        let events = calendarWeek.filter { $0.day == weekdayKey }
            .enumerated()
            .map { i, e in TodayItem(id: e.id.map { "cal-" + $0 } ?? "cal-\(i)-\(e.at)", title: e.title,
                                     start: e.at, end: e.end, source: .calendar) }
        let hidden = hiddenToday
        let outside = (events + (remindersOn ? remindersToday : [])).filter { !hidden.contains($0.id) }
        /* the same thing in Rilo AND the calendar/reminders shows once
           (the calendar's one, it's the real one) */
        let outsideNames = Set(outside.map { Self.sameName($0.title) })
        let ownOnly = mine.filter { !outsideNames.contains(Self.sameName($0.title)) }
        /* and anything twice at the same time (two calendars with the same
           event, a leftover copy from the old move bug) shows once */
        var seen: Set<String> = []
        let once = (outside + ownOnly).filter { seen.insert(Self.sameName($0.title) + "|" + ($0.start ?? "")).inserted }
        return once.sorted { ($0.start ?? "99") < ($1.start ?? "99") }
    }

    static let HIDDEN_TODAY = "rilo.hiddenToday"

    /// "Reminder: Change aligners" and "change aligners" are one thing
    static func sameName(_ t: String) -> String {
        var s = t.lowercased().trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("reminder:") { s = String(s.dropFirst(9)).trimmingCharacters(in: .whitespaces) }
        return s
    }

    /// calendar / reminder items taken off (or moved in) Rilo's plan for
    /// today only, when the calendar itself couldn't be changed
    var hiddenToday: [String] {
        let all = UserDefaults.standard.stringArray(forKey: Self.HIDDEN_TODAY) ?? []
        return all.filter { $0.hasPrefix(dateKey + "|") }.map { String($0.dropFirst(dateKey.count + 1)) }
    }

    func hideToday(_ id: String) {
        let keep = (UserDefaults.standard.stringArray(forKey: Self.HIDDEN_TODAY) ?? []).filter { $0.hasPrefix(dateKey + "|") }
        UserDefaults.standard.set(keep + [dateKey + "|" + id], forKey: Self.HIDDEN_TODAY)
        followUpTick += 1
    }

    /// today at "HH:MM"
    func todayAt(_ hhmm: String) -> Date {
        let m = Addons.toMins(hhmm)
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }

    /// Move a calendar event or reminder: in the calendar / Reminders
    /// itself when iOS lets Rilo, otherwise in Rilo's own plan for today
    /// (a copy at the new time) and he says the calendar didn't change.
    /// The reply always says what really happened.
    func moveOutside(_ item: TodayItem, to start: String) -> String {
        let cal = item.source == .calendar
        let raw = String(item.id.dropFirst(4))
        let moved = cal ? calendarService.moveEvent(raw, to: todayAt(start))
                        : calendarService.moveReminder(raw, to: todayAt(start))
        let at = Addons.fmtClock(start)
        if moved {
            if cal { reloadCalendar() } else {
                if let i = remindersToday.firstIndex(where: { $0.id == item.id }) { remindersToday[i].start = start }
                reloadReminders()
            }
            track("plan", "moved in \(cal ? "calendar" : "reminders")")
            return "moved \(item.title) to \(at), in rilo and in your \(cal ? "calendar" : "reminders")"
        }
        /* couldn't write: Rilo's own plan moves, theirs doesn't */
        var end: String? = nil
        if let s = item.start, let e = item.end {
            let len = Addons.toMins(e) - Addons.toMins(s)
            if len > 0 { end = PlanTell.hhmm(min(Addons.toMins(start) + len, 23 * 60 + 59)) }
        }
        hideToday(item.id)
        addPlanItem(PlanItem(title: item.title, start: start, end: end, date: dateKey))
        track("plan", "moved in rilo only (\(cal ? "calendar" : "reminders") said no)")
        let was = item.start.map { Addons.fmtClock($0) } ?? "no time"
        return "moved it in rilo. your \(cal ? "calendar still says" : "reminders still say") \(was)"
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

    // MARK: calendar / reminder items, changed from the Plan tab's editor

    /// Change a calendar event or reminder from the editor: in Calendar /
    /// Reminders itself (the SAME item, no copy) when iOS lets Rilo. If it
    /// won't, Rilo's own plan for today changes instead and he says so.
    @discardableResult
    func changeOutside(_ item: TodayItem, title: String, start: String?, end: String?) -> String {
        let cal = item.source == .calendar
        let raw = String(item.id.dropFirst(4))
        let t = title.trimmingCharacters(in: .whitespaces)
        let ok: Bool
        if cal {
            let s = start ?? item.start ?? "09:00"
            ok = calendarService.updateEvent(raw, title: t, start: todayAt(s), end: end.map(todayAt))
        } else {
            ok = calendarService.updateReminder(raw, title: t, due: start.map(todayAt))
        }
        if ok {
            if cal { reloadCalendar() } else {
                if let i = remindersToday.firstIndex(where: { $0.id == item.id }) {
                    remindersToday[i].title = t.lowercased()
                    if let start { remindersToday[i].start = start }
                }
                reloadReminders()
            }
            followUpTick += 1
            track("plan", "changed in \(cal ? "calendar" : "reminders")")
            return "changed it in rilo and in your \(cal ? "calendar" : "reminders")"
        }
        hideToday(item.id)
        addPlanItem(PlanItem(title: t.lowercased(), start: start ?? item.start ?? "", end: end, date: dateKey))
        track("plan", "changed in rilo only (\(cal ? "calendar" : "reminders") said no)")
        return "changed it in rilo. your \(cal ? "calendar" : "reminders") wouldn't let me change it there"
    }

    /// Delete a calendar event (today's one) or reminder from the editor.
    /// If iOS won't, it comes off Rilo's plan for today only.
    @discardableResult
    func deleteOutsideItem(_ item: TodayItem) -> Bool {
        let cal = item.source == .calendar
        let raw = String(item.id.dropFirst(4))
        if cal ? calendarService.deleteEvent(raw) : calendarService.deleteReminder(raw) {
            if cal { reloadCalendar() } else {
                remindersToday.removeAll { $0.id == item.id }
                reloadReminders()
            }
            planItems.removeAll { $0.isOn(dateKey: dateKey, weekday: weekdayKey) && Self.sameName($0.title) == Self.sameName(item.title) }
            followUpTick += 1
            track("plan", "deleted in \(cal ? "calendar" : "reminders") (editor)")
            return true
        }
        hideToday(item.id)
        return false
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
        if let out = PlanTell.understand(text, items: items, nowMins: now) { return confirmOutsideDelete(out) }
        guard let edit = await brain.planEdit(text, today: items, context: brainContext) else {
            return .say(PlanTell.DIDNT_GET)
        }
        if edit.reply == RiloSafety.REPLY { return .say(edit.reply) }
        return confirmOutsideDelete(PlanTell.check(edit, items: items))
    }

    /// they said yes once to "delete it there too?"
    static let DELETE_OUTSIDE_OK = "rilo.deleteOutsideOK"

    /// Removing a calendar event / reminder deletes it there too. The
    /// first time, Rilo asks ("…delete it there too?"); after that yes, he
    /// just does it.
    func confirmOutsideDelete(_ out: PlanTell.Outcome) -> PlanTell.Outcome {
        guard case .edit(var edit) = out else { return out }
        let ext = edit.removeIds.compactMap { id in todayItems.first { $0.id == id && $0.source != .mine } }
        guard let first = ext.first else { return out }
        edit.deleteOutside = true
        if UserDefaults.standard.bool(forKey: Self.DELETE_OUTSIDE_OK) { return .edit(edit) }
        let whereIs = first.source == .calendar ? "your calendar" : "your reminders"
        return .ask("\(first.title) is in \(whereIs). delete it there too?", edit)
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
            /* a calendar event / reminder: off Rilo's plan for today; Rilo
               never deletes anything in their calendar */
            if let ext = todayItems.first(where: { $0.id == id && $0.source != .mine }) {
                let cal = ext.source == .calendar
                let raw = String(id.dropFirst(4))
                if edit.deleteOutside {
                    UserDefaults.standard.set(true, forKey: Self.DELETE_OUTSIDE_OK)
                    if cal ? calendarService.deleteEvent(raw) : calendarService.deleteReminder(raw) {
                        if cal { reloadCalendar() } else {
                            remindersToday.removeAll { $0.id == id }
                            reloadReminders()
                        }
                        /* any copy of it in Rilo goes too */
                        planItems.removeAll { $0.isOn(dateKey: dateKey, weekday: weekdayKey) && Self.sameName($0.title) == Self.sameName(ext.title) }
                        track("plan", "deleted in \(cal ? "calendar" : "reminders")")
                        said.append("deleted \(ext.title), in rilo and in your \(cal ? "calendar" : "reminders")")
                        continue
                    }
                }
                hideToday(id)
                said.append("took \(ext.title) off rilo's plan for today. it's still in your \(cal ? "calendar" : "reminders")"
                            + (edit.deleteOutside ? " (it wouldn't let me delete it)" : ""))
                continue
            }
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
            if let id = m.id, let ext = todayItems.first(where: { $0.id == id && $0.source != .mine }) {
                said.append(moveOutside(ext, to: m.start))
                continue
            }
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

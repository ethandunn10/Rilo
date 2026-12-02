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
        let minePlan = planItems.filter { $0.isOn(dateKey: dateKey, weekday: weekdayKey) }
        let events = calendarWeek.filter { $0.day == weekdayKey }
            .enumerated()
            .map { i, e in TodayItem(id: e.id.map { "cal-" + $0 } ?? "cal-\(i)-\(e.at)", title: e.title,
                                     start: e.at, end: e.end, source: .calendar) }
        let hidden = hiddenToday
        let outside = (events + (remindersOn ? remindersToday : [])).filter { !hidden.contains($0.id) }
        /* the same thing in Rilo AND the calendar/reminders (same name AND
           same time, or a "reminder: …" leftover) shows once: the
           calendar's one, it's the real one. "practice at 8" of their own
           next to a calendar "practice at 4" is its own thing and stays. */
        let ownOnly = minePlan.filter { p in !outside.contains { Self.isCopy(p, of: $0) } }
            .map { TodayItem(id: $0.id, title: Self.cleanTitle($0.title), start: $0.start.isEmpty ? nil : $0.start,
                             end: $0.end, source: .mine) }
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

    /// an own item's title as shown: a leftover "reminder: " prefix goes
    static func cleanTitle(_ t: String) -> String {
        let s = t.trimmingCharacters(in: .whitespaces)
        guard s.lowercased().hasPrefix("reminder:") else { return s }
        let rest = String(s.dropFirst(9)).trimmingCharacters(in: .whitespaces)
        return rest.isEmpty ? s : rest
    }

    /// their own item is just a copy of this calendar event / reminder:
    /// the same name at the same time, or a "reminder: …" leftover of
    /// today's reminder (whatever its time)
    static func isCopy(_ p: PlanItem, of o: TodayItem) -> Bool {
        guard o.source != .mine, sameName(p.title) == sameName(o.title) else { return false }
        if let s = o.start, p.start == s { return true }
        return o.source == .reminder && p.title.lowercased().trimmingCharacters(in: .whitespaces).hasPrefix("reminder:")
    }

    /// a one-off item for today that copies this calendar event / reminder
    /// (never one of their repeating items)
    func isTodayCopy(_ p: PlanItem, of o: TodayItem) -> Bool {
        p.days.isEmpty && p.date == dateKey && Self.isCopy(p, of: o)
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
    /// itself when iOS lets Rilo. Otherwise nothing moves (never a copy)
    /// and he says the calendar didn't change.
    /// The reply always says what really happened.
    func moveOutside(_ item: TodayItem, to start: String) -> String {
        let cal = item.source == .calendar
        let raw = String(item.id.dropFirst(4))
        let moved = cal ? calendarService.moveEvent(raw, to: todayAt(start))
                        : calendarService.moveReminder(raw, to: todayAt(start))
        let at = Addons.fmtClock(start)
        if moved {
            if cal { reloadCalendar(); calendarWatchNote(raw) } else {
                if let i = remindersToday.firstIndex(where: { $0.id == item.id }) { remindersToday[i].start = start }
                reloadReminders()
            }
            track("plan", "moved in \(cal ? "calendar" : "reminders")")
            return "moved \(item.title) to \(at), in rilo and in your \(cal ? "calendar" : "reminders")"
        }
        /* couldn't write: nothing changes (Rilo's plan always matches the
           real calendar, so no copy), and he says so */
        track("plan", "move refused by \(cal ? "calendar" : "reminders")")
        let was = item.start.map { Addons.fmtClock($0) } ?? "no time"
        if cal && calendarService.isOthersInvite(raw) {
            return "\(item.title) is an invite from someone else, so only they can move it. it's still at \(was)"
        }
        return "your \(cal ? "calendar" : "reminders") wouldn't let me move \(item.title), so it's still at \(was). change it in the \(cal ? "calendar" : "reminders") app"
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
            self?.dropReminderCopies()
        }
    }

    /// Old Rilo copies of today's reminders ("reminder: change aligners",
    /// one-off, today) go, like dropCalendarCopies does for calendar
    /// events. Any other own item still called "reminder: …" loses the
    /// prefix.
    func dropReminderCopies() {
        let rems = remindersOn ? remindersToday : []
        let before = planItems.count
        if !rems.isEmpty {
            planItems.removeAll { p in rems.contains { isTodayCopy(p, of: $0) } }
            if planItems.count != before { track("plan", "dropped \(before - planItems.count) old reminder copies") }
        }
        for i in planItems.indices where planItems[i].title.lowercased().hasPrefix("reminder:") {
            let clean = Self.cleanTitle(planItems[i].title)
            if clean != planItems[i].title { planItems[i].title = clean }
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
    /// won't, nothing changes and he says so.
    @discardableResult
    func changeOutside(_ item: TodayItem, title: String, start: String?, end: String?) -> String {
        changeOutsideResult(item, title: title, start: start, end: end).said
    }

    /// changeOutside, plus whether iOS really let it change (the editor
    /// stays open with the honest message when it didn't)
    func changeOutsideResult(_ item: TodayItem, title: String, start: String?, end: String?) -> (ok: Bool, said: String) {
        let cal = item.source == .calendar
        let raw = String(item.id.dropFirst(4))
        let t = title.trimmingCharacters(in: .whitespaces)
        /* Rilo shows titles lowercased; the real title only changes when
           they actually changed it in the title field */
        let newTitle: String? = (t.isEmpty || t == item.title) ? nil : t
        let ok: Bool
        if cal {
            let s = start ?? item.start ?? "09:00"
            ok = calendarService.updateEvent(raw, title: newTitle, start: todayAt(s), end: end.map(todayAt))
        } else {
            ok = calendarService.updateReminder(raw, title: newTitle, due: start.map(todayAt))
        }
        if ok {
            if cal { reloadCalendar(); calendarWatchNote(raw) } else {
                if let i = remindersToday.firstIndex(where: { $0.id == item.id }) {
                    if let newTitle { remindersToday[i].title = newTitle.lowercased() }
                    if let start { remindersToday[i].start = start }
                }
                reloadReminders()
            }
            followUpTick += 1
            track("plan", "changed in \(cal ? "calendar" : "reminders")")
            return (true, "changed it in rilo and in your \(cal ? "calendar" : "reminders")")
        }
        track("plan", "change refused by \(cal ? "calendar" : "reminders")")
        return (false, "your \(cal ? "calendar" : "reminders") wouldn't let me change it, so nothing changed. change it in the \(cal ? "calendar" : "reminders") app")
    }

    /// what Rilo says when iOS won't delete it
    static func deleteRefused(_ item: TodayItem) -> String {
        let w = item.source == .calendar ? "calendar" : "reminders"
        return "your \(w) wouldn't let me delete \(item.title), so it's still there. delete it in the \(w) app"
    }

    /// Delete a calendar event (today's one) or reminder from the editor.
    /// If iOS won't, nothing changes (false).
    @discardableResult
    func deleteOutsideItem(_ item: TodayItem) -> Bool {
        let cal = item.source == .calendar
        let raw = String(item.id.dropFirst(4))
        if cal ? calendarService.deleteEvent(raw) : calendarService.deleteReminder(raw) {
            if cal { reloadCalendar(); calendarWatchNote(raw) } else {
                remindersToday.removeAll { $0.id == item.id }
                reloadReminders()
            }
            /* only a one-off copy of it in Rilo goes, never their own
               repeating item with the same name */
            planItems.removeAll { isTodayCopy($0, of: item) }
            followUpTick += 1
            track("plan", "deleted in \(cal ? "calendar" : "reminders") (editor)")
            return true
        }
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
        /* "sync my calendar" / "i updated my calendar, check it" */
        let items = todayItems
        if PlanTell.isSync(text, items: items) { return .say(syncCalendarNow()) }
        /* "move meeting to 4:15 and rilo to 5": each part, done together */
        if let all = PlanTell.understandAll(text, items: items, nowMins: now) { return confirmOutsideDelete(all) }
        let ruled = PlanTell.understand(text, items: items, nowMins: now)
        /* the rules got it: done. The rules gave up ("couldn't find …"):
           the model gets a go before Rilo says so */
        if let ruled {
            if case .say = ruled {} else { return confirmOutsideDelete(ruled) }
        }
        guard let edit = await brain.planEdit(text, today: items, context: brainContext) else {
            return ruled ?? .say(PlanTell.DIDNT_GET)
        }
        if edit.reply == RiloSafety.REPLY { return .say(edit.reply) }
        /* the model's guess: held to their words, and a calendar /
           reminder delete is ALWAYS asked first */
        let checked = PlanTell.check(edit, items: items, text: text, nowMins: now)
        if case .say = checked, let ruled { return ruled }
        return confirmOutsideDelete(checked, fromModel: true)
    }

    /// they said yes once to "delete it there too?"
    static let DELETE_OUTSIDE_OK = "rilo.deleteOutsideOK"

    /// Removing a calendar event / reminder deletes it there too. The
    /// first time, Rilo asks ("…delete it there too?"); after that yes, he
    /// just does it, but only for the plain-rules path ("delete practice").
    /// A delete the on-device model came up with is asked every time.
    func confirmOutsideDelete(_ out: PlanTell.Outcome, fromModel: Bool = false) -> PlanTell.Outcome {
        /* an unsure-time question that also removes things: the one "yes"
           has to say everything it will do, deletes included */
        if case .ask(let q, var edit) = out, !edit.removeIds.isEmpty {
            let gone = edit.removeIds.compactMap { id in todayItems.first { $0.id == id } }
            guard !gone.isEmpty else { return out }
            edit.deleteOutside = gone.contains { $0.source != .mine }
            let names = gone.map { $0.source == .mine ? $0.title : "\($0.title) (from your \($0.source == .calendar ? "calendar" : "reminders"))" }
            let base = q.hasSuffix("?") ? String(q.dropLast()) : q
            return .ask("\(base), and delete \(names.joined(separator: ", "))?", edit)
        }
        guard case .edit(var edit) = out else { return out }
        let ext = edit.removeIds.compactMap { id in todayItems.first { $0.id == id && $0.source != .mine } }
        guard let first = ext.first else { return out }
        edit.deleteOutside = true
        if !fromModel && UserDefaults.standard.bool(forKey: Self.DELETE_OUTSIDE_OK) { return .edit(edit) }
        let whereIs = first.source == .calendar ? "your calendar" : "your reminders"
        return .ask("\(first.title) is in \(whereIs). delete it there too?", edit)
    }

    /// Apply a checked edit: their own items, and calendar events /
    /// reminders changed in place (deleted there only after a yes). The
    /// reply says only what really happened.
    @discardableResult
    func applyPlanEdit(_ edit: PlanEdit) -> String {
        var said: [String] = []
        var missed = false
        for item in edit.add {
            var i = item
            if i.days.isEmpty { i.date = dateKey }
            /* the same thing at the same time is already in the calendar /
               reminders: no copy, and he says so */
            if let dup = todayItems.first(where: { Self.isCopy(i, of: $0) }), i.isOn(dateKey: dateKey, weekday: weekdayKey) {
                said.append("\(dup.title) at \(Addons.fmtClock(i.start)) is already in your \(dup.source == .calendar ? "calendar" : "reminders")")
                continue
            }
            addPlanItem(i)
            /* only "added" when it really is in the list now (or on its
               repeat days) */
            let shows = !i.isOn(dateKey: dateKey, weekday: weekdayKey) || todayItems.contains { $0.id == i.id }
            if shows, let got = planItems.first(where: { $0.id == i.id }) {
                said.append("added \(got.title) at \(Addons.fmtClock(got.start))"
                            + (got.end.map { " till \(Addons.fmtClock($0))" } ?? "")
                            + (got.days.isEmpty ? "" : " every \(got.days.joined(separator: ", "))"))
            } else {
                planItems.removeAll { $0.id == i.id }
                missed = true
            }
        }
        for id in edit.removeIds {
            /* a calendar event / reminder: deleted THERE (after their yes),
               or nothing changes and he says so */
            if let ext = todayItems.first(where: { $0.id == id && $0.source != .mine }) {
                let cal = ext.source == .calendar
                let raw = String(id.dropFirst(4))
                if edit.deleteOutside {
                    UserDefaults.standard.set(true, forKey: Self.DELETE_OUTSIDE_OK)
                    if cal ? calendarService.deleteEvent(raw) : calendarService.deleteReminder(raw) {
                        if cal { reloadCalendar(); calendarWatchNote(raw) } else {
                            remindersToday.removeAll { $0.id == id }
                            reloadReminders()
                        }
                        /* a one-off copy of it in Rilo goes too (never their
                           own repeating item with the same name) */
                        planItems.removeAll { isTodayCopy($0, of: ext) }
                        track("plan", "deleted in \(cal ? "calendar" : "reminders")")
                        said.append("deleted \(ext.title), in rilo and in your \(cal ? "calendar" : "reminders")")
                        continue
                    }
                }
                said.append(cal && calendarService.isOthersInvite(raw)
                            ? "\(ext.title) is an invite from someone else, so only they can delete it"
                            : "your \(cal ? "calendar" : "reminders") wouldn't let me delete \(ext.title), so it's still there")
                continue
            }
            let gone = planItems.first { $0.id == id }
            planItems.removeAll { $0.id == id }
            if let gone, !planItems.contains(where: { $0.id == id }) {
                /* a repeating item goes on every day it repeats: say so */
                said.append("deleted \(Self.cleanTitle(gone.title))"
                            + (gone.days.isEmpty ? "" : " (every \(gone.days.joined(separator: ", ")))"))
            } else { missed = true }
        }
        if edit.removeIds.isEmpty {
            /* by its exact name only (no "contains" guessing) */
            for t in edit.remove {
                let before = planItems.count
                planItems.removeAll { Self.sameName($0.title) == Self.sameName(t) }
                if planItems.count < before { said.append("deleted \(Self.cleanTitle(t))") } else { missed = true }
            }
        }
        for m in edit.move {
            if let id = m.id, let ext = todayItems.first(where: { $0.id == id && $0.source != .mine }) {
                let line = moveOutside(ext, to: m.start)
                if line.hasPrefix("moved") { logPlanMove(ext.title, to: m.start) }
                said.append(line)
                continue
            }
            let idx = m.id.flatMap { id in planItems.firstIndex { $0.id == id } }
                ?? planItems.firstIndex { Self.sameName($0.title) == Self.sameName(m.title) }
            guard let i = idx else { missed = true; continue }
            /* keep how long it is */
            if let end = planItems[i].end {
                let len = Addons.toMins(end) - Addons.toMins(planItems[i].start)
                if len > 0 { planItems[i].end = PlanTell.hhmm(min(Addons.toMins(m.start) + len, 23 * 60 + 59)) }
            }
            planItems[i].start = m.start
            /* a repeating item moves on every day it repeats: say so */
            let every = planItems[i].days.isEmpty ? "" : " every \(planItems[i].days.joined(separator: ", "))"
            if planItems[i].start == m.start { logPlanMove(planItems[i].title, to: m.start); said.append("moved \(Self.cleanTitle(planItems[i].title)) to \(Addons.fmtClock(m.start))\(every)") } else { missed = true }
        }
        for h in edit.hobbies { addAbout(h, goal: false); said.append("saved \(h)") }
        for g in edit.goals { addAbout(g, goal: true); said.append("saved \(g)") }
        track("plan", "told rilo: +\(edit.add.count) -\(edit.remove.count) ~\(edit.move.count)")
        if said.isEmpty { return "i couldn't make that change. nothing moved." }
        return said.joined(separator: ", ") + (missed ? ". i couldn't do the rest." : ".")
    }
}

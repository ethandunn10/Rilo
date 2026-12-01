import SwiftUI

/// The Plan tab: today, and ONLY real things on it. Their own items (added
/// with "edit", or told to Rilo), today's events from the phone's
/// calendars, and reminders due today. Nothing made up.
///
///   today            + a small "edit" (add / change / delete their items)
///   the list         time, title, where it's from
///   tell rilo…       "add guitar 5-6", "move <one of today's items> to 6pm",
///                    "sync my calendar": plain rules first, then Apple's
///                    on-device model (when the phone has one). Always
///                    shown; nothing leaves the phone.
struct PlanView: View {
    @Environment(AppState.self) var state
    @Environment(\.scenePhase) private var scenePhase

    @State private var editing = false
    /* DEBUG -newplanitem: the "what is it?" editor already open */
    @State private var editingItem: PlanItem? = DemoSeed.flag("-newplanitem")
        ? PlanItem(title: "", start: TodayItem.hhmm(Date().addingTimeInterval(3600))) : nil
    /// a calendar event / reminder open in the editor (changed in place)
    @State private var editingOutside: TodayItem? = nil
    /// the trash on a calendar event / reminder: it's deleted THERE, so ask
    @State private var confirmOutside: TodayItem? = nil
    @State private var tell = ""
    @State private var thinking = false
    @State private var reply: String? = nil
    /// Rilo isn't sure: "did you mean …?" and the change a yes makes
    @State private var pending: PlanEdit? = nil
    /// "which one?": one button per item they could mean
    @State private var choices: [PlanTell.Choice] = []
    @FocusState private var tellFocused: Bool

    /// the editor sheet: on small screens (iPhone SE) it opens full height
    /// so "ends" and "delete" are never cut off
    static var editorDetents: Set<PresentationDetent> {
        WebLayout.hasHomeButton ? [.large] : [.medium, .large]
    }

    var body: some View {
        let _ = state.followUpTick
        let items = state.todayItems
        ZStack(alignment: .bottom) {
            SkyView(hills: .low).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    if items.isEmpty && !editing {
                        emptyCard
                    } else {
                        list(items)
                    }
                    /* always: the plain rules work without the model */
                    tellBox
                }
                .padding(.horizontal, 20)
                .padding(.top, WebLayout.top(52))
                .padding(.bottom, WebLayout.bottom(140))
            }
            .scrollDismissesKeyboard(.interactively)
            .foregroundStyle(RC.ink)
            TabBar(active: "plan", skin: state.chosenRilo) { name in
                if let s = Screen(rawValue: name) { state.go(s) }
            }
        }
        .sheet(item: $editingItem) { item in
            PlanItemEditor(item: item, isNew: !state.planItems.contains { $0.id == item.id })
                .keyboardSafe()
                .presentationDetents(Self.editorDetents)
        }
        .sheet(item: $editingOutside) { item in
            PlanItemEditor(item: PlanItem(id: item.id, title: item.title, start: item.start ?? "", end: item.end),
                           isNew: false, outside: item)
                .keyboardSafe()
                .presentationDetents(Self.editorDetents)
        }
        .confirmationDialog(confirmOutside.map { "\($0.title) is in \($0.source == .calendar ? "your calendar" : "your reminders"). delete it there too?" } ?? "",
                            isPresented: Binding(get: { confirmOutside != nil }, set: { if !$0 { confirmOutside = nil } }),
                            titleVisibility: .visible, presenting: confirmOutside) { item in
            Button("delete", role: .destructive) {
                /* iOS said no: say so, honestly, in the reply line */
                if !state.deleteOutsideItem(item) { reply = AppState.deleteRefused(item); pending = nil; choices = [] }
                confirmOutside = nil
            }
            Button("cancel", role: .cancel) { confirmOutside = nil }
        }
        /* back from the Calendar app: what changed there shows here */
        .onChange(of: scenePhase) { _, p in
            if p == .active { state.reloadCalendar(); state.reloadReminders() }
        }
        .onAppear {
            state.reloadCalendar(); state.reloadReminders()
            #if DEBUG
            /* -editcal: edit mode, the editor open on today's calendar event */
            if DemoSeed.flag("-editcal") {
                editing = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    editingOutside = state.todayItems.first { $0.source == .calendar }
                }
            }
            if let t = DemoSeed.arg("-tell") {
                tell = t
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { send() }
            }
            #endif
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("today")
                    .font(.fredoka(30, 700))
                    .accessibilityAddTraits(.isHeader)
                Text(Date().formatted(.dateTime.weekday(.wide).month().day()).lowercased())
                    .font(.fredoka(15, 600))
                    .foregroundStyle(RC.ink2)
            }
            Spacer()
            Button(editing ? "done" : "edit") { withAnimation(.easeOut(duration: 0.2)) { editing.toggle() } }
                .font(.fredoka(16, 700))
                .foregroundStyle(RC.greenDeep)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
                .buttonStyle(.tap)
        }
    }

    private func list(_ items: [TodayItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                row(item)
                if item.id != items.last?.id || editing { Divider().overlay(RC.line.opacity(0.12)) }
            }
            if editing {
                Button {
                    editingItem = PlanItem(title: "", start: TodayItem.hhmm(Date().addingTimeInterval(3600)))
                } label: {
                    Label("add something", systemImage: "plus.circle.fill")
                        .font(.fredoka(17, 600))
                        .foregroundStyle(RC.greenDeep)
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                }
                .buttonStyle(.tap)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .sticker(fill: RC.card, radius: 22, drop: 3)
    }

    private func row(_ item: TodayItem) -> some View {
        HStack(spacing: 12) {
            Text(item.start.map { Addons.fmtClock($0) } ?? "any time")
                .font(.fredoka(15, 700))
                .monospacedDigit()
                .foregroundStyle(RC.ink2)
                .frame(width: 70, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.fredoka(18, 600))
                    .foregroundStyle(RC.ink)
                if let end = item.end {
                    Text("till \(Addons.fmtClock(end))").font(.fredoka(13, 500)).foregroundStyle(RC.ink2)
                }
            }
            Spacer(minLength: 6)
            Image(systemName: Self.icon(item.source))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(RC.ink2)
                .accessibilityLabel(Self.sourceName(item.source))
            if editing {
                Button {
                    if item.source == .mine { state.deletePlanItem(item.id) } else { confirmOutside = item }
                } label: {
                    Image(systemName: "trash").font(.system(size: 15, weight: .semibold)).foregroundStyle(RC.ink)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.tap)
                .accessibilityLabel("delete \(item.title)")
            }
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .onTapGesture {
            guard editing else { return }
            if item.source == .mine {
                if let mine = state.planItems.first(where: { $0.id == item.id }) { editingItem = mine }
            } else {
                editingOutside = item
            }
        }
    }

    /// one calendar icon for every row (Ethan, Nov 30: the person icon on
    /// their own items was confusing). Where it's from is in the label.
    static func icon(_ s: TodayItem.Source) -> String { "calendar" }

    static func sourceName(_ s: TodayItem.Source) -> String {
        switch s {
        case .mine: return "your item"
        case .calendar: return "from your calendar"
        case .reminder: return "from reminders"
        }
    }

    /// nothing today: say so, with the two real ways to fill it
    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(state.calendar.on ? "nothing planned today. add something and rilo plans around it."
                 : "nothing planned yet. add something or connect your calendar. rilo plans around it.")
                .font(.fredoka(17, 600))
                .foregroundStyle(RC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button {
                    editingItem = PlanItem(title: "", start: TodayItem.hhmm(Date().addingTimeInterval(3600)))
                } label: { emptyButton("+ add something", filled: true) }
                .buttonStyle(.tap)
                if !state.calendar.on {
                    Button {
                        state.cameFrom = .plan
                        state.go(.calendar)
                    } label: { emptyButton("connect calendar", filled: false) }
                    .buttonStyle(.tap)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sticker(fill: RC.card, radius: 22, drop: 3)
    }

    private func emptyButton(_ title: String, filled: Bool) -> some View {
        Text(title)
            .font(.fredoka(15, 700))
            .foregroundStyle(filled ? .white : RC.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Capsule().fill(filled ? RC.greenDeep : .white))
            .overlay(Capsule().strokeBorder(RC.line, lineWidth: 1.5))
    }

    // MARK: tell rilo what to change (rules, then the on-device model)

    private var tellBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            if thinking {
                RiloLoader(size: 40, text: "rilo's on it…")
            } else if let reply {
                Text(reply)
                    .font(.fredoka(16, 600))
                    .foregroundStyle(RC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let edit = pending {
                    HStack(spacing: 8) {
                        Button {
                            self.reply = state.applyPlanEdit(edit)
                            pending = nil
                        } label: { emptyButton("yes", filled: true) }
                        .buttonStyle(.tap)
                        Button {
                            self.reply = "ok, nothing changed."
                            pending = nil
                        } label: { emptyButton("no", filled: false) }
                        .buttonStyle(.tap)
                    }
                } else if !choices.isEmpty {
                    /* "which one?": tap the one they meant */
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(choices.enumerated()), id: \.offset) { _, choice in
                            Button {
                                choices = []
                                handle(state.confirmOutsideDelete(choice.then))
                            } label: { emptyButton(choice.label, filled: false) }
                            .buttonStyle(.tap)
                        }
                        Button {
                            choices = []
                            self.reply = "ok, nothing changed."
                        } label: { emptyButton("neither", filled: false) }
                        .buttonStyle(.tap)
                    }
                }
            }
            HStack(spacing: 8) {
                TextField("tell rilo what to change", text: $tell, axis: .vertical)
                    .font(.fredoka(17, 600))
                    .lineLimit(1...3)
                    .submitLabel(.send)
                    .focused($tellFocused)
                    .onSubmit(send)
                    .returnSends($tell, send)
                    .padding(.leading, 16)
                    /* room for the X so the text never runs under it */
                    .padding(.trailing, Self.showsClear(tell) ? 44 : 16)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(RC.line, lineWidth: 2))
                    .overlay(alignment: .trailing) {
                        /* the X: erase it all and start over */
                        if Self.showsClear(tell) {
                            Button { tell = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(RC.ink2)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.tap)
                            .accessibilityLabel("clear")
                        }
                    }
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(RC.greenDeep))
                }
                .buttonStyle(.tap)
                .disabled(thinking || tell.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("send")
            }
            /* one "try" line at a time: hidden while Rilo's reply shows */
            if reply == nil && !thinking {
                Text(hint(state.todayItems))
                    .font(.fredoka(13, 500))
                    .foregroundStyle(RC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 6)
    }

    /// the X in the "tell rilo" bar shows once there's something to erase
    static func showsClear(_ text: String) -> Bool { !text.isEmpty }

    /// examples from their real plan: a move names an item that's really
    /// on it (an hour later), never a made-up one. "sync my calendar" only
    /// when there's a calendar to sync.
    private func hint(_ items: [TodayItem]) -> String {
        let q = { (s: String) in "\u{201C}\(s)\u{201D}" }
        let sync = state.calendar.on ? " or \(q("sync my calendar"))" : ""
        guard let first = items.first else {
            return "try \(q("add guitar 5-6"))\(sync). stays on your phone."
        }
        let from = first.start.map(Addons.toMins) ?? 17 * 60
        let to = from + 60 < 24 * 60 ? from + 60 : max(0, from - 60)
        let h = to / 60, m = to % 60
        let h12 = h % 12 == 0 ? 12 : h % 12
        let at = m == 0 ? "\(h12)\(h >= 12 ? "pm" : "am")" : Addons.fmtClock(PlanTell.hhmm(to))
        let add = state.calendar.on ? ", \(q("add guitar 5-6"))" : " or \(q("add guitar 5-6"))"
        return "try \(q("move \(first.title) to \(at)"))\(add)\(sync). stays on your phone."
    }

    private func send() {
        let text = tell.trimmingCharacters(in: .whitespacesAndNewlines)
        /* the keyboard goes either way, so the tab bar is back */
        tellFocused = false
        KeyboardDismiss.close()
        guard !text.isEmpty, !thinking else { return }
        thinking = true
        reply = nil
        pending = nil
        choices = []
        #if DEBUG
        let now = DemoSeed.arg("-tellnow").map { Addons.toMins($0) }
        #else
        let now: Int? = nil
        #endif
        Task { @MainActor in
            /* the rules first; the model gives up after 20s by itself */
            let out = await state.tellPlan(text, nowMins: now)
            if case .say = out {} else { tell = "" }
            handle(out)
            thinking = false
        }
    }

    /// show what Rilo made of it: do it, ask first, ask which one, or say
    private func handle(_ out: PlanTell.Outcome) {
        pending = nil
        choices = []
        switch out {
        case .edit(let edit):
            reply = state.applyPlanEdit(edit)
        case .ask(let question, let edit):
            reply = question
            pending = edit
        case .choose(let question, let list):
            reply = question
            choices = list
        case .say(let line):
            reply = line
        }
    }
}

/// add or change one of their own items: title, start, optional end, and
/// the weekdays it repeats on (none = today only)
struct PlanItemEditor: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State var item: PlanItem
    let isNew: Bool
    /// a calendar event / reminder: saving changes it THERE (the same
    /// item), and the editor says where the change goes
    var outside: TodayItem? = nil
    @State private var hasEnd = false
    /// a reminder with no time: off until they give it one
    @State private var hasTime = true
    /// iOS said no to a change / delete: the honest line, editor stays open
    @State private var refused: String? = nil
    /// "delete it there too?" for a calendar event / reminder
    @State private var confirmDelete = false

    private func date(_ hhmm: String) -> Date {
        let m = Addons.toMins(hhmm)
        return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }

    var body: some View {
        NavigationStack {
            Form {
                if let refused {
                    Section {
                        Text(refused)
                            .foregroundStyle(RC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let outside {
                    Section {
                        Label(outside.source == .calendar ? "from your calendar" : "from your reminders",
                              systemImage: PlanView.icon(outside.source))
                            .foregroundStyle(RC.ink2)
                    } footer: {
                        Text("changing it here changes your \(outside.source == .calendar ? "calendar" : "reminders") too.")
                    }
                }
                TextField("what is it?", text: $item.title)
                if outside?.source == .reminder { Toggle("has a time", isOn: $hasTime) }
                if hasTime {
                DatePicker("starts", selection: Binding(get: { date(item.start.isEmpty ? "09:00" : item.start) },
                                                        set: { item.start = TodayItem.hhmm($0) }),
                           displayedComponents: .hourAndMinute)
                }
                if outside?.source != .reminder {
                /* a calendar event always has an end: no "ends" switch */
                if outside?.source != .calendar {
                Toggle("ends", isOn: $hasEnd)
                    .onChange(of: hasEnd) { _, on in
                        /* an end an hour after the start, not the start itself
                           (which saved as no end at all) */
                        if on && item.end == nil { item.end = PlanTell.hhmm(Addons.toMins(item.start) + 60) }
                    }
                }
                if hasEnd || outside?.source == .calendar {
                    DatePicker("ends at", selection: Binding(get: { date(item.end ?? item.start) },
                                                             set: { item.end = TodayItem.hhmm($0) }),
                               displayedComponents: .hourAndMinute)
                }
                }
                if outside == nil {
                Section("repeats on (leave blank for today only)") {
                    HStack {
                        ForEach(Addons.SCHOOL_DAYS, id: \.self) { d in
                            let on = item.days.contains(d)
                            Button(String(d.prefix(2))) {
                                if on { item.days.removeAll { $0 == d } } else { item.days.append(d) }
                            }
                            .buttonStyle(.borderless)
                            .font(.system(size: 14, weight: on ? .bold : .regular))
                            .foregroundStyle(on ? RC.greenDeep : RC.ink2)
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel(ScheduleCard.DAY_NAME[d] ?? d)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                }
                if !isNew {
                    Button("delete", role: .destructive) {
                        /* a calendar event / reminder is deleted THERE: ask
                           first, like the list's trash */
                        if outside != nil { confirmDelete = true; return }
                        state.deletePlanItem(item.id)
                        dismiss()
                    }
                }
            }
            /* no empty band between the title bar and the first row */
            .contentMargins(.top, 4, for: .scrollContent)
            .confirmationDialog(outside.map { "\($0.title) is in \($0.source == .calendar ? "your calendar" : "your reminders"). delete it there too?" } ?? "",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("delete", role: .destructive) {
                    guard let outside else { return }
                    /* iOS said no: stay open and say so */
                    guard state.deleteOutsideItem(outside) else { refused = AppState.deleteRefused(outside); return }
                    dismiss()
                }
                Button("cancel", role: .cancel) {}
            }
            .navigationTitle(isNew ? "add something" : "edit it")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("save") {
                        if let outside {
                            var end = hasEnd ? item.end : nil
                            if let e = end, Addons.toMins(e) <= Addons.toMins(item.start) { end = nil }
                            if item.start.isEmpty && hasTime { item.start = "09:00" }
                            let r = state.changeOutsideResult(outside, title: item.title, start: hasTime ? item.start : nil, end: end)
                            /* iOS said no: stay open and say so, never close silently */
                            guard r.ok else { refused = r.said; return }
                            dismiss()
                            return
                        }
                        var i = item
                        i.title = i.title.trimmingCharacters(in: .whitespaces).lowercased()
                        if !hasEnd { i.end = nil }
                        /* an end before the start isn't an end */
                        if let e = i.end, Addons.toMins(e) <= Addons.toMins(i.start) { i.end = nil }
                        if i.days.isEmpty { i.date = state.dateKey } else { i.date = nil }
                        if isNew { state.addPlanItem(i) } else { state.updatePlanItem(i) }
                        dismiss()
                    }
                    .disabled(item.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .onAppear {
            hasEnd = item.end != nil
            /* a calendar event always ends: show (and save) its end */
            if outside?.source == .calendar {
                hasEnd = true
                if item.end == nil { item.end = PlanTell.hhmm(Addons.toMins(item.start) + 60) }
            }
            hasTime = !(outside?.source == .reminder && item.start.isEmpty)
        }
    }
}

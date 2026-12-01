import Foundation

/// DEMO/DEBUG ONLY: launch arguments for screenshots.
///   -screen <name>   jump straight to that screen (web names, see Screen)
///                    with sensible demo state, e.g. home has a name, picked
///                    apps and Rilo-built limits
///   -screen foundation[-<theme>]   the Phase 1 FoundationPreview
///   -theme <id>      grass | bamboo | sakura | sunset | snow
///   -beat <0|1|2>    Your number on that beat, settled (no auto-advance)
///   -picked          Rather with gym + studying already picked;
///                    pickapps with tiktok, instagram, youtube ticked
///   -appsheet [-appquery <text>]   pickapps with the add-app sheet open
///   -permsheet / -permdenied   permission with the iOS alert / the deny branch
///   -hold            crunching stays put (no 1.5s auto-advance)
///   -handoff         home with Rilo's hand-off running (then the tour)
///   -tourstep <n>    start the Meet Rilo tour on step n (with -tour)
///   -creatoractive [-creatoralert nudge|kicked|time-up]   creator with a
///                    10-min posting session running (and that pop-up up)
///   -askday <n>      first-week question of day n is waiting (the demo
///                    panel's "day n" button), e.g. plan with -askday 2
///   -planask / -planedit / -planbottom   plan with Rilo's questions open /
///                    editing / scrolled to the end (PlanView)
///   -demopanel       the demo panel starts open
///   -stepdown        this week's step-down offered (home)
///   -screen strictcard  the strict mode card alone (StrictCardPreview), with
///                    -strictpicking / -strictshowing / -strictconfirm
///   -strict          strict mode on (1 week, all day); -strictending: and
///                    its 24h switch-off countdown running
///   -pending         limits: a loosening change waiting its 24h (with -strict)
///   -limitsscroll <app|bottom>   limits scrolled to that card / the end
///   -limitsmode <app>=<blocked|limited|free>   set one app's mode first
///   -breakmins <5|10|15>   break with that length; -suggestnth <n>: suggestion
///                    after n taps of "suggest something else"
///   -outofopens / -passused / -strict   shield, intercept, whyopen with
///                    tiktok out of opens / the pass used / strict mode on
///   -banner          shield with Rilo's notification down
///   -waitdone        intercept with the wait already run down
///   -bypass pass|borrow [-reason <text>]   intercept with that sheet up
///   -whyreason <id> / -whystage reason|what|push|length / -whylength
///                    quick|full / -why <text>   whyopen on that step
///   -appkind pass|always / -burned <min>   appopen as a pass / always-
///                    allowed session, or with that many minutes burned
///   -loosen          the "making it easier?" sheet (BypassGuiltOverlay)
///   -youscroll <id>  you tab scrolled to that part (see YouView), -youloosen
///                    strict-wait|strict-now: its "making it easier?" sheet up
///   -calendaron [-calsources a,b] / -calsheet <which>   calendar connected
///                    (with those sources) / with that system sheet up
///   -goalhours <h>   the daily goal set to h hours
///   -planrule <kind> that plan picked (daily | opens | blocktime)
///   -nightcustom     nighttime on "another time" with the field open
///   -scrollbottom    progress scrolled to the end (also Home)
///   -picksel <skin> / -pickscroll   pickrilo previewing that skin / with
///                    the grid scrolled to the end
///   -buddycode <CODE> / -buddyfriends <n> / -nudged / -buddysaid <text>
///                    buddies with a code, n demo friends, the first nudged,
///                    and that line under the invite card
///   -plan year|month|free   paywall / upgrade with that row selected
///   -resultstaps     results with a tester's onboarding taps counted
///   -settingscheck   (with -screen you) run SettingsCheck, see that file
///   -flowcheck       (no -screen) run FlowCheck: every flow, from a wiped
///                    save; results in Documents/flowcheck.txt
///   -openbanner [-unlockapp k] / -savednote   Home's "you're all set" banner
///                    / "relocked early" toast (both go by themselves in 3s)
///   -apps N / -usedmins N   Home with N watched apps / that much used today
///   -editcal         (with -screen plan -planday -calendaron) the editor open on the calendar event
///   -planday         (with -screen plan) aligners, basketball, practice today;
///                    -tell "<words>" types and sends it to "tell rilo" (with
///                    -tellnow HH:MM as the time now)
///   -historydays N   progress with N past days of history
///   -wear <skin>     enough xp for that skin, wearing it
///   -toaststay       toasts/banners stay up (no 3s) for screenshots
///   -suggestions8    8 answered suggestions (what rilo knows shows 5);
///                    with -screen you -openknows -knowsbottom
///   -notifynow       schedule the check-in reminder 5 seconds out
///   -askpermission   show the notification permission prompt
///   (no -screen)     a normal launch: whatever was saved comes back
///   -tour            keep the Meet Rilo tour on the tab screens (off by
///                    default so screenshots show the screen itself)
/// The seed runs the same AppState actions onboarding does, so the numbers
/// are the real ones. Taps made while seeding aren't tracked.
enum DemoSeed {
    /// -openbanner / -savednote wait this long (or -toastdelay s) so the
    /// 3s toast isn't used up behind the simulator's slow launch screen
    static var toastDelay: Double { arg("-toastdelay").flatMap(Double.init) ?? 10 }

    static var arguments: [String] { ProcessInfo.processInfo.arguments }

    /// a DEBUG-only on/off launch argument (always false in release)
    static func flag(_ key: String) -> Bool {
        #if DEBUG
        return arguments.contains(key)
        #else
        return false
        #endif
    }

    /// a DEBUG-only launch argument's value (always nil in release, so no
    /// demo screen or seed can ever show in a TestFlight / App Store build)
    static func arg(_ key: String) -> String? {
        #if DEBUG
        guard let i = arguments.firstIndex(of: key), i + 1 < arguments.count else { return nil }
        return arguments[i + 1]
        #else
        return nil
        #endif
    }

    static var screenArg: String? { arg("-screen") }

    /// `-screen foundation` / `foundation-<theme>`
    static var foundation: (on: Bool, theme: String?) {
        guard let s = arg("-screen"), s.hasPrefix("foundation") else { return (false, nil) }
        let theme = s.split(separator: "-").dropFirst().first.map(String.init)
        return (true, theme)
    }

    /// The AppState the app starts with.
    @MainActor private static weak var keptState: AppState?

    @MainActor
    static func launch() -> AppState {
        #if DEBUG
        if arguments.contains("-selfcheck") { SelfCheck.run() }
        /* a seeded screen always starts from a fresh account (the saved xp
           and level would otherwise carry over from the last launch) */
        /* -keepabout: what "about you" had saved survives (the restart test) */
        let keptAbout = arguments.contains("-keepabout") ? Storage.loadState().about : nil
        if screenArg != nil { Storage.clearState() }
        defer {
            if let keptAbout, !keptAbout.facts.isEmpty || !keptAbout.answeredQs.isEmpty {
                keptState?.about = keptAbout
            }
        }
        /* -flowcheck: every flow from a brand-new account (FlowCheck) */
        if arguments.contains("-flowcheck") { Storage.clearState() }
        #endif
        let state = AppState()
        keptState = state
        if let theme = arg("-theme") { state.theme = theme }
        /* the strict card preview: seed like the You tab */
        if screenArg == "strictcard" { seed(state, for: .you) }
        if let raw = arg("-screen"), let screen = Screen(rawValue: raw) {
            seed(state, for: screen)
        }
        #if DEBUG
        /* -settingscheck: tap through every You-tab setting in code */
        if arguments.contains("-settingscheck") {
            Task { @MainActor in await SettingsCheck.run(state) }
        }
        /* -liveactivity: start the session Live Activity (simulator check of
           the lock screen + Dynamic Island look) */
        if arguments.contains("-liveactivity") {
            var rules = RiloShared.rules
            rules.apps["youtube"] = SharedApp(mode: "limited", shielded: true, opensLeft: 2.5, minutesPerOpen: 15,
                                              lockKind: nil, opensPerDay: 3)
            RiloShared.rules = rules
            /* -lakind daily|free: the pool / block time look; -laname none: no name known */
            let kind = arg("-lakind") ?? "open"
            let key = arg("-laname") == "none" ? "app-123456789" : "youtube"
            if kind != "open" { rules.apps["youtube"]?.mode = "free"; RiloShared.rules = rules }
            let s = SharedSession(app: key, kind: kind, minutes: kind == "daily" ? 161 : 15, startedAt: RiloShared.nowMs - 260_000)
            let why = RiloLiveActivity.start(s, from: "debug")
            FileHandle.standardError.write(Data("[liveactivity] \(why ?? "started")\n".utf8))
        }
        /* -sessionbar: an open running (the session bar on every tab) */
        if arguments.contains("-sessionbar") {
            /* after the other seeds (-apps, -planrule, -usedmins), so it's
               that plan's kind of session: the pool on the daily limit */
            Task { @MainActor in
                guard let app = state.tracked.first else { return }
                let kind = state.sessionKind(app)
                let cap = kind == "open" ? 10 : state.planOpenMinutes(app)
                state.session = Session(app: app, cap: cap, carried: 0, charged: 0, kind: kind,
                                        minutes: kind == "open" ? 10 : StartPlan.SESSION_MINS, startedAt: JS.nowMs - 78_000)
            }
        }
        /* -focusfield N: the keyboard up on the Nth field (screenshots) */
        FocusField.runIfAsked()
        /* -calendaron: the demo calendar connected (what rilo knows ▸ calendar) */
        if arguments.contains("-calendaron") {
            state.calendar.on = true
            state.calendarEvents = MockAI.DEMO_CALENDAR + [CalendarEvent(day: "sun", at: "10:00", title: "church", kind: "other", repeats: true)]
        }
        /* -patterns: a few "bored" unlocks after school (what rilo knows ▸ patterns) */
        if arguments.contains("-patterns") {
            let cal = Calendar.current
            state.checkins = (0..<4).map { i in
                let d = cal.date(bySettingHour: 15, minute: 10 * i, second: 0, of: Date().addingTimeInterval(-86_400 * Double(i))) ?? Date()
                return Checkin(app: "tiktok", reason: "bored", why: "bored", promised: 10, length: "full", cost: 1,
                               at: d.timeIntervalSince1970 * 1000, date: state.dateKey)
            }
        }
        /* -dripday N: the first-week question day (home ask cards) */
        if let n = arg("-dripday").flatMap(Int.init) { state.drip = Drip(day: n, done: [], askedOn: 0) }
        /* -noabout: nothing known about them yet (the "e.g. skating" asks) */
        if arguments.contains("-noabout") { state.about = About(on: [:], migrated: true) }
        /* -passes N: N emergency passes already used today (mad Rilo) */
        if let n = arg("-passes").flatMap(Int.init) { state.day.passes = n }
        /* -strict: strict mode on */
        if arguments.contains("-strict") { state.strict.on = true }
        /* -outofopens2: the first limited app has no opens left */
        if arguments.contains("-outofopens2"), let app = state.tracked.first(where: { state.settingOf($0).mode == .limited }) {
            state.day.opensUsed[app] = state.totalOpensFor(app)
        }
        /* -openbanner: Home's "you're all set for <app>" banner */
        if arguments.contains("-openbanner") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(DemoSeed.toastDelay))
                state.showOpenBanner(arg("-unlockapp") ?? "instagram")
            }
        }
        /* -suggestions8: 8 answered suggestions (what rilo knows keeps 5);
           the oldest is 👎'd so its 7-day hide can be checked */
        if arguments.contains("-suggestions8") {
            SuggestFeedback.clearAll()
            for (i, t) in ["go for a walk", "read 10 pages", "text a friend", "stretch for 5 min",
                           "draw something", "shoot some hoops", "make a snack", "film a trick shot"].enumerated() {
                SuggestFeedback.record(t, done: i % 3 != 0)
                Thread.sleep(forTimeInterval: 0.002)
            }
        }
        /* -apps N: Home with N watched apps (0, 1, or 4+ adds more) */
        if let n = arg("-apps").flatMap(Int.init) {
            let all = ["tiktok", "instagram", "youtube", "snapchat", "x", "reddit"]
            state.apps = PickedApps(on: Dictionary(uniqueKeysWithValues: all.prefix(max(0, n)).map { ($0, true) }), extra: n > 5 ? ["reddit"] : [])
        }
        /* -planday: a Plan tab with change aligners, basketball and practice */
        if flag("-planday") {
            state.planItems = [
                PlanItem(title: "basketball", start: "13:30", end: "15:00", date: state.dateKey),
                PlanItem(title: "practice", start: "17:00", end: "18:30", date: state.dateKey),
                PlanItem(title: "reminder: change aligners", start: "21:00", date: state.dateKey),
            ]
            /* and a calendar event today (with -calendaron), so tell-rilo can move it */
            if let demo = state.calendarService as? DemoCalendarService {
                demo.week.append(CalendarEvent(day: state.weekdayKey, at: "19:30", title: "study group", kind: "study",
                                               end: "20:30", id: "ev-planday"))
            }
        }
        /* -usedmins N: today's screen time in the locked apps (over the goal) */
        if let m = arg("-usedmins").flatMap(Double.init) {
            state.day.used = ["tiktok": m * 0.6, "instagram": m * 0.4]
        }
        /* -historydays N: N past days scored (progress with 0 / 1 / 30) */
        if let n = arg("-historydays").flatMap(Int.init) {
            let cal = Calendar.current
            state.history = (0..<max(0, n)).reversed().map { i in
                let d = cal.date(byAdding: .day, value: -(i + 1), to: Date()) ?? Date()
                let used = Double(90 + (i * 37) % 120)
                return HistoryDay(date: JS.isoDay(d), used: used, goal: 150, hit: used <= 150)
            }
            state.streak = min(n, 4)
        }
        /* -wear <skin>: enough xp for that skin, and wearing it (restart test) */
        if let skin = arg("-wear") {
            let lvl = Levels.skinInfo(skin).level
            state.xp = Levels.LEVEL_XP[max(0, min(Levels.LEVEL_XP.count - 1, lvl - 1))] + 5
            state.level = Levels.levelFor(state.xp)
            state.chosenRilo = skin
        }
        /* -savednote: Home's "relocked early. that cost half an open." toast */
        if arguments.contains("-savednote") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(DemoSeed.toastDelay))
                state.savedNote = SavedNote(app: "tiktok", mins: 6, cost: state.planRule.kind == "opens" ? 0.5 : 0)
            }
        }
        /* -unlockto breathe|open|passbreathe: walk the unlock flow to that step for the
           first picked app (-unlockapp key to choose; screenshots) */
        if let to = arg("-unlockto") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                let app = arg("-unlockapp") ?? state.tracked.first(where: { state.settingOf($0).mode == .limited }) ?? state.tracked.first ?? "tiktok"
                state.checkIn(app, via: "screenshot")
                if to == "unlock" { return }
                if to == "pass" { state.passTapped(); return }
                if to == "passbreathe" {
                    state.passTapped()
                    state.unlockReasonPicked(CheckInView.REASONS[0])
                    return
                }
                state.unlockTapped()
                if to == "instead" { return }
                state.insteadStillNeed()
                if to == "reason" { return }
                state.unlockReasonPicked(CheckInView.REASONS[0])
                if to == "open" { state.breatheFinished(now: state.breatheStartedAt + Double(state.breatheWait) * 1000) }
            }
        }
        /* -unlockwalk: the real unlock screens, step by step (UnlockWalk) */
        if arguments.contains("-unlockwalk") {
            Task { @MainActor in await UnlockWalk.run(state) }
        }
        /* -flowcheck: walk every flow in code, see Models/FlowCheck */
        if arguments.contains("-flowcheck") {
            Task { @MainActor in await FlowCheck.run(state) }
        }
        /* -notifynow: the check-in reminder 5 seconds out (asks permission
           first if it hasn't been asked) */
        if arguments.contains("-notifynow") { RiloNotifications.shared.checkinIn5s() }
        /* -askpermission: the notification prompt, the way PermissionView's
           "allow" triggers it */
        if arguments.contains("-askpermission") { RiloNotifications.shared.askPermission() }
        #endif
        return state
    }

    /// screens that come before the user has picked anything
    private static let blank: [Screen] = [.welcome, .name, .pickapps]

    @MainActor
    /// the screenshots' "about you": sports (basketball, hoop at home),
    /// music (guitar), reading; why: better grades
    static var sampleAbout: About {
        var a = About(on: [:], tiles: ["sports", "music", "reading"],
                      details: ["sports": ["basketball", AboutModel.HOME_PRACTICE], "music": ["guitar"]],
                      why: "better grades", migrated: true)
        a.whys = ["better grades", "get better at my thing"]
        a.facts = ["plays basketball, has a hoop at home", "wants to make varsity", "has a bio test friday"]
        return a
    }

    static func seed(_ state: AppState, for screen: Screen) {
        Track.muted = true
        defer { Track.muted = false }

        if !blank.contains(screen) {
            state.name = "Ethan"
            state.apps = PickedApps(on: ["tiktok": true, "instagram": true, "youtube": true, "snapchat": true],
                                    extra: [])
        }
        let past: [Screen] = [.permission, .hours, .crunching]
        if !blank.contains(screen) && !past.contains(screen) {
            /* what Permission → Hours → Crunching → Rather do */
            state.screenTime = true
            state.startFromApps(true)
            state.rather = ["gym", "studying"]
            state.about = Rather.applyRather(state.about, state.rather, [])
            state.buildPlanFor(state.rather)
            /* round 8: what they picked, as tiles */
            state.about = sampleAbout
        }
        /* About you: empty on step 1, sample picks for the later steps
           (-aboutstep N opens on that step) */
        if screen == .aboutyou {
            let step = arg("-aboutstep").flatMap(Int.init) ?? 0
            state.about = step > 0 ? sampleAbout : About(on: [:], migrated: true)
            if step == 2 { state.about.why = nil }
        }

        let tabs = Screen.tourScreens + [.limits, .creator, .daysummary, .shield, .appopen, .intercept,
                                         .whyopen, .suggestion, .tired, .break, .levelup,
                                         .sharecard, .buddies, .nightcheckin, .nighttime, .calendar,
                                         .talkchat, .upgrade, .results, .habittimer]
        if tabs.contains(screen) {
            state.planChoice = "trial"
            state.isPro = true
            state.introTourDone = !arguments.contains("-tour")
            state.day.used = ["tiktok": 38, "instagram": 22]
            state.day.opensUsed = ["tiktok": 1, "instagram": 0.5]
            /* a session a few minutes ago, so Rilo isn't "chilling" */
            state.day.lastBlockedAt = JS.nowMs - 5 * 60000
            state.day.sinceBlocked = 0
        }

        /* -picked: PickApps with tiktok, instagram and youtube ticked */
        if screen == .pickapps && arguments.contains("-picked") {
            state.apps = PickedApps(on: ["tiktok": true, "instagram": true, "youtube": true], extra: [])
        }

        switch screen {
        case .shield, .intercept, .whyopen, .suggestion, .tired, .break, .checkin:
            state.session.app = "tiktok"
            state.opens = OpenCounts(date: state.dateKey, counts: ["tiktok": 4])
            /* sub-states of the pop-up (Intercept): */
            /* -outofopens: tiktok's opens are all spent today */
            if arguments.contains("-outofopens") {
                state.day.opensUsed["tiktok"] = state.totalOpensFor("tiktok")
            }
            /* -passused: today's emergency pass is gone */
            if arguments.contains("-passused") { state.day.passes = Limits.PASSES_PER_DAY }
            /* -strict: strict mode on (15s wait, no halves, no borrowing) */
            if arguments.contains("-strict") { state.strictOn(days: 7, when: "all") }
            /* -banner: the shield with Rilo's notification down */
            if screen == .shield && arguments.contains("-banner") { state.banner = true }
        case .appopen:
            let s = state.settingOf("tiktok")
            let kind = arg("-appkind") ?? "open"
            state.session = Session(app: "tiktok", cap: kind == "pass" ? state.passMinutes("tiktok") : Double(s.minutes),
                                    carried: 0, charged: 0, kind: kind, minutes: s.minutes)
        case .daysummary:
            let goal = Double(state.goalMins)
            state.dayResult = DayResult(used: goal - 25, goal: goal, hit: true, xp: 80, streak: 3,
                                        under: 25, repeated: false)
        case .creator where arguments.contains("-creatoractive"):
            state.creator.active = CreatorActive(task: "post", duration: 10, startedAt: JS.nowMs - 3 * 60000)
        case .levelup:
            /* what the You tab's "demo: +500 xp" does to the web's fresh
               account (320 xp, level 2): 820 xp, level 4, shades unlocked */
            state.xp = 820
            state.level = 4
            state.pendingSkin = "shades"
        case .buddies:
            /* -buddycode <CODE>: an invite code made; -buddyfriends <n>: that
               many demo friends joined; -nudged: the first one nudged */
            if let c = arg("-buddycode") { state.buddies.code = c }
            if let n = arg("-buddyfriends").flatMap(Int.init) {
                state.buddies.friends = MockAI.DEMO_FRIENDS.prefix(n).map { f in
                    var f = f; f.code = "ABC123"; return f
                }
                if arguments.contains("-nudged"), !state.buddies.friends.isEmpty {
                    state.buddies.friends[0].nudged = true
                }
            }
        case .rather:
            /* arrives with nothing picked, like onboarding; -picked keeps gym + studying */
            if !arguments.contains("-picked") { state.rather = [] }
        case .you:
            /* what the web shows right after onboarding + the trial */
            state.xp = 320
            state.level = 2
        case .upgrade:
            state.isPro = false
            state.planChoice = "free"
            /* opened from the You tab's "see rilo pro", so back goes there */
            state.cameFrom = .you
        case .results where arguments.contains("-resultstaps"):
            /* -resultstaps: the taps a tester makes walking onboarding as
               Ethan, then opening the demo panel (what the web shot shows) */
            Track.muted = false
            Track.resetCounts()
            track("screentime", "allowed")
            track("limits", "built from onboarding · allows 120m")
            track("paywall", "start free trial")
            track("demo", "usage under")
            Track.muted = true
        default:
            break
        }
        if arguments.contains("-handoff") {
            state.introTourDone = false
            state.handoff = true
        }
        /* -plan year|month|free: the paywall with that row selected */
        if let p = arg("-plan") { state.plan = p }
        /* -goalhours <h>: the daily goal moved (You's goal stepper) */
        if let g = arg("-goalhours"), let h = Double(g) { state.time.goal = h }
        /* -planrule daily|opens|blocktime: that plan picked (cards open on it) */
        if let r = arg("-planrule") {
            state.applyPlanRule(r)
        }
        /* -habits: habits on with 2 habits (-habits3: 3); -habitsdone N: the
           first N done, their rewards waiting ("claim +10 min", the reward
           screen); -habitsclaimed: …and claimed; -habitrunning: the next
           one's timer 5 min in (the timer screen shows it); -habitreset:
           it started over because they opened a blocked app */
        /* a seeded screen never inherits the last run's habits (saved on
           their own key) or the monitor's "done" list */
        RiloShared.habitWatch = HabitWatch()
        if !arguments.contains("-habits") && !arguments.contains("-habits3") { state.habits = Habits() }
        if arguments.contains("-habits") || arguments.contains("-habits3") {
            var list = [Habit(id: "h1", name: "read my bible", mins: 20),
                        Habit(id: "h2", name: "shoot hoops", mins: 20)]
            if arguments.contains("-habits3") { list.append(Habit(id: "h3", name: "practice piano", mins: 30)) }
            state.habits = Habits(on: true, list: list, day: HabitDay(date: state.dateKey))
            state.habitOpen = "h1"
            let n = arg("-habitsdone").flatMap(Int.init) ?? 0
            for h in state.habits.list.prefix(n) {
                state.startHabit(h.id, now: JS.nowMs - Double(h.mins) * 60_000)
                state.finishHabit(h.id)
                if arguments.contains("-habitsclaimed") { state.claimHabitReward(h.id) }
            }
            let next = state.habits.list.dropFirst(n).first?.id ?? "h1"
            if arguments.contains("-habitrunning") || arguments.contains("-habitreset") {
                state.habitOpen = next
                state.startHabit(next, now: JS.nowMs - 5 * 60_000)
            }
            if arguments.contains("-habitreset") { state.resetHabitTimersForUnlock() }
        }
        /* -calendaron [-calsources Notes,Reminders]: the demo calendar connected */
        if arguments.contains("-calendaron") {
            state.calendar = CalendarLink(on: true, which: "Demo Calendar",
                                          sources: arg("-calsources")?.split(separator: ",").map(String.init) ?? [])
        }
        /* -loosen: Rilo's "making it easier?" sheet for a looser tiktok limit */
        if arguments.contains("-loosen") {
            var next = state.settingOf("tiktok")
            next.opens += 1
            state.loosenAsk = LoosenAsk(app: "tiktok", next: next)
        }
        /* -stepdown: this week's step-down is on offer (Home's StepDown card) */
        if arguments.contains("-stepdown") {
            state.step = StepState(week: state.program.week, app: "", status: "offered")
        }
        /* -limitsmode app=mode: one app's setting changed first */
        if let lm = arg("-limitsmode"), let eq = lm.firstIndex(of: "="),
           let mode = AppMode(rawValue: String(lm[lm.index(after: eq)...])) {
            let app = String(lm[..<eq])
            var s = state.settingOf(app); s.mode = mode
            state.appSettings[app] = s
        }
        /* -strict / -strictending: strict mode on, and winding down */
        if arguments.contains("-strict") || arguments.contains("-strictending") || screenArg == "strictcard" && arguments.contains("-strictconfirm") {
            state.strict = StrictState(on: true, days: 7, when: "all",
                                       endingAt: arguments.contains("-strictending") ? JS.nowMs + 24 * 60 * 60 * 1000 - 19 * 60000 : nil)
        }
        /* -pending: a loosening change on the first limited app, waiting its 24h */
        if arguments.contains("-pending"),
           let app = state.tracked.first(where: { state.settingOf($0).mode == .limited }) {
            let prev = state.settingOf(app)
            var next = prev; next.opens += Limits.OPEN_STEP
            state.pending = [Limits.makePending(app: app, prev: prev, next: next, now: JS.nowMs - 18 * 60000)]
        }
        /* -askday N: what the demo panel's "day N · ..." button does */
        if let d = arg("-askday"), let n = Int(d) { state.demoAskDay(n) }
        state.jump(to: screen)
        #if DEBUG
        /* -beat N: Your number on that beat, settled (YourNumberView) */
        if let b = arg("-beat"), let n = Int(b) { state.numberBeat = n }
        #endif
    }
}

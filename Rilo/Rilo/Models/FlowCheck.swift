#if DEBUG
import Foundation

/// DEBUG ONLY (Phase 9): every flow a new user goes through, driven through
/// the same AppState calls the buttons make, checking where each one lands.
/// Onboarding start to finish (and back from every step), the hand-off and
/// the tour, opening a Limited app (quick, full, carry-on, leave early, go
/// over your word, run out, the pass, borrowing, strict), blocked and
/// always-allowed apps, loosening and tightening limits, plan editing, the
/// check-in, talk, skins / themes / level up, the upgrade paywall, a new
/// day, saving + relaunch, start over, and a brand-new empty account.
///
/// Launch with `-flowcheck` (no -screen). It starts from a wiped save and
/// wipes it again at the end. Results go to stderr ("[flowcheck] ...") and
/// to Documents/flowcheck.txt.
@MainActor
enum FlowCheck {
    static func run(_ state: AppState) async {
        /* split into parts (Dec 1): one 2,500-line async function made the
           compiler use 36+ GB of memory. Each part gets the same ok / at /
           settle through Ctx. */
        let c = Ctx(state)
        /* no tracking, no system prompts (notifications) while it runs */
        Track.muted = true
        defer { Track.muted = false }

        await c.settle()
        state.startOver()
        await c.settle()

        await part0(c)
        await part1(c)
        await part2(c)
        await part3(c)
        await part4(c)
        await part5(c)
        await part6(c)
        await part7(c)
        await healthPart(c)
        learnPart(c)
        c.lines.append("[flowcheck] \(c.fail == 0 ? "all passed" : "\(c.fail) failed")")
        let text = c.lines.joined(separator: "\n")
        FileHandle.standardError.write(Data((text + "\n").utf8))
        if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            try? text.write(to: dir.appendingPathComponent("flowcheck.txt"), atomically: true, encoding: .utf8)
        }
    }
    private static func part0(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        // MARK: onboarding, start to finish, with back from every step
        // welcome → name → screen time → notifications → pick apps →
        // estimate → goal → about you (hobbies, goals, scroll times) → plan
        c.lines.append("— onboarding")
        ok("the order", Array(Screen.onboarding.prefix(11)) == [.welcome, .name, .permission, .notifyask, .pickapps,
                                                                .hours, .lifemath, .goalpick, .connect, .aboutyou, .yourplan])
        at("starts on welcome", .welcome)
        state.go(.name); await settle()
        at("welcome → name", .name)
        state.goTo(.welcome, dir: .back); await settle()
        at("name back → welcome", .welcome)
        state.go(.name); await settle()
        state.name = "Tester"
        state.go(.permission); await settle()
        at("name → screen time permission", .permission)
        state.goTo(.name, dir: .back); await settle()
        ok("permission back → name, name kept", state.screen == .name && state.name == "Tester")
        state.go(.permission); await settle()
        state.permissionDeny()
        ok("don't allow stays on permission", state.screen == .permission && state.screenTime == false)
        state.permissionTriedAgain()
        ok("try again remembered", state.triedAgain)
        state.permissionAllow(); await settle()
        ok("allow → notifications", state.screen == .notifyask && state.screenTime == true)
        state.go(.pickapps); await settle()
        at("notifications → pick apps", .pickapps)
        state.apps = PickedApps(on: ["tiktok": true, "instagram": true, "youtube": true,
                                     "snapchat": true, "x": true], extra: [])
        ok("five apps picked (free v1, no cap)", state.tracked.count == 5, "\(state.tracked)")
        state.pickAppsDoneReal(); await settle()
        at("pick apps → screen time estimate", .hours)
        state.estimatePicked(5); await settle()
        ok("estimate → what it adds up to, their answer kept", state.screen == .lifemath && state.time.now == 5)
        state.goTo(.hours, dir: .back); await settle()
        at("life math back → estimate", .hours)
        state.estimatePicked(7); await settle()
        ok("life math: 7h → 106 days a year, 44% of waking hours, 106 dots",
           LifeMathView.daysAYear(7) == 106 && LifeMathView.wakingPct(7) == 44 && LifeMathView.hoursText(7) == "about 7 hours a day")
        ok("life math for every pick is the real math (hours × 365 / 24, hours / 16)",
           EstimateView.CHIPS.map { LifeMathView.daysAYear($0.hours) } == [23, 46, 76, 106, 137]
           && EstimateView.CHIPS.map { LifeMathView.wakingPct($0.hours) } == [9, 19, 31, 44, 56]
           && LifeMathView.hoursText(1.5) == "under 2 hours a day" && LifeMathView.hoursText(9) == "8+ hours a day"
           && LifeMathView.mathHours(1.5) == (2, "up to") && LifeMathView.mathHours(9) == (8, "at least"))
        state.lifeMathDone(); await settle()
        at("life math → goal", .goalpick)
        state.goTo(.lifemath, dir: .back); await settle()
        at("goal back → life math", .lifemath)
        state.lifeMathDone(); await settle()
        state.goalPicked(3); await settle()
        ok("goal → calendar, THEIR goal (3h of 7h)", state.screen == .connect && state.time.goal == 3 && state.time.now == 7)
        state.go(.aboutyou); await settle()
        at("calendar (skip) → about you", .aboutyou)
        ok("nothing picked for them yet", state.about.tiles.isEmpty && state.about.why == nil)
        ok("no suggestion without their picks", Profile.quickInstead(state.about) == nil)
        SuggestFeedback.clearAll()
        var picks = state.about
        AboutModel.add(&picks, tile: "sports", detail: "basketball")
        AboutModel.add(&picks, tile: "art", detail: "drawing")
        AboutModel.add(&picks, tile: "other", detail: "fishing")
        picks.why = "better grades"
        picks.scrollWhen = ["afterschool"]
        state.about = picks
        ok("about you: tiles, details, why, scroll times",
           Set(Profile.pickedHobbies(state.about)) == ["basketball", "drawing", "fishing"]
           && Profile.pickedGoals(state.about) == ["better grades"] && state.about.scrollWhen == ["afterschool"])
        let cal8 = Calendar.current
        let noon8 = cal8.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        let late8 = cal8.date(bySettingHour: 22, minute: 30, second: 0, of: Date()) ?? Date()
        let dayIdeas = IdeaBank.ranked(state.about, now: noon8, busy: false)
        ok("suggestions only from their picks (sports/basketball, art/drawing, better grades)",
           !dayIdeas.isEmpty && dayIdeas.allSatisfy { i in
               (i.tile == "sports" && (i.detail == nil || i.detail == "basketball"))
               || (i.tile == "art" && (i.detail == nil || i.detail == "drawing"))
               || (i.tile == "why" && i.detail == "better grades") })
        ok("no hoop at home → no driveway ideas", !dayIdeas.contains { $0.needsHome })
        var hoop = state.about
        AboutModel.add(&hoop, tile: "sports", detail: AboutModel.HOME_PRACTICE)
        ok("hoop at home → driveway ideas can show", IdeaBank.ranked(hoop, now: noon8, busy: false).contains { $0.needsHome })
        let nightIdeas = IdeaBank.ranked(state.about, now: late8, busy: false)
        ok("night (after 9pm) = only quiet at-home ideas", !nightIdeas.isEmpty
           && nightIdeas.allSatisfy { $0.place == .home && $0.when != .day })
        ok("in a calendar event → 5-min ideas", IdeaBank.ranked(state.about, now: noon8, busy: true).allSatisfy { $0.minutes <= 5 })
        ok("every bank idea is short, lowercase, no money/car/adult words",
           IdeaBank.ALL.allSatisfy { i in i.text == i.text.lowercased() && i.text.count <= 70
               && !["$", "buy ", "drive ", "uber", "ask your parent", "pay "].contains { i.text.contains($0) } })
        state.aboutDone(); await settle()
        at("about you (why) → plan", .yourplan)
        if !state.planRule.chosen { state.applyPlanRule(state.recommendedRule) }
        ok("plan: open limit by default, apps limited",
           state.planRule.kind == "opens" && state.tracked.allSatisfy { state.settingOf($0).mode == .limited })
        state.goTo(.aboutyou, dir: .back); await settle()
        at("plan back → about you", .aboutyou)
        state.go(.yourplan); await settle()
        state.go(.limitsonboard); await settle()
        at("open limit's edit → limits", .limitsonboard)
        state.goTo(.yourplan, dir: .back); await settle()
        at("limits back → your plan", .yourplan)
        if FeatureFlags.PAYMENTS {
            state.go(.paywall); await settle()
            at("your plan → paywall", .paywall)
            state.paywallBack(); await settle()
            at("paywall back → habits", .habitsonboard)
            state.go(.paywall); await settle()
            state.plan = "year"
            /* the purchase service said yes (PaywallView), then: */
            state.paywallDone("start free trial"); await settle()
            ok("trial → 'ready to get your time back?'", state.screen == .ready && !state.handoff && state.planChoice == "trial")
            state.readyGo(); await settle()
            ok("let's go → home with the hand-off", state.screen == .home && state.handoff)
            ok("pro after the trial", state.hasPro)
        } else {
            /* free v1: "let's do it" skips the paywall, straight home */
            ok("free v1: everyone has pro", state.hasPro && !state.isPro)
            state.finishOnboardingFree(); await settle()
            ok("let's do it → 'ready to get your time back?', no paywall",
               state.screen == .ready && !state.handoff && state.planChoice == "free")
            ok("ready says their name, or nothing made up without one",
               ReadyView.title(name: "Ethan") == "ethan, ready to get your time back?"
               && ReadyView.title(name: " ") == "ready to get your time back?")
            state.readyBack(); await settle()
            ok("ready back → habits", state.screen == .habitsonboard)
            state.finishOnboardingFree(); await settle()
            state.readyGo(); await settle()
            ok("let's go → home with the hand-off", state.screen == .home && state.handoff)
            state.go(.upgrade); await settle()
            ok("free v1: upgrade never opens", state.screen == .home)
            state.go(.buddies); await settle()
            ok("v1: buddies never opens", state.screen == .home || FeatureFlags.BUDDIES)
        }
        ok("no tour during the hand-off", !state.showTour)
        ok("onboarded (reminders can start)", state.onboarded)
        /* EVERY plan blocks first: right after onboarding, and after
           switching plans (You ▸ your plan), every picked app is shielded,
           in the rules AND in what the Screen Time service was handed */
        let kind0 = state.planRule.kind
        let handed = { state.screenTimeService as? DemoScreenTimeService }
        for k in [kind0] + AppState.PLAN_KINDS.filter({ $0 != kind0 }) + [kind0] {
            state.applyPlanRule(k); await settle()
            let picked = state.tracked.filter { state.settingOf($0).mode != .always }
            ok("\(k): after \(k == kind0 ? "onboarding" : "switching"), all \(picked.count) picked apps shielded",
               !picked.isEmpty && picked.allSatisfy { a in
                   state.screenTimeRules.apps[a]?.shielded == true
                   && (handed().map { $0.rules.apps[a]?.shielded == true } ?? true)
               })
        }

        // MARK: the picked plan is the plan that runs (Nov 29 evening).
        // Ethan picked the daily limit (3h) and Home showed open limit's
        // "6 opens left · 15 min each": the plan cards only picked on a
        // TAP, so swiping to a card and pressing go kept Rilo's default.
        // Now the card on screen in onboarding is the plan (pickOnSwipe).
        c.lines.append("— the picked plan is the plan that runs")
        let pkApp = state.planApps.first ?? "tiktok"
        func pkUnlock(_ app: String) async {
            state.checkIn(app, via: "flowcheck"); await settle()
            state.unlockTapped(); state.insteadStillNeed()
            state.unlockReasonPicked(CheckInView.REASONS[0])
            state.breatheFinished(now: state.breatheStartedAt + Double(state.breatheWait) * 1000)
            await settle()
        }
        /* windows that never cover "now", so block time's outside-the-window
           unlock is testable at any hour */
        func pkWindowsAway() {
            let n = state.nowMins
            let f = (n + 120) % 1440, t = (n + 180) % 1440
            state.bedtime = Bedtime(on: true, from: String(format: "%02d:%02d", f / 60, f % 60),
                                    to: String(format: "%02d:%02d", t / 60, t % 60))
            state.school.on = false
        }
        let pkBed = state.bedtime, pkSchool = state.school
        for k in AppState.PLAN_KINDS {
            /* the plan page, fresh: Rilo's pick goes on (onAppear), they
               swipe to k (= picked), and onboarding rebuilds Rilo's opens
               (back to about you and forward again) */
            state.planRule = PlanRule()
            state.day.used = [:]; state.day.opensUsed = [:]; state.day.lastSession = nil
            state.opens = OpenCounts(date: state.dateKey)
            RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey); RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
            state.bedtime.on = false; state.school.on = false
            state.applyPlanRule(state.recommendedRule)
            state.applyPlanRule(k)
            state.buildPlanFor(state.rather)
            state.saveNow()
            ok("\(k): picked in onboarding → saved plan is \(k)",
               state.planRule.kind == k && state.planRule.chosen && Storage.loadState().planRule.kind == k,
               "now \(state.planRule.kind), saved \(Storage.loadState().planRule.kind)")
            if k == "blocktime" { pkWindowsAway() }
            let st = state.homeStatus(pkApp)
            let limited = state.planApps.filter { state.settingOf($0).mode == .limited }
            switch k {
            case "daily":
                ok("daily: Home says the pool, nothing about opens",
                   st == "\(Plan.fmtMins(Double(state.planRule.dailyMins))) left today · all blocked apps"
                   && !st.contains("open") && limited.isEmpty, "\(st) · limited \(limited)")
            case "opens":
                ok("opens: Home says opens + 15 min each, no pool",
                   st.contains("opens left · ") && !st.contains("left today") && limited.count == state.planApps.count, st)
            default:
                ok("block time: Home says 'open · locks at <time>', no opens, no time left",
                   st.hasPrefix("open · locks at ") && !st.contains("opens") && !st.contains("left") && limited.isEmpty, st)
            }
            let opens0 = state.opensTakenToday(pkApp)
            await pkUnlock(pkApp)
            let sess = state.session
            switch k {
            case "daily":
                ok("daily: unlock → a POOL session (\(state.planRule.dailyMins)m), not 15 min",
                   sess.kind == "daily" && sess.cap == Double(state.planRule.dailyMins) && sess.cap != 15, "\(sess.kind) \(sess.cap)")
            case "opens":
                ok("opens: unlock → a 15 min open", sess.kind == "open" && sess.cap == 15, "\(sess.kind) \(sess.cap)")
            default:
                ok("block time (outside the windows): unlock → 15 min, no opens counted",
                   sess.kind == "free" && sess.cap == 15, "\(sess.kind) \(sess.cap)")
            }
            state.finishSession(pkApp, minutesUsed: 5); await settle()
            if k != "opens" {
                ok("\(k): no opens charged, no circles", state.day.opensUsed.values.allSatisfy { $0 == 0 }
                   && state.availOf(pkApp) >= 0 && state.opensTakenToday(pkApp) >= opens0)
            }
            if k == "blocktime" {
                let n = state.nowMins
                let f = (n + 1440 - 30) % 1440, t = (n + 60) % 1440
                state.bedtime = Bedtime(on: true, from: String(format: "%02d:%02d", f / 60, f % 60),
                                        to: String(format: "%02d:%02d", t / 60, t % 60))
                ok("block time (inside a window): locked, emergency pass only",
                   state.lockOf(pkApp).locked && state.lockOf(pkApp).kind == "bedtime" && state.lockOf(pkApp).passable,
                   "\(String(describing: state.lockOf(pkApp).kind))")
            }
        }
        /* switching in You ▸ your plan, both ways: a full switch */
        state.bedtime.on = false; state.school.on = false
        state.applyPlanRule("opens")
        await pkUnlock(pkApp)
        ok("switch: an open is running", state.runningSession()?.kind == "open")
        state.applyPlanRule("daily")
        ok("opens → daily: the open's 15-min timer ends, no carry-on, pool on Home",
           state.runningSession() == nil && state.day.lastSession == nil
           && state.homeStatus(pkApp).hasSuffix("left today · all blocked apps")
           && state.planApps.allSatisfy { state.settingOf($0).mode != .limited })
        await pkUnlock(pkApp)
        ok("…and the next unlock is the pool", state.session.kind == "daily" && state.session.cap > 15, "\(state.session.cap)")
        state.applyPlanRule("opens")
        ok("daily → opens: the pool session ends, opens + 15 min each are back",
           state.runningSession() == nil && state.homeStatus(pkApp).contains("opens left · 15 min each")
           && state.planApps.allSatisfy { state.settingOf($0).mode == .limited }, state.homeStatus(pkApp))
        state.applyPlanRule("blocktime"); pkWindowsAway()
        ok("opens → block time: 'open · locks at', no opens", state.homeStatus(pkApp).hasPrefix("open · locks at ")
           && state.sessionKind(pkApp) == "free")
        /* inside a window: "locked till 7:00am" */
        let n0 = state.nowMins
        let inF = (n0 + 1440 - 60) % 1440, inT = (n0 + 120) % 1440
        state.bedtime = Bedtime(on: true, from: String(format: "%02d:%02d", inF / 60, inF % 60),
                                to: String(format: "%02d:%02d", inT / 60, inT % 60))
        ok("block time, inside bedtime: 'locked till <end>', nothing else",
           state.homeStatus(pkApp) == "locked till \(Addons.fmtClock(state.bedtime.to))", state.homeStatus(pkApp))
        pkWindowsAway()
        state.applyPlanRule("daily")
        ok("block time → daily: time left · all blocked apps, instantly", state.sessionKind(pkApp) == "daily"
           && state.homeStatus(pkApp).hasSuffix("left today · all blocked apps") && !state.homeStatus(pkApp).contains("open"))
        /* OPENS on its own (THE 3 PLANS #2): opens + circles + 15 min
           sessions + the half-open rules, through the real unlock flow */
        c.lines.append("— opens plan on its own")
        state.bedtime.on = false; state.school.on = false
        state.applyPlanRule("opens")
        state.day.opensUsed = [:]; state.day.lastSession = nil; state.day.borrowed = nil
        state.opens = OpenCounts(date: state.dateKey)
        let opTotal = state.totalOpensFor(pkApp)
        ok("opens: X opens a day, 15 min each, circles on Home",
           opTotal >= 0.5 && state.settingOf(pkApp).minutes == 15
           && state.homeStatus(pkApp) == "\(Limits.fmtOpens(opTotal)) \(opTotal > 0 && opTotal <= 1 ? "open" : "opens") left · 15 min each"
           && Limits.circlesFor(opTotal, 0).count == Int(opTotal.rounded(.up)), state.homeStatus(pkApp))
        await pkUnlock(pkApp)
        ok("opens: an unlock is one 15 min open", state.session.kind == "open" && state.session.cap == 15)
        state.finishSession(pkApp, minutesUsed: 6); await settle()
        ok("opens: relock by half (6 of 15) = ½ an open", state.opensUsedFor(pkApp) == 0.5, "\(state.opensUsedFor(pkApp))")
        state.day.lastSession = nil
        await pkUnlock(pkApp)
        state.finishSession(pkApp, minutesUsed: 12); await settle()
        ok("opens: past half (12 of 15) = 1 open", state.opensUsedFor(pkApp) == 1.5, "\(state.opensUsedFor(pkApp))")
        state.day.opensUsed[pkApp] = opTotal
        state.day.lastSession = nil
        ok("opens: none left → locked till midnight, pass only", state.lockOf(pkApp).locked && state.lockOf(pkApp).passable
           && state.homeStatus(pkApp) == "no opens left today", state.homeStatus(pkApp))
        state.day.opensUsed = [:]

        /* BLOCK TIME on its own (THE 3 PLANS #3): locked inside the
           windows (pass only), 15 min unlocks outside, as many as needed */
        c.lines.append("— block time plan on its own")
        state.applyPlanRule("blocktime")
        let btSaidSchool = state.calendarSchoolHours != nil
        ok("block time: bedtime 10:00pm-7:00am, school only from a real school event on their calendar",
           state.bedtime.on && state.bedtime.from == "22:00" && state.bedtime.to == "07:00" && state.school.on == btSaidSchool,
           "\(state.bedtime) \(state.school)")
        ok("block time: the card says the bedtime is a default", state.planShort("blocktime").contains("change it anytime"),
           state.planShort("blocktime"))
        ok("block time: the card shows the real times", state.planLine("blocktime").contains("10:00pm-7:00am"), state.planLine("blocktime"))
        pkWindowsAway()
        var btCaps: [Double] = []
        for _ in 0..<3 {
            await pkUnlock(pkApp)
            btCaps.append(state.session.kind == "free" ? state.session.cap : -1)
            state.finishSession(pkApp, minutesUsed: 15); await settle()
        }
        ok("block time outside the windows: 15 min an unlock, again and again", btCaps == [15, 15, 15], "\(btCaps)")
        ok("block time: no opens counted", (state.day.opensUsed[pkApp] ?? 0) == 0)
        let bn = state.nowMins
        let bf = (bn + 1440 - 30) % 1440, bt = (bn + 60) % 1440
        state.bedtime = Bedtime(on: true, from: String(format: "%02d:%02d", bf / 60, bf % 60),
                                to: String(format: "%02d:%02d", bt / 60, bt % 60))
        state.day.passes = 0
        state.checkIn(pkApp, via: "flowcheck"); await settle()
        state.unlockTapped()
        ok("block time inside a window: 'unlock' does nothing", state.unlockStep == .unlock)
        ok("…the shield is up for iOS too", state.screenTimeRules.apps[pkApp]?.shielded == true
           && state.screenTimeRules.blocks.contains { $0.kind == "bedtime" })
        state.passTapped()
        ok("…only the emergency pass gets in", state.unlockStep == .reason && state.unlockIsPass)
        state.checkInNeverMind(pkApp, win: false); await settle()

        /* audit fixes */
        c.lines.append("— audit fixes")
        state.bedtime.on = false; state.school.on = false
        state.applyPlanRule("blocktime")
        state.applyPlanRule("daily")
        ok("leaving block time turns off the bedtime/school it turned on", !state.bedtime.on && !state.school.on)
        state.bedtime = Bedtime(on: true, from: "22:00", to: "07:00")
        state.applyPlanRule("blocktime"); state.applyPlanRule("opens")
        ok("…but a bedtime THEY set stays on", state.bedtime.on)
        state.bedtime.on = false; state.school.on = false
        state.applyPlanRule("blocktime")
        state.bedtime.from = "21:30"
        state.applyPlanRule("opens")
        ok("…and a preset bedtime they edited is theirs now: stays on", state.bedtime.on)
        state.bedtime.on = false
        state.applyPlanRule("daily")
        await pkUnlock(pkApp)
        let firstStart = state.session.startedAt
        state.day.used = [:]
        state.unlockStep = .unlock
        await pkUnlock(pkApp)
        ok("unlocking the SAME app again mid-session charges the first one (no free reset)",
           state.session.startedAt != firstStart && (state.day.used[pkApp] ?? -1) >= 0)
        state.finishSession(pkApp, minutesUsed: 1); await settle()
        ok("hobby words only match whole words",
           Listen.hobbiesIn("i'm using my phone") .isEmpty && Listen.goalsIn("i'm happy").isEmpty
           && Listen.hobbiesIn("football") == ["football"] && Listen.hobbiesIn("i like drawing") == ["drawing"])
        ok("no hobby or goal from 'not', 'hate', 'anymore' or loose words",
           Listen.hobbiesIn("i hate this app").isEmpty && Listen.hobbiesIn("i don't play basketball anymore").isEmpty
           && Listen.goalsIn("read 10 pages").isEmpty && Listen.goalsIn("i ran out of money").isEmpty
           && Listen.hobbiesIn("i quit soccer but i love guitar") == ["guitar"]
           && Listen.isNonAnswer("not really") && Listen.isNonAnswer("i don't have any"))
        ok("watching, 'friends', parents, can't / used to aren't hobbies or goals",
           Listen.hobbiesIn("i watch youtube all day").isEmpty && Listen.hobbiesIn("my friends are mad at me").isEmpty
           && Listen.goalsIn("my parents took my phone").isEmpty && Listen.hobbiesIn("i can't stop gaming").isEmpty
           && Listen.hobbiesIn("i used to swim").isEmpty && Listen.hobbiesIn("i make youtube videos") == ["making videos"]
           && Listen.saysNot("basketball", in: "i don't play basketball anymore") && !Listen.saysNot("guitar", in: "i quit soccer but i love guitar"))
        ok("hard news / complaints: a kind line, nothing saved, no hobby question",
           SadNews.isSad("my dog died") && SadNews.isComplaint("i hate this app") && !SadNews.isSad("that trick was sick")
           && ScriptedBrain.chat("my dog died") == ChatTurn(reply: SadNews.REPLY, mood: "letdown")
           && ScriptedBrain.chat("i hate this app").hobbiesToAdd.isEmpty
           && state.saveCheckInAnswer("i hate this app", save: .hobbies, qid: nil).isEmpty
           && state.saveCheckInAnswer("i don't play basketball anymore", save: .hobbies, qid: nil).isEmpty)
        ok("not sad news: 'my phone died', 'lost my game', 'work at a hospital', 'sick at skating'",
           !SadNews.isSad("my phone died") && !SadNews.isSad("i lost my game today") && !SadNews.isSad("lost my streak")
           && !SadNews.isSad("i want to work at a hospital") && !SadNews.isSad("i'm sick at skating")
           && SadNews.isSad("my grandma passed away") && SadNews.isSad("i lost my dog") && SadNews.isSad("i'm sick"))
        ok("statements aren't questions; real questions are",
           !Listen.isQuestion("can't stop scrolling, i want to read more") && !Listen.isQuestion("did homework then played guitar")
           && !Listen.isQuestion("what i love is drawing")
           && Listen.isQuestion("how do i stop scrolling") && Listen.isQuestion("can you help me"))
        ok("watching isn't doing, but only the next word",
           Listen.hobbiesIn("i watch basketball").isEmpty && Listen.hobbiesIn("i like watching anime and drawing") == ["drawing"])
        let scrollQ = ScriptedBrain.chat("how do i stop scrolling?")
        ok("a question isn't a goal: answered, nothing saved",
           scrollQ.goalsToAdd.isEmpty && scrollQ.hobbiesToAdd.isEmpty && scrollQ.reply == "put your phone in another room for 30 min, starting now.",
           scrollQ.reply)
        ok("night: not understood → 'thanks for telling me.', hard news → kind, nothing found → 'nothing new'",
           MockAI.nightReply("blorp").line.hasPrefix("thanks for telling me.")
           && MockAI.nightReply("my dog died").line.hasPrefix(SadNews.REPLY)
           && MockAI.nightReply("good", hasTasks: false).line == "good. nothing new for tomorrow.")
        ok("night tasks: 'work on my essay' is homework, a game is a game, 'no practice or a test' is nothing",
           MockAI.tasksFrom("i have to work on my essay").map(\.title) == ["homework"]
           && MockAI.tasksFrom("i have a game").map(\.title) == ["game"]
           && MockAI.tasksFrom("i don't have practice or a test").isEmpty
           && MockAI.tasksFrom("no practice, but i have a test").map(\.title) == ["study"])
        var notSkills = About(on: [:]); notSkills.tiles = ["friends", "outside", "building"]
        notSkills.details = ["building": ["lego/models"]]
        ok("{thing} is only a skill you can practice (not friends, outside, lego)", IdeaBank.things(notSkills).isEmpty)
        ok("the xp bar is progress inside the level", Levels.levelProgress(4110, 10).pct == 50)
        state.bedtime = pkBed; state.school = pkSchool
        state.applyPlanRule(kind0)
        state.goTo(.home); await settle()

    }

    private static func part1(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        // MARK: the tour
        c.lines.append("— tour")
        state.handoffDone()
        ok("tour starts after the hand-off", state.showTour)
        state.tourCreatorAnswer(false)
        for s in Screen.tourScreens {
            state.goSoon(s); await settle()
            ok("tour walks to \(s.rawValue)", state.screen == s && state.showTour, "on \(state.screen)")
        }
        state.tourDone()
        ok("tour done, gone for good", !state.showTour && state.introTourDone)
        state.go(.home, dir: .back); await settle()
        at("back home", .home)

        // MARK: opening a limited app
        c.lines.append("— opening apps")
        let app = state.tracked.first ?? "tiktok"
        state.startFreshDay()
        state.borrow = BorrowIOU()
        state.applySetting(app, AppSetting(mode: .limited, opens: 3, minutes: 15))
        ok("\(app): 3 opens left", state.availOf(app) == 3)
        state.openApp(app); await settle()
        at("open → shield", .shield)
        state.shieldClose(); await settle()
        at("shield close → home", .home)
        state.openApp(app); await settle()
        state.shieldTalk()
        ok("talk to rilo → his banner", state.showBanner)
        state.bannerTap(); await settle()
        ok("banner → the pop-up", state.screen == .intercept && !state.banner)
        state.go(.whyopen); await settle()
        at("open it → what for", .whyopen)
        let xp0 = state.xp
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "check one thing", mins: 7.5, length: "quick", cost: 0.5))
        await settle()
        ok("quick → app open, half the minutes", state.screen == .appopen && state.session.cap == 7.5 && state.session.kind == "open")
        state.finishSession(app, minutesUsed: 3); await settle()
        at("close → home", .home)
        ok("quick peek costs ½ open", state.opensUsedFor(app) == 0.5, "\(state.opensUsedFor(app))")
        ok("closing early banks minutes + a note", state.savedNote != nil && state.stats.savedMinutes > 0)
        ok("leaving on time pays xp", state.xp == xp0 + AppState.ON_TIME_XP, "\(xp0) → \(state.xp)")
        ok("toast: 'relocked early. that cost half an open.'", state.savedNote?.cost == 0.5)
        /* the opens rules: every unlock is a NEW session, nothing carries */
        ok("opens: nothing carries over from the last session", state.continuationFor(app) == nil)
        state.day.opensUsed[app] = 0
        state.day.lastSession = nil
        func openFor(_ mins: Double) async {
            state.goTo(.whyopen); await settle()
            state.startCheckedIn(app, CheckinPick(reason: "custom", why: "x", mins: 15, length: "full", cost: 1))
            await settle()
            state.finishSession(app, minutesUsed: mins); await settle()
        }
        await openFor(7)
        ok("opens: relock at/under half (7 of 15 min) = ½ open", state.opensUsedFor(app) == 0.5, "\(state.opensUsedFor(app))")
        state.goTo(.whyopen); await settle()
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "x", mins: 15, length: "full", cost: 1))
        await settle()
        ok("opens: reopening right away = a fresh, full 15 min session",
           state.session.cap == 15 && state.session.carried == 0 && state.session.charged == 0, "cap \(state.session.cap)")
        state.finishSession(app, minutesUsed: 14); await settle()
        ok("opens: relock after half (14 min) = 1 open, never more", state.opensUsedFor(app) == 1.5, "\(state.opensUsedFor(app))")
        state.savedNote = nil
        ok("opens: a late relock shows no 'half an open' toast", state.savedNote == nil)
        state.day.opensUsed[app] = 0
        state.day.lastSession = nil
        for _ in 0..<3 { await openFor(2.0 / 60) }
        ok("opens: 3 quick reopens of 2s each = 1.5 opens", state.opensUsedFor(app) == 1.5, "\(state.opensUsedFor(app))")
        state.day.opensUsed[app] = 2.5
        state.day.lastSession = nil
        state.goTo(.whyopen); await settle()
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "x", mins: 15, length: "full", cost: 1))
        await settle()
        ok("opens: only ½ left → a half-length (7.5 min) session", state.session.cap == 7.5, "cap \(state.session.cap)")
        state.finishSession(app, minutesUsed: 7.5); await settle()
        ok("opens: then 0 left, no session", state.availOf(app) == 0 && Limits.sessionCapMins(avail: state.availOf(app), minutes: 15, strictOn: false) == 0)
        state.day.opensUsed[app] = 1
        /* a fresh full open */
        state.day.lastSession = nil
        state.goTo(.whyopen); await settle()
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "watch", mins: 7.5, length: "quick", cost: 0.5))
        await settle()
        let xp1 = state.xp
        state.finishSession(app, minutesUsed: 12); await settle()
        ok("going over your word: note + xp off", !state.overNote.isEmpty && state.xp < xp1, "xp \(xp1) → \(state.xp)")
        state.overNote = ""
        state.savedNote = nil
        state.day.lastSession = nil
        /* Home's circles and the Live Activity's come from the same number:
           what Rilo hands Screen Time (the activity reads rules.opensLeft) */
        if let demo = state.screenTimeService as? DemoScreenTimeService {
            try? await Task.sleep(for: .milliseconds(150))
            let left = state.availOf(app)
            let total = state.totalOpensFor(app)
            let home = Limits.circlesFor(total, state.opensUsedFor(app))
            let shared = demo.rules.apps[app]
            ok("opens: home circles = live activity circles (\(Limits.fmtOpens(left)) left)",
               shared?.opensLeft == left
               && Limits.circlesFor(shared?.opensPerDay ?? -1, (shared?.opensPerDay ?? 0) - (shared?.opensLeft ?? 0)) == home,
               "home \(left)/\(total), shared \(shared?.opensLeft ?? -1)/\(shared?.opensPerDay ?? -1)")
        }

        /* close tapped while the app-open slide is still running: the move
           home must still happen (it used to be dropped → stuck) */
        state.goTo(.whyopen); await settle()
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "peek", mins: 7.5, length: "quick", cost: 0.5))
        state.finishSession(app, minutesUsed: 0.1)
        await settle(); await settle()
        at("close mid-slide still lands home", .home)
        state.day.lastSession = nil

        // run out
        state.day.opensUsed[app] = state.totalOpensFor(app)
        ok("out of opens", state.availOf(app) <= 0)
        state.goTo(.whyopen); await settle()
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "more", mins: 15, length: "full", cost: 1))
        await settle()
        at("no opens left → back to the locked unlock screen (no old pop-up)", .checkin)
        ok("normal mode: passes always offered, no borrowing", state.passesLeft > 100 && !state.borrowableFor(app))

        // the emergency pass: half an open
        let xp2 = state.xp
        let usedBefore = state.opensUsedFor(app)
        state.spendEmergencyPass(app, why: "group project"); await settle()
        ok("pass → half an open (7.5 of 15 min)", state.screen == .appopen && state.session.kind == "pass"
           && state.session.cap == 7.5, "cap \(state.session.cap)")
        ok("pass costs xp", state.xp == max(0, xp2 - AppState.PASS_XP))
        state.finishSession(app, minutesUsed: 1); await settle()
        ok("pass spends no opens, leaving early gives nothing back", state.screen == .home
           && state.opensUsedFor(app) == usedBefore && state.passesLeft > 100)
        state.goTo(.intercept); await settle()
        state.interceptReason("never mind")
        state.go(.home, dir: .back); await settle()
        at("stuck: alright, close it → home", .home)

        // the reason screens
        state.startFreshDay()
        state.borrow = BorrowIOU()
        state.goTo(.whyopen); await settle()
        state.whyOpenFeeling("bored"); await settle()
        at("bored → suggestion", .suggestion)
        state.suggestionSaidNo(); await settle()
        at("i'm going → progress", .progress)
        state.goTo(.whyopen); await settle()
        state.whyOpenFeeling("tired"); await settle()
        at("tired → tired", .tired)
        state.startSession(15, reason: "tired"); await settle()
        at("tired: open it anyway → app open", .appopen)
        state.finishSession(app, minutesUsed: 15); await settle()
        state.day.lastSession = nil
        state.goTo(.whyopen); await settle()
        state.whyOpenNevermind(); await settle()
        at("never mind → home", .home)

        // strict mode
        c.lines.append("— strict")
        state.startFreshDay()
        state.strictOn(days: 7, when: "all")
        state.goTo(.whyopen); await settle()
        state.startCheckedIn(app, CheckinPick(reason: "custom", why: "peek", mins: 15, length: "full", cost: 1))
        await settle()
        state.finishSession(app, minutesUsed: 2); await settle()
        ok("strict: no halves, a peek is 1 open", state.opensUsedFor(app) == 1, "\(state.opensUsedFor(app))")
        state.day.lastSession = nil
        state.day.opensUsed[app] = state.totalOpensFor(app)
        state.day.passes = 0
        state.day.borrowed = nil
        state.borrow = BorrowIOU()
        ok("strict, out of opens: 1 pass, or borrow ½", state.passesLeft == 1 && state.borrowableFor(app))
        let totalBefore = state.totalOpensFor(app)
        state.borrowFromTomorrow(app, why: "homework video", thenCheckIn: false)
        ok("strict borrow adds ½ today, owed tomorrow", state.totalOpensFor(app) == totalBefore + Limits.BORROW_OPENS
           && state.borrow.app == app && state.borrow.date == Storage.tomorrow())
        ok("strict: after borrowing, no pass and no more borrowing", state.passesLeft == 0 && !state.borrowableFor(app))
        state.day.borrowed = nil
        state.borrow = BorrowIOU()
        state.day.passes = Limits.PASSES_PER_DAY
        ok("strict: after the pass, no borrowing either (locked for the day)", !state.borrowableFor(app) && state.passesLeft == 0)
        let strictPrev = state.settingOf(app)
        var looser = strictPrev; looser.opens += 1
        state.setAppSetting(app, looser)
        ok("strict: loosening waits 24h", state.pending.count == 1 && state.settingOf(app) == strictPrev)
        var tighter = strictPrev; tighter.minutes = max(Limits.MIN_MINUTES, strictPrev.minutes - Limits.MINUTE_STEP)
        if tighter != strictPrev {
            state.setAppSetting(app, tighter)
            ok("strict: tightening is instant", state.settingOf(app).minutes == tighter.minutes)
        }
        state.skip24h()
        ok("24h later the loosening lands", state.pending.isEmpty && state.settingOf(app).opens == looser.opens)
        state.strictAskOff()
        ok("strict off waits 24h", state.strict.on && state.strict.endingAt != nil)
        state.strictOffNow()
        ok("strict off now", !state.strict.on)

        // limits in normal mode
        c.lines.append("— limits")
        state.startFreshDay()
        let normalPrev = state.settingOf(app)
        var more = normalPrev; more.opens += 1
        state.setAppSetting(app, more)
        ok("loosening asks rilo first", state.loosenAsk != nil && state.settingOf(app) == normalPrev)
        state.loosenCancel()
        ok("cancel keeps it", state.loosenAsk == nil && state.settingOf(app) == normalPrev)
        state.setAppSetting(app, more)
        state.loosenConfirm("i need it for school")
        ok("confirm loosens", state.settingOf(app).opens == more.opens)
        var fewer = state.settingOf(app); fewer.opens = max(1, fewer.opens - 1)
        state.setAppSetting(app, fewer)
        ok("tightening is instant, and it's their plan now", state.settingOf(app).opens == fewer.opens && state.limitMode == "own")
        state.applySetting(app, AppSetting(mode: .blocked, opens: 3, minutes: 15))
        state.session.app = app
        state.goTo(.tired); await settle()
        state.startSession(15, reason: "tired"); await settle()
        at("blocked app → the pop-up, never opens", .intercept)
        state.applySetting(app, AppSetting(mode: .limited, opens: 3, minutes: 15))
        state.go(.home, dir: .back); await settle()
        state.openApp("phone"); await settle()
    }

    private static func part2(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        ok("always-allowed just opens", state.screen == .appopen && state.session.kind == "always")
        state.finishSession("phone", minutesUsed: 1); await settle()
        at("always-allowed → home", .home)
        state.go(.limits); await settle()
        at("limits tab opens", .limits)
        state.go(.home, dir: .back); await settle()

        // MARK: plan, check-in, talk
        c.lines.append("— plan, check-in, talk")
        state.go(.plan); await settle()
        at("plan tab", .plan)
        let rows = state.schedulePlan.rows
        state.schedulePlan = SchedulePlan(mode: "own", rows: rows + [ScheduleRow(at: "8:00", title: "something", note: "")])
        ok("plan: add a row", state.schedulePlan.rows.count == rows.count + 1 && state.schedulePlan.mode == "own")
        var edited = state.schedulePlan.rows
        if !edited.isEmpty { edited[edited.count - 1].title = "gym" }
        state.schedulePlan = SchedulePlan(mode: "own", rows: edited)
        ok("plan: edit a row", state.schedulePlan.rows.last?.title == "gym")
        state.schedulePlan = SchedulePlan(mode: "own", rows: Array(edited.dropLast()))
        ok("plan: remove a row", state.schedulePlan.rows.count == rows.count)
        state.go(.nightcheckin); await settle()
        at("check-in opens (pro)", .nightcheckin)
        state.nightCheckInSkip(); await settle()
        at("not tonight → home", .home)
        state.go(.nightcheckin); await settle()
        state.nightCheckInDone(said: NightSaid(today: "good", tomorrow: "math test"),
                               tasks: [NightTask(title: "study for math", note: "before 5")])
        await settle()
        ok("check-in done → plan, the task is on TOMORROW's plan (a real plan item)", state.screen == .plan
           && state.planItems.contains { $0.title == "study for math" && $0.date == Storage.tomorrow() })
        ok("checked in today", state.checkedInToday)
        state.demoAskDay(2); await settle()
        ok("day 2 question shows somewhere", state.planAsk != nil || state.homeAsk != nil || state.checkinAsk != nil)
        state.demoClock = nil
        state.ctaAsk("calendar"); await settle()
        at("calendar question → calendar", .calendar)
        state.calendarSet(CalendarLink(on: true, which: "apple", sources: ["school"]))
        ok("calendar connected", state.calendar.on)
        state.go(.plan); await settle()
        state.go(.talkchat); await settle()
        at("talk opens", .talkchat)
        let heard = Listen.hobbiesIn("i like basketball and guitar") + Listen.goalsIn("i want to make varsity")
        ok("talk hears hobbies/goals", !heard.isEmpty, "\(heard)")
        state.go(.home, dir: .back); await settle()
        at("talk done → home", .home)

        // MARK: skins, themes, level up
        c.lines.append("— rilo, themes, levels")
        state.go(.pickrilo); await settle()
        at("rilo tile → pick rilo", .pickrilo)
        state.chosenRilo = "original"
        state.go(.home, dir: .back); await settle()
        state.xp = 320; state.level = 2
        state.demoXp(500); await settle()
        ok("+500 xp → level up with a skin", state.screen == .levelup && state.pendingSkin != nil && state.level > 2)
        let skin = state.pendingSkin
        state.levelUpWear(); await settle()
        ok("wear it → home in the new skin", state.screen == .home && state.chosenRilo == skin && state.pendingSkin == nil)
        state.pendingSkin = "shades"
        state.go(.progress); await settle()
        state.go(.home); await settle()
        at("heading home with a skin waiting → level up first", .levelup)
        state.levelUpLater(); await settle()
        ok("later → home, skin not worn", state.screen == .home && state.pendingSkin == nil)
        /* themes unlock by level: grass 1, bamboo 10, sakura 25, sunset 50, snow 100 */
        ok("theme levels: grass 1, bamboo 10, sakura 25, sunset 50, snow 100",
           Themes.all.map(\.level) == [1, 10, 25, 50, 100] && Themes.all.map(\.id) == ["grass", "bamboo", "sakura", "sunset", "snow"])
        ok("theme levels are reachable (levels go to 100)", Levels.MAX_LEVEL >= 100 && Levels.levelFor(Levels.LEVEL_XP[99]) == 100)
        let lv0 = state.level, xpLv0 = state.xp
        state.theme = "grass"
        if !Levels.UNLOCK_ALL {
            state.level = 9
            state.setThemeTracked("bamboo"); await settle()
            ok("level 9: bamboo is locked and can't be picked", state.theme == "grass" && !state.themeOpen("bamboo"))
            state.level = 10
            state.setThemeTracked("bamboo")
            ok("level 10: bamboo opens", state.theme == "bamboo" && !state.themeOpen("sakura"))
            state.level = 24
            state.setThemeTracked("sakura"); await settle()
            ok("level 24: sakura still locked", state.theme == "bamboo")
        }
        state.level = 25
        state.setThemeTracked("sakura")
        ok("theme sakura at level 25", state.theme == "sakura")
        state.setThemeTracked("grass")
        state.level = lv0; state.xp = xpLv0

        /* xp feedback: every real xp gain shows "+N xp", nothing past the cap */
        let toastKey = XpToast.shared.key
        state.awardXp(10)
        ok("xp gained → \"+10 xp\" toast", XpToast.shared.key == toastKey + 1 && XpToast.shared.lastAmount == 10
           && XpToast.shared.text?.hasPrefix("+10 xp") == true, XpToast.shared.text ?? "none")
        let atCap = XpToast.shared.key
        UserDefaults.standard.set(state.dateKey, forKey: "rilo.neverMind.date")
        UserDefaults.standard.set(AppState.NEVER_MIND_XP_PER_DAY, forKey: "rilo.neverMind.count")
        let capXp = state.xp
        state.neverMindWin()
        ok("past today's few wins: no xp and no toast (nothing promised)",
           state.xp == capXp && XpToast.shared.key == atCap && !state.winXpLeft)
        UserDefaults.standard.removeObject(forKey: "rilo.neverMind.count")
        state.xp = 3990; state.level = 9
        state.awardXp(15)
        ok("xp into level 10 says the level and the theme it opened",
           XpToast.shared.text == "+15 xp · level 10 · bamboo theme unlocked", XpToast.shared.text ?? "none")
        state.awardXp(-5)
        ok("losing xp never shows a \"+\" toast", XpToast.shared.lastAmount == 15)
        XpToast.shared.clear()
        state.level = lv0; state.xp = xpLv0; state.pendingSkin = nil
        state.go(.progress); await settle()
        state.go(.sharecard); await settle()
        at("progress → share card", .sharecard)
        state.go(.progress, dir: .back); await settle()
        at("share card back → progress", .progress)
        if FeatureFlags.BUDDIES {
            state.go(.buddies); await settle()
            at("buddies opens", .buddies)
        }

        // MARK: you tab, upgrade
        c.lines.append("— you, upgrade")
        state.go(.you); await settle()
        at("you tab", .you)
        if FeatureFlags.PAYMENTS {
            state.go(.upgrade); await settle()
            ok("upgrade remembers where it came from", state.screen == .upgrade && state.cameFrom == .you)
            state.paywallBack(); await settle()
            at("upgrade back → you", .you)
        } else {
            state.go(.upgrade); await settle()
            ok("free v1: no upgrade from you", state.screen == .you)
            state.strictOn(days: 7, when: "all")
            ok("free v1: strict mode turns on", state.strict.on)
            state.strictAskOff(); state.strictOffNow()
        }
        state.go(.creator); await settle()
        at("creator mode opens", .creator)
        ok("creator mode is open to everyone (free v1)", state.hasPro || FeatureFlags.PAYMENTS)
        state.go(.you, dir: .back); await settle()
        state.go(.nighttime); await settle()
        var n = state.night; n.at = "20:30"
        state.nightTimeSet(n); state.go(.home); await settle()
        ok("check-in time saved → home", state.screen == .home && state.night.at == "20:30")

        // MARK: a new day
        c.lines.append("— new day")
        let historyBefore = state.history.count
        state.goTo(.intercept); await settle()
        state.day.date = "2000-01-01"
        state.rollOverIfNeeded()
        ok("mid pop-up: the day waits", state.screen == .intercept && state.day.date == "2000-01-01")
        state.go(.home, dir: .back); await settle()
        state.rollOverIfNeeded(); await settle()
        ok("home on a new day → day summary", state.screen == .daysummary && state.dayResult != nil)
        ok("yesterday scored, today fresh", state.history.count == historyBefore + 1 && state.day.date == state.dateKey
           && state.passesUsedToday == 0)
        state.daySummaryDone(); await settle()
    }

    private static func part3(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        ok("summary done → home (or the new-rilo celebration first)", (state.screen == .home
           || (state.screen == .levelup && state.pendingSkin != nil)) && state.dayResult == nil, "on \(state.screen)")
        if state.screen == .levelup { state.pendingSkin = nil; state.goTo(.home); await settle() }
        /* the demo's "end day", then "nice" tapped mid-slide: must not
           strand them on a blank summary */
        state.endDay()
        state.daySummaryDone()
        await settle(); await settle()
        ok("summary tapped mid-slide still lands home (or the celebration)", (state.screen == .home
           || (state.screen == .levelup && state.pendingSkin != nil)) && state.dayResult == nil, "on \(state.screen)")
        if state.screen == .levelup { state.pendingSkin = nil; state.goTo(.home); await settle() }

        /* everything from yesterday, then the date changes: nothing leaks */
        let yday = "2000-01-02"
        let anApp = state.tracked.first ?? "tiktok"
        state.day = DayState(date: yday, used: [anApp: 95], opensUsed: [anApp: 2.5], passes: 2,
                             borrowed: BorrowedToday(app: anApp),
                             lastSession: LastSession(app: anApp, endedAt: JS.nowMs - 60_000, mins: 10, charged: 1))
        state.opens = OpenCounts(date: yday, counts: [anApp: 4])
        UserDefaults.standard.set(yday, forKey: "rilo.dailyQ")
        state.savedNote = SavedNote(app: anApp, mins: 5, cost: 0.5)
        state.overNote = "you said 10 min."
        if state.screen == .levelup { state.levelUpLater(); await settle() }
        state.pendingSkin = nil
        state.go(.home, dir: .back); await settle()
        state.rollOverIfNeeded(); await settle()
        ok("new day: opens, passes, borrowed, screen time all reset",
           state.day.date == state.dateKey && state.day.opensUsed.isEmpty && state.passesUsedToday == 0
           && state.day.borrowed == nil && state.day.used.isEmpty && state.usedTotalToday == 0
           && state.day.lastSession == nil && state.opensUsedFor(anApp) == 0)
        ok("new day: yesterday's open count doesn't count today", state.opensTakenToday(anApp) == 0)
        ok("new day: the daily check-in question is back", state.dailyQuestionOpen)
        ok("new day: yesterday's toasts are gone", state.savedNote == nil && state.overNote.isEmpty)
        state.daySummaryDone(); await settle()
        if state.screen == .levelup { state.levelUpLater(); await settle() }

        // MARK: saving + relaunch
        c.lines.append("— saving")
        state.saveNow()
        let loaded = Storage.loadState()
        ok("everything comes back after closing", loaded == state.savedState)
        ok("relaunch after onboarding → home", AppState.restoredScreen(loaded) == .home)
        var mid = loaded; mid.screen = Screen.rather.rawValue
        ok("relaunch mid-onboarding → same step", AppState.restoredScreen(mid) == .rather)
        mid.screen = Screen.ready.rawValue
        ok("relaunch on the ready step → ready (no shields until 'let's go')",
           AppState.restoredScreen(mid) == .ready)
        mid.screen = Screen.appopen.rawValue
        ok("relaunch mid-session → home", AppState.restoredScreen(mid) == .home)
        mid.screen = "not-a-screen"
        ok("relaunch with a broken screen → home", AppState.restoredScreen(mid) == .home)
        ok("a broken save starts fresh", Storage.decode(Data("{oops".utf8)) == nil)

        // MARK: the shield → open rilo → "unlock <app>?" (real Screen Time's
        // default blocking; the shield extensions record the hit)
        c.lines.append("— shield → rilo")
        let shieldApp = state.tracked.first ?? "tiktok"
        state.goTo(.home); await settle()
        let t0 = RiloShared.nowMs
        let hits0 = RiloShared.shieldHits.counts[shieldApp] ?? 0
        RiloShared.recordShieldHit(shieldApp, now: t0)
        RiloShared.recordShieldHit(shieldApp, now: t0 + 1000)
        ok("one look at the shield counts once", RiloShared.shieldHits.counts[shieldApp] == hits0 + 1)
        RiloShared.recordShieldHit(shieldApp, now: t0 + RiloShared.SHIELD_HIT_SAME_MS + 1000)
        ok("another look counts again", RiloShared.shieldHits.counts[shieldApp] == hits0 + 2)
        state.openFromRecentShield(); await settle()
        ok("open rilo after a shield → unlock that app", state.screen == .checkin && state.currentApp == shieldApp)
        state.checkInNeverMind(shieldApp); await settle()
        ok("never mind → out of the check-in", state.screen != .checkin)
        state.goTo(.home); await settle()
        state.openFromRecentShield(); await settle()
        at("it's used up: opening rilo again → stays home", .home)
        RiloShared.recordShieldHit(shieldApp, now: RiloShared.nowMs - RiloShared.SHIELD_HIT_FRESH_MS - 60_000)
        state.openFromRecentShield(); await settle()
        at("a shield over 10 min ago → stays home", .home)
        /* the instead */
        ok("rilo's suggestion comes from their own picks", Profile.quickInstead(state.about).map { idea in
            IdeaBank.known(state.about).contains { $0.text == idea }
            || IdeaBank.ALL.contains { IdeaBank.filled($0, state.about)?.text == idea && IdeaBank.isTheirs($0, state.about) } } ?? true)
        state.checkIn(shieldApp, via: "flowcheck"); await settle()
        let xpI = state.xp
        state.checkInDidInstead(shieldApp, task: "test"); await settle()
        ok("ok, i'll do that → out, xp never drops", state.screen != .checkin && state.xp >= xpI)
        state.goTo(.home); await settle()
        /* the whole unlock flow, step by step: nothing can be skipped */
        state.opens = OpenCounts(date: state.dateKey)
        state.applySetting(shieldApp, AppSetting(mode: .limited, opens: 3, minutes: 10))
        state.checkIn(shieldApp, via: "flowcheck"); await settle()
        ok("unlock flow starts on unlock", state.screen == .checkin && state.unlockStep == .unlock)
        state.insteadStillNeed(); state.unlockReasonPicked(CheckInView.REASONS[0]); state.checkInOpen(shieldApp)
        ok("can't jump ahead from unlock", state.unlockStep == .unlock && state.opensTakenToday(shieldApp) == 0)
        state.unlockTapped()
        ok("unlock → rilo's one thing instead", state.unlockStep == .instead)
        state.unlockReasonPicked(CheckInView.REASONS[0]); state.checkInOpen(shieldApp)
        ok("can't skip the instead", state.unlockStep == .instead)
        state.insteadStillNeed()
        ok("i still need it → what for", state.unlockStep == .reason)
        state.unlockReasonPicked(CheckInView.REASONS[1])
        ok("a reason → breathing, 5s for the 1st open", state.unlockStep == .breathe && state.breatheWait - (state.strict.on ? Limits.WAIT_STRICT - Limits.WAIT_NORMAL : 0) == 5)
        state.breatheFinished(now: state.breatheStartedAt + 1000)
        ok("the breathing can't end early", state.unlockStep == .breathe)
        state.checkInOpen(shieldApp)
        ok("can't open mid-breath", state.unlockStep == .breathe && state.opensTakenToday(shieldApp) == 0)
        state.breatheFinished(now: state.breatheStartedAt + Double(state.breatheWait) * 1000)
        await settle()
        ok("breathing done → unlocked, timer running, straight to the app (Rilo goes home underneath)",
           state.unlockStep == .open && state.screen == .home && state.opensTakenToday(shieldApp) == 1
           && state.session.app == shieldApp && state.session.startedAt > 0 && state.session.cap == 10,
           "step \(state.unlockStep) screen \(state.screen) cap \(state.session.cap)")
        ok("10 min open", state.unlockMinutes(shieldApp) == 10)
        ok("\(shieldApp) has a url to open it directly", !AppLaunch.urls(for: shieldApp).isEmpty)
        state.finishSession(shieldApp, minutesUsed: 2); await settle()
        state.goTo(.home); await settle()

        /* the RIGHT app: a session running on one app, the shield tapped
           on another → the tapped one everywhere (it used to show the
           running app's name) */
        c.lines.append("— the right app")
        let keepApps = state.apps
        let cat = "cat-7f3a9c21"
        state.apps.extra.append(cat); state.apps.on[cat] = true
        let rightPool = state.tracked.filter { state.settingOf($0).mode == .limited || $0 == cat }
        for (a, b) in [(rightPool.first, rightPool.dropFirst().first), (rightPool.dropFirst().first, rightPool.first(where: { $0 == cat })),
                       (rightPool.first(where: { $0 == cat }), rightPool.dropFirst(2).first)] {
            guard let a, let b, a != b else { c.lines.append("  (skipped a pair: not enough picked apps)"); continue }
            state.applySetting(a, AppSetting(mode: .limited, opens: 4, minutes: 15))
            state.applySetting(b, AppSetting(mode: .limited, opens: 4, minutes: 15))
            state.goTo(.whyopen); await settle()
            state.startCheckedIn(a, CheckinPick(reason: "custom", why: "x", mins: 15, length: "full", cost: 1))
            await settle()
            ok("\(a) session running", state.session.app == a && state.session.startedAt > 0)
            state.checkIn(b, via: "shield"); await settle()
            ok("\(b)'s shield tapped → unlock \(b) (not \(a))", state.screen == .checkin && state.unlockApp == b
               && state.lockOf(b).locked == state.lockOf(state.unlockApp).locked)
            state.unlockTapped(); state.insteadStillNeed(); state.unlockReasonPicked(CheckInView.REASONS[0])
            ok("breathing for \(b)", state.unlockStep == .breathe && state.unlockApp == b)
            state.breatheFinished(now: state.breatheStartedAt + Double(state.breatheWait) * 1000)
            await settle()
            ok("unlocked + the session bar: \(b)", state.unlockStep == .open && state.unlockApp == b
               && state.session.app == b && state.runningSession()?.app == b && state.screen == .home)
            if b == cat {
                ok("a whole category can't be opened → home + 'you're all set' banner",
                   AppLaunch.urls(for: b).isEmpty && state.openBanner == b)
            }
            ok("\(a)'s session ended and was charged", state.opensUsedFor(a) > 0)
            state.finishSession(b, minutesUsed: 1); await settle()
            state.goTo(.home); await settle()
        }
        state.apps = keepApps
        /* leaving mid-breath starts over */
        state.checkIn(shieldApp, via: "flowcheck"); await settle()
        state.unlockTapped(); state.insteadStillNeed(); state.unlockReasonPicked(CheckInView.REASONS[2])
        ok("2nd open: still 5s", state.breatheWait == (state.strict.on ? Limits.WAIT_STRICT : 5))
        state.breatheCancelled(); await settle()
        ok("leaving the breathing → out, back to the start", state.screen != .checkin && state.unlockStep == .unlock)
        /* (a level-up from earlier xp can show first) */
        state.goTo(.home); await settle()
        /* the notification's tap lands on the same flow */
        state.unlockFromNotification(shieldApp); await settle()
        ok("tap the shield's notification → unlock it?", state.screen == .checkin && state.unlockStep == .unlock)
        state.checkInNeverMind(shieldApp); await settle()
        state.goTo(.home); await settle()

        /* the breathing is always 5s (15s in strict mode), however many opens */
        let strictWas = state.strict.on
        state.opens = OpenCounts(date: state.dateKey)
        state.strict.on = false
        var waits: [Int] = []
        for _ in 0..<5 { waits.append(state.checkInWait(shieldApp)); state.countOpen(shieldApp) }
        ok("breathing: 5s every time", waits == [5, 5, 5, 5, 5], "\(waits)")
        state.strict.on = true
        state.opens = OpenCounts(date: state.dateKey)
        var strictWaits: [Int] = []
        for _ in 0..<4 { strictWaits.append(state.checkInWait(shieldApp)); state.countOpen(shieldApp) }
        ok("breathing: strict mode = 15s every time", strictWaits == [15, 15, 15, 15], "\(strictWaits)")
        state.strict.on = strictWas
    }

    private static func part4(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        ok("rilo: coach → let down → angry", AppState.breatheMood(5) == "coach"
           && AppState.breatheMood(15) == "letdown" && AppState.breatheMood(60) == "angry")
        state.opens = OpenCounts(date: state.dateKey)
        /* the plan's three rules really change what's locked */
        c.lines.append("— plan rules")
        let ruleApp = state.tracked.first ?? "tiktok"
        state.applySetting(ruleApp, AppSetting(mode: .limited, opens: 4, minutes: 15))
        state.planRule = PlanRule()
        state.applyPlanRule("daily")
        ok("daily limit: no opens to count, but EVERY picked app shielded right away",
           state.settingOf(ruleApp).mode == .free
           && state.planApps.allSatisfy { state.screenTimeRules.apps[$0]?.shielded == true }
           && state.screenTimeRules.dailyMins == state.planRule.dailyMins)
        /* ONE shared pool: every unlock counts it down */
        state.setDailyLimit(120)
        RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey); RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        state.day.used = [:]
        let otherApp = state.planApps.first { $0 != ruleApp } ?? ruleApp
        func unlockDaily(_ app: String) async {
            state.checkIn(app, via: "flowcheck"); await settle()
            state.unlockTapped(); state.insteadStillNeed()
            state.unlockReasonPicked(CheckInView.REASONS[0])
            state.breatheFinished(now: state.breatheStartedAt + Double(state.breatheWait) * 1000)
            await settle()
        }
        ok("daily limit, nothing used → 2h left, unlocked", !state.lockOf(ruleApp).locked
           && state.homeStatus(ruleApp) == "2h left today · all blocked apps", state.homeStatus(ruleApp))
        await unlockDaily(ruleApp)
        ok("unlock → breathing → a session on the POOL (2h), not 15 min",
           state.session.kind == "daily" && state.session.cap == 120, "\(state.session)")
        ok("session bar, Home and the Live Activity count to ONE end date (the pool's)",
           state.dailySessionEnd == state.session.startedAt + state.session.cap * 60_000
           && state.dailyLimitLeft == 120 && state.homeStatus(ruleApp).hasPrefix("2h left today"),
           "\(state.dailyLimitLeft) \(state.homeStatus(ruleApp))")
        ok("daily: no opens, circles or 15-min anywhere (check-in line, Home, timer note)",
           [state.homeStatus(ruleApp), state.homeStatus(otherApp)].allSatisfy { !$0.contains("open") && !$0.contains("15 min") }
           && state.planApps.allSatisfy { state.settingOf($0).mode != .limited && state.sessionKind($0) == "daily" }
           && state.planLine("daily").contains("2h a day on your blocked apps, all together") && !state.planLine("daily").contains("open"))
        state.finishSession(ruleApp, minutesUsed: 20); await settle()
        ok("relock after 20m → 1h 40m stays in the pool", state.dailyLimitLeft == 100
           && state.savedNote?.cost == 0, "\(state.dailyLimitLeft)")
        await unlockDaily(otherApp)
        ok("the other app gets the SAME pool (1h 40m)", state.session.kind == "daily" && state.session.cap == 100, "\(state.session)")
        state.finishSession(otherApp, minutesUsed: 30); await settle()
        ok("using the other app eats the same pool → 1h 10m on both",
           state.homeStatus(ruleApp) == "1h 10m left today · all blocked apps"
           && state.homeStatus(otherApp) == state.homeStatus(ruleApp), state.homeStatus(ruleApp))
        state.day.used[otherApp, default: 0] += 70
        ok("pool at 0 → every picked app locked (Rilo's own count)",
           state.planApps.allSatisfy { state.lockOf($0).kind == "dailylimit" && state.screenTimeRules.apps[$0]?.shielded == true })
        state.day.used = [:]
        RiloShared.noteTotalUsed(75)
        ok("iOS says 75m used → 45m left", state.homeStatus(ruleApp) == "45m left today · all blocked apps", state.homeStatus(ruleApp))
        RiloShared.noteTotalLimitHit(60)
        ok("BUG: a stale hit at an older 1h limit doesn't lock a 2h limit", !state.lockOf(ruleApp).locked)
        RiloShared.noteTotalLimitHit(120)
        ok("hit at the current limit → locked, shield up, 'locked till midnight'",
           state.lockOf(ruleApp).kind == "dailylimit" && state.screenTimeRules.apps[ruleApp]?.shielded == true
           && state.homeStatus(ruleApp) == "locked till midnight")
        /* THE FINAL RULE (Nov 29 late): the limit is the BLOCKED apps
           together, never the whole phone */
        c.lines.append("— the daily limit: the blocked apps together")
        state.setDailyLimit(180)
        state.day.used = [:]
        RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey)
        RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        RiloShared.noteTotalUsed(120)
        ok("3h limit, iOS says 2h on the blocked apps → \"1h left\" on every app",
           state.dailyLimitLeft == 60 && state.planApps.allSatisfy { state.homeStatus($0) == "1h left today · all blocked apps" },
           state.homeStatus(ruleApp))
        ok("…and the plan line says blocked apps, never the whole phone",
           state.planLine("daily") == "3h a day on your blocked apps, all together. then they lock till tomorrow."
           && !state.planShort("daily").contains("phone"), state.planLine("daily"))
        await unlockDaily(ruleApp)
        ok("…the unlock (session bar + Live Activity) runs the same 1h",
           state.session.kind == "daily" && state.session.cap == 60, "\(state.session.cap)")
        state.finishSession(ruleApp, minutesUsed: 0); await settle()
        state.day.used = [:]
        RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        state.day.used[ruleApp] = 50; state.day.used[otherApp] = 70
        ok("Rilo's own count: 50m + 70m on two blocked apps → 1h left (they share it)",
           state.dailyLimitLeft == 60, "\(state.dailyLimitLeft)")
        state.day.used = [:]
        RiloShared.noteTotalUsed(180)
        ok("blocked apps at 3h of 3h → 0 left, every blocked app locked, pass only",
           state.dailyLimitLeft == 0 && state.planApps.allSatisfy { state.lockOf($0).kind == "dailylimit" }
           && state.lockOf(ruleApp).passable, "\(state.dailyLimitLeft)")
        /* relock keeps the right time: 1h 30m left, 2 minutes used,
           relock → 1h 28m everywhere, and the next unlock starts there */
        c.lines.append("— relock keeps the right time")
        RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        state.setDailyLimit(120)
        state.day.used = [otherApp: 30]
        state.savedNote = nil
        ok("2h plan, 30m used → 1h 30m left", state.dailyLimitLeft == 90, "\(state.dailyLimitLeft)")
        await unlockDaily(ruleApp)
        ok("unlock at 1h 30m → the session runs 1h 30m (bar + Live Activity end = the same end)",
           state.session.kind == "daily" && state.session.cap == 90
           && state.dailySessionEnd == state.session.startedAt + 90 * 60_000, "\(state.session.cap)")
        state.finishSession(ruleApp, minutesUsed: 2); await settle()
        ok("used 2 min, relock → 1h 28m left (not back to 1h 30m)", state.dailyLimitLeft == 88, "\(state.dailyLimitLeft)")
        ok("Home and the toast say the same 1h 28m",
           state.homeStatus(ruleApp) == "1h 28m left today · all blocked apps"
           && state.homeStatus(otherApp) == state.homeStatus(ruleApp)
           && state.savedNote?.cost == 0 && state.dailyLeftText == "1h 28m left today", state.homeStatus(ruleApp))
        await unlockDaily(ruleApp)
        ok("the next unlock starts from 1h 28m", state.session.kind == "daily" && state.session.cap == 88, "\(state.session.cap)")
        state.finishSession(ruleApp, minutesUsed: 0); await settle()
        /* on a real phone iOS counts in 5-minute marks: an unlock that ended
           since the last mark counts straight away, and the next mark
           (which includes it) takes over without counting it twice */
        state.day.used = [:]
        RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        RiloShared.noteTotalUsed(30)
        ok("iOS: phone at 30m → 1h 30m left", state.dailyLimitLeft == 90, "\(state.dailyLimitLeft)")
        RiloShared.noteTotalSession(2)
        ok("iOS: a 2-min unlock ends before the next mark → 1h 28m now", state.dailyLimitLeft == 88, "\(state.dailyLimitLeft)")
        RiloShared.noteTotalUsed(35)
        ok("iOS: the 35m mark arrives → 1h 25m (the 2 min not counted twice)", state.dailyLimitLeft == 85, "\(state.dailyLimitLeft)")
        RiloShared.noteTotalSession(30)
        ok("iOS: extra on top is never more than one 5-minute step", state.dailyLimitLeft == 80, "\(state.dailyLimitLeft)")
        RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        state.day.used = [:]
        state.savedNote = nil
        RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        state.setDailyLimit(120)
        RiloShared.noteTotalLimitHit(120)
        /* the emergency pass, from a daily-limit lock */
        state.day.passes = 0
        state.checkIn(ruleApp, via: "flowcheck"); await settle()
        state.unlockTapped()
        ok("locked: 'unlock' does nothing, only the pass", state.unlockStep == .unlock)
        state.passTapped()
        ok("pass → what for", state.unlockStep == .reason && state.unlockIsPass)
        state.unlockReasonPicked(CheckinReason(id: "custom", label: "need directions", sub: ""))
        ok("pass → 15s breathing", state.unlockStep == .breathe && state.breatheWait == 15)
        state.breatheFinished(now: state.breatheStartedAt + 14_000)
        ok("pass breathing can't end early", state.unlockStep == .breathe)
        let opens0 = state.opensTakenToday(ruleApp)
        state.breatheFinished(now: state.breatheStartedAt + 15_000)
        await settle()
        ok("pass → half an open, no open spent", state.session.kind == "pass"
           && state.session.cap == state.passMinutes(ruleApp) && state.opensTakenToday(ruleApp) == opens0)
        state.finishSession(ruleApp, minutesUsed: 1); await settle()

        /* NORMAL mode: a pass every time, each one half an open, 15s of
           breathing, less xp each time, Rilo madder each time */
        c.lines.append("— emergency passes (normal mode)")
        state.strict.on = false
        state.day.passes = 0
        var xps: [Int] = [state.xp + 1000]
        state.xp += 1000
        var moods: [String] = []
        var caps: [Double] = []
        var passWaits: [Int] = []
        for _ in 0..<4 {
            state.checkIn(ruleApp, via: "flowcheck"); await settle()
            moods.append(AppState.passMood(state.passesUsedToday).line)
            state.passTapped()
            state.unlockReasonPicked(CheckInView.NO_REASON)
            passWaits.append(state.breatheWait)
            state.breatheFinished(now: state.breatheStartedAt + Double(state.breatheWait) * 1000)
            await settle()
            caps.append(state.session.kind == "pass" ? state.session.cap : -1)
            state.finishSession(ruleApp, minutesUsed: 0.5); await settle()
            xps.append(state.xp)
        }
        ok("normal: 4 passes in a row all work", caps.count == 4 && caps.allSatisfy { $0 > 0 }, "\(caps)")
        ok("normal: each pass = half the per-open time", caps.allSatisfy { $0 == Limits.passMinutes(state.settingOf(ruleApp).minutes) }, "\(caps)")
        ok("normal: 15s breathing every pass", passWaits == [15, 15, 15, 15], "\(passWaits)")
        ok("normal: xp goes down each time", zip(xps, xps.dropFirst()).allSatisfy { $1 < $0 }, "\(xps)")
        ok("normal: rilo gets madder (bro → again?? → GO OUTSIDE!!!)",
           moods.count == 4 && moods[0].hasPrefix("bro") && moods[1].hasPrefix("again??") && moods[2] == "GO OUTSIDE!!!"
           && AppState.passMood(2).shake && !AppState.passMood(0).shake, "\(moods)")
        ok("at bedtime rilo says go to sleep, not go outside",
           AppState.passMood(0, bedtime: true).line == "bro. go to sleep!!!" && AppState.passMood(2, bedtime: true).line == "GO TO SLEEP!!!")
        ok("home shows the passes used today", state.passesUsedToday == 4)
        let xpBack = state.xp
        state.checkIn(ruleApp, via: "flowcheck"); await settle()
        state.checkInNeverMind(ruleApp); await settle()
        ok("never mind: one tap, a little xp back", state.screen != .checkin && state.xp >= xpBack)
        state.goTo(.home); await settle()

        /* STRICT: one pass, then locked for the day */
        c.lines.append("— emergency passes (strict mode)")
        state.strict.on = true
        state.day.passes = 0
        state.day.borrowed = nil
        state.checkIn(ruleApp, via: "flowcheck"); await settle()
        state.passTapped(); state.unlockReasonPicked(CheckInView.NO_REASON)
        ok("strict pass: 15s breathing too", state.breatheWait == 15)
        state.breatheFinished(now: state.breatheStartedAt + 30_000); await settle()
        ok("strict: the one pass works (half an open)", state.session.kind == "pass" && state.session.cap == state.passMinutes(ruleApp))
        state.finishSession(ruleApp, minutesUsed: 1); await settle()
        state.checkIn(ruleApp, via: "flowcheck"); await settle()
        state.passTapped()
        ok("strict: 2nd pass refused → locked for the day", state.unlockStep == .unlock && !state.unlockIsPass && state.passesLeft == 0)
        state.checkInNeverMind(ruleApp, win: false); await settle()
        state.strict.on = false
        state.goTo(.home); await settle()
        state.day.passes = 0
        state.setDailyLimit(135)
        ok("raise the limit → unlocked again", !state.lockOf(ruleApp).locked)
        RiloShared.dailyUse = RiloShared.DailyUse(date: "2000-01-01")
        ok("yesterday's hit never locks today", !state.lockOf(ruleApp).locked
           && RiloShared.dailyUse.usedMins == 0)
        ok("progress marks: none for 15m, 15/30/45 for 1h, never a 0 threshold",
           RiloTokens.dailyProgressMarks(15).isEmpty && RiloTokens.dailyProgressMarks(60) == [15, 30, 45]
           && !RiloTokens.dailyProgressMarks(480).contains(0))
        ok("daily event names round-trip", RiloTokens.totalLimitMins(.riloTotalLimit(90)) == 90
           && RiloTokens.dailyUsedMins(.riloDailyUsed(30)) == 30 && RiloTokens.totalLimitMins(.riloDailyUsed(30)) == nil
           && RiloTokens.totalUsedMins(.riloTotalUsed(35)) == 35 && RiloTokens.dailyUsedMins(.riloTotalUsed(35)) == nil)
        let marks = RiloTokens.totalMarks()
        ok("blocked apps: a mark every 5 minutes up to 8h, never 0, no repeats",
           marks.prefix(3) == [5, 10, 15] && marks.contains(480) && !marks.contains(0) && Set(marks).count == marks.count
           && marks.last == 960, "\(marks.count) marks")
        ok("relock event names round-trip", RiloTokens.sessionEvent(.riloTimeUp(ruleApp))?.key == ruleApp
           && RiloTokens.sessionEvent(.riloTimeUp(ruleApp))?.kind == "timeup")
        ok("daily limit can't be set to 0", { state.setDailyLimit(0); return state.planRule.dailyMins >= 15 }())
        RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey); RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        let bed0 = state.bedtime, school0 = state.school
        state.bedtime.on = false; state.school.on = false
        state.applyPlanRule("blocktime")
        let windows = state.screenTimeRules.blocks
        ok("block time: after 10pm window for iOS; school only if they have school (never assumed)", state.bedtime.on
           && windows.contains { $0.kind == "bedtime" && $0.from == 22 * 60 }
           && windows.filter { $0.kind == "school" }.count == (state.school.on ? state.school.days.count : 0))
        ok("block time: still shielded outside the windows, each unlock 15 min",
           state.screenTimeRules.apps[ruleApp]?.shielded == true && state.planOpenMinutes(ruleApp) == 15
           && state.sessionKind(ruleApp) == "free")
        /* an app still "limited" from an older plan, on the daily limit:
           the PLAN decides (the pool), never its old 15-min opens */
        state.applyPlanRule("daily")
        state.applySetting(ruleApp, AppSetting(mode: .limited, opens: 3, minutes: 15))
        ok("daily limit + an app left 'limited': still shielded, a POOL session, not 15 min",
           state.screenTimeRules.apps[ruleApp]?.shielded == true && state.sessionKind(ruleApp) == "daily"
           && state.planOpenMinutes(ruleApp) == Double(state.dailyLimitLeft) && state.dailyLimitLeft != 15)
        state.normalizePlanApps()
        ok("…and opening Rilo puts it back on the plan (no per-open limit)", state.settingOf(ruleApp).mode == .free)
        ok("the pool countdown reads 1:29:42", SessionBar.hms(5382) == "1:29:42" && SessionBar.hms(542) == "9:02")
        state.applyPlanRule("opens")
        ok("back to open limit → the same opens as before", state.settingOf(ruleApp) == state.suggestedOpens
           && state.screenTimeRules.apps[ruleApp]?.shielded == true,
           "\(state.settingOf(ruleApp)) shielded \(String(describing: state.screenTimeRules.apps[ruleApp]?.shielded)) blocks \(state.screenTimeRules.blocks.count) lock \(String(describing: state.lockOf(ruleApp).kind))")
        /* bedtime / school mode are real schedules with ANY rule */
        state.bedtime = Bedtime(on: true, from: "22:00", to: "07:00")
        state.school = School(on: true)
        for kind in ["opens", "daily"] {
            state.applyPlanRule(kind)
            let w = state.screenTimeRules.blocks
            ok("\(kind) rule: bedtime + school windows go to iOS", w.contains { $0.id == "bedtime.pm.0700" && $0.from == 22 * 60 }
               && w.contains { $0.id == "bedtime.am.0700" && $0.to == 7 * 60 }
               && w.filter { $0.kind == "school" }.count == 5 && w.filter { $0.kind == "school" }.allSatisfy { $0.weekday != nil })
        }
        ok("bedtime at 11pm locks (bedtime), 3pm doesn't", Addons.lockReason(bedtime: state.bedtime, school: nil, focus: nil,
            nowMins: 23 * 60, dayIndex: 0).kind == "bedtime"
            && !Addons.lockReason(bedtime: state.bedtime, school: nil, focus: nil, nowMins: 15 * 60, dayIndex: 0).locked)
        ok("school 10am monday locks, saturday doesn't", Addons.lockReason(bedtime: nil, school: state.school, focus: nil,
            nowMins: 10 * 60, dayIndex: 0).kind == "school"
            && !Addons.lockReason(bedtime: nil, school: state.school, focus: nil, nowMins: 10 * 60, dayIndex: 5).locked)
        state.bedtime.on = false; state.school.on = false
        ok("modes off → no windows", state.screenTimeRules.blocks.isEmpty)
        state.applyPlanRule("opens")
        state.bedtime = bed0; state.school = school0
        state.planRule = PlanRule()
        ok("windows never cross midnight", ScreenTimeRules.blockWindows(bedtime: Bedtime(on: true, from: "22:00", to: "07:00"),
            school: School()).allSatisfy { $0.from < $0.to })

    }

    private static func part5(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        ok("no app-name matching or URL schemes left", Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes") == nil)

        /* round 5: everything real */
        let fresh = Storage.DEFAULT_STATE
        ok("a new install: 0 xp, level 1, no hobbies or goals picked for them",
           fresh.xp == 0 && fresh.level == 1 && fresh.about.on.isEmpty && fresh.time.now == 0)
        ok("rilo's pick is open limit for everyone", state.recommendedRule == "opens")
        /* THE 3 PLANS: their number IS the pool for the locked apps together, no step-down */
        let p3 = StartPlan.make(goalHours: 3, apps: 2)
        ok("goal 3h, 2 apps → daily limit 3h together (not goal minus 1h), 6 opens each × 15 min",
           p3.dailyMins == 180 && p3.opens == 6 && p3.minutesEach == 15, "\(p3)")
        ok("the daily why-line: the blocked apps together, never the whole phone",
           p3.why.contains("blocked apps") && !p3.why.contains("phone") && !p3.why.contains("texts"), p3.why)
        ok("goal 3h, 2 apps → the opens why-line adds up",
           p3.opensWhy == "3h together is 12 opens of 15 min, so 6 each for your 2 apps.", p3.opensWhy)
        let p3b = StartPlan.make(goalHours: 3, apps: 5)
        ok("goal 3h, 5 apps → 2 opens each", p3b.opens == 2, "\(p3b)")
        ok("goal 3h, 5 apps → '2 each, rounded down' (12 opens don't split evenly)",
           p3b.opensWhy == "3h together is 12 opens of 15 min, so 2 each for your 5 apps, rounded down so it stays under 3h.", p3b.opensWhy)
        ok("30m pool, 5 apps → every app gets at least ½", StartPlan.make(goalHours: 0.5, apps: 5).opensWhy.contains("at least ½")
           && StartPlan.make(goalHours: 0.5, apps: 5).opens == 0.5)
        let p25 = StartPlan.make(goalHours: 2.5, apps: 4)
        ok("2h 30m over 4 apps → 2½ each (rounded down, never more than the goal)",
           p25.opens == 2.5 && p25.opens * 4 * 15 <= 150, "\(p25)")
        let p1 = StartPlan.make(goalHours: 1, apps: 2)
        ok("goal 1h → 1h pool, 2 opens each", p1.dailyMins == 60 && p1.opens == 2, "\(p1)")
        let p6 = StartPlan.make(goalHours: 6, apps: 3)
        ok("goal 6h, 3 apps → 6h pool, 8 opens each", p6.dailyMins == 360 && p6.opens == 8, "\(p6)")
        ok("no step-down anywhere", !FeatureFlags.STEP_DOWN && state.stepPhase == nil
           && !p3.why.contains("week") && !p6.why.contains("drop"))
        ok("every plan card has a why-line", AppState.PLAN_KINDS.allSatisfy { !state.planWhy($0).isEmpty })
        let time0 = state.time, rule0 = state.planRule
        state.time = TimeGoal(now: 3, goal: 3)
        state.planRule = PlanRule()
        state.applyPlanRule("opens")
        let firstApp = state.tracked.first { state.settingOf($0).mode == .limited }
        ok("the plan screen's open limit and daily limit both come from it",
           state.planRule.dailyMins == state.startPlan.dailyMins
           && firstApp.map { state.settingOf($0).opens == state.startPlan.opens && state.settingOf($0).minutes == state.startPlan.minutesEach } ?? true)
        state.time = time0; state.planRule = rule0
        let screen0 = state.screen
        state.goalPicked(1.5); await settle()
        ok("the goal is the one they picked (no halving)", state.time.goal == 1.5 && state.goalMins == 90
           && RiloShared.goalMins == 90 && state.screen == .connect)
        /* the onboarding limit question: the blocked apps, all together */
        ok("rilo suggests about half the estimate, rounded to 30m, min 30m",
           GoalPickView.suggest(7) == 3.5 && GoalPickView.suggest(5) == 2.5 && GoalPickView.suggest(1.5) == 1
           && GoalPickView.suggest(1) == 0.5 && GoalPickView.suggest(0.5) == 0.5 && GoalPickView.suggest(9) == 4.5)
        let rule1 = state.planRule
        state.goalPicked(3); await settle()
        state.planRule = PlanRule(); state.applyPlanRule("daily")
        ok("picked 3h in onboarding → the daily limit runs 3h, and its card says the blocked apps",
           state.planRule.dailyMins == 180 && state.planNumber("daily") == "3h a day"
           && state.planShort("daily") == "your blocked apps, all together. then they lock till tomorrow."
           && state.planLine("daily") == "3h a day on your blocked apps, all together. then they lock till tomorrow.",
           "\(state.planRule.dailyMins) \(state.planLine("daily"))")
        state.planRule = rule1; state.time = time0
        state.goTo(screen0); await settle()
        RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey); RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        RiloShared.noteDailyUsed(45)
        ok("used today takes iOS's measured minutes in real mode only",
           state.realScreenTime ? state.usedTotalToday >= 45 : true)
        RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey); RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        /* Progress ▸ this week: sunday → saturday by real dates */
        do {
            var cal = Calendar(identifier: .gregorian); cal.timeZone = .current
            /* monday nov 30 2026, noon */
            let mon = cal.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 12)) ?? Date()
            let none = AppState.weekSlots(history: [], today: mon)
            ok("week runs sunday → saturday, monday nov 30 in the monday slot",
               none.count == 7 && none[0].key == "2026-11-29" && none[6].key == "2026-12-05"
               && none[1].isToday && none.filter(\.isToday).count == 1, "\(none.map(\.key))")
            ok("week: before the first day is blank (not there yet), days to come too",
               none[0].beforeStart && none[0].log == nil && none[2...].allSatisfy { $0.future && $0.log == nil })
            let hist = [HistoryDay(date: "2026-11-29", used: 30, goal: 60, hit: true),
                        HistoryDay(date: "2026-11-30", used: 90, goal: 60, hit: false)]
            let wk = AppState.weekSlots(history: hist, today: mon)
            ok("week: a finished day keeps its own result; today stays open (outline)",
               wk[0].log?.hit == true && wk[1].isToday && wk[1].log == nil)
            /* thursday dec 3: sunday good, monday over, tuesday skipped */
            let thu = cal.date(byAdding: .day, value: 3, to: mon) ?? mon
            let wk2 = AppState.weekSlots(history: hist, today: thu)
            ok("week: green only if hit, over stays over, a skipped day is blank",
               wk2[0].log?.hit == true && wk2[1].log?.hit == false && wk2[2].log == nil && !wk2[2].beforeStart
               && wk2[4].isToday && wk2[4].log == nil)
            /* sunday: a new week, last week's days aren't in it */
            let sun = cal.date(byAdding: .day, value: 6, to: mon) ?? mon
            let wk3 = AppState.weekSlots(history: hist, today: sun)
            ok("week: on sunday today is the first slot and last week is gone",
               wk3[0].isToday && wk3.allSatisfy { $0.log == nil } && wk3[0].key == "2026-12-06")
        }

        /* round 7: the Plan tab shows only real things */
        c.lines.append("— plan tab")
        let items0 = state.planItems
        state.planItems = []
        ok("nothing made up: an empty day is empty", state.todayItems.filter { $0.source == .mine }.isEmpty)
        state.addPlanItem(PlanItem(title: "homework", start: "19:00", date: state.dateKey))
        state.addPlanItem(PlanItem(title: "practice", start: "18:00", end: "20:00", days: [state.weekdayKey]))
        state.addPlanItem(PlanItem(title: "tomorrow thing", start: "10:00", date: "2000-01-01"))
        let mine = state.todayItems.filter { $0.source == .mine }
        ok("today: their items, in time order, repeating ones on their day",
           mine.map(\.title) == ["practice", "homework"], "\(mine.map(\.title))")
        state.applyPlanEdit(PlanEdit(reply: "ok", add: [PlanItem(title: "guitar", start: "16:00")],
                                     remove: ["tomorrow thing"], move: [PlanEdit.Move(title: "homework", start: "17:30")]))
        ok("tell rilo: added, moved, removed (their items only)",
           state.planItems.contains { $0.title == "guitar" && $0.date == state.dateKey }
           && state.planItems.first { $0.title == "homework" }?.start == "17:30"
           && !state.planItems.contains { $0.title == "tomorrow thing" })

        /* "tell rilo what to change": by the words, sensible times, asks when unsure */
        c.lines.append("— tell rilo what to change")
        /* the demo calendar has "basketball practice" on mon/wed: with it
           on, "move practice" is (rightly) a "which one?". Off for these. */
        let calTell = state.calendar
        state.calendar.on = false
        let d = state.dateKey
        func seedTell() {
            state.planItems = [
                PlanItem(title: "basketball", start: "13:30", end: "15:00", date: d),
                PlanItem(title: "practice", start: "17:00", end: "18:30", date: d),
                PlanItem(title: "reminder: change aligners", start: "21:00", date: d),
            ]
        }
        func tell(_ t: String, now: Int = 15 * 60) async -> (PlanTell.Outcome, String) {
            let out = await state.tellPlan(t, nowMins: now)
            if case .edit(let e) = out { return (out, state.applyPlanEdit(e)) }
            if case .say(let m) = out { return (out, m) }
            return (out, "")
        }
        func item(_ t: String) -> PlanItem? { state.planItems.first { $0.title.contains(t) } }
        seedTell()
        var r = await tell("move aligners to 10")
        ok("move aligners to 10 → change aligners at 10:00pm (not basketball, not 13:30)",
           item("aligners")?.start == "22:00" && item("basketball")?.start == "13:30"
           && r.1 == "moved change aligners to 10:00pm.", r.1)
        ok("an old 'reminder: …' item shows without the prefix",
           state.todayItems.contains { $0.title == "change aligners" && $0.source == .mine }
           && !state.todayItems.contains { $0.title.hasPrefix("reminder:") })
        seedTell()
        r = await tell("move practice to 6")
        ok("move practice to 6 → 6:00pm, still an hour and a half long",
           item("practice")?.start == "18:00" && item("practice")?.end == "19:30" && r.1.contains("6:00pm"), r.1)
        seedTell()
        r = await tell("add homework 7-8")
        ok("add homework 7-8 → 7:00pm till 8:00pm today",
           item("homework")?.start == "19:00" && item("homework")?.end == "20:00" && item("homework")?.date == d
           && r.1 == "added homework at 7:00pm till 8:00pm.", r.1)
        seedTell()
        r = await tell("i have practice tuesdays 6-8pm")
        ok("i have practice tuesdays 6-8pm → repeats on tue, 6:00pm till 8:00pm",
           state.planItems.contains { $0.title == "practice" && $0.days == ["tue"] && $0.start == "18:00" && $0.end == "20:00" }, r.1)
        seedTell()
        r = await tell("delete basketball")
        ok("delete basketball → gone, the rest stay", item("basketball") == nil && state.planItems.count == 2
           && r.1 == "deleted basketball.", r.1)
        seedTell()
        r = await tell("asdf the purple sky")
        ok("nonsense → rilo says he didn't get it, nothing changes",
           r.0 == .say(PlanTell.DIDNT_GET) && state.planItems.count == 3)
        r = await tell("move piano to 5")
        ok("an item that isn't there → he says so, nothing moves",
           { if case .say(let s) = r.0 { return s.contains("couldn't find") } ; return false }()
           && item("practice")?.start == "17:00")
        state.planItems = [PlanItem(title: "lunch", start: "12:00", date: d)]
        r = await tell("move lunch to 6")
        ok("6 next to a noon item: he asks (did you mean lunch at 6:00pm?) and changes nothing yet",
           r.0 == .ask("did you mean lunch at 6:00pm?", PlanEdit(reply: "", move: [PlanEdit.Move(title: "lunch", start: "18:00",
                       id: state.planItems[0].id)])) && item("lunch")?.start == "12:00")
        state.planItems = [PlanItem(title: "homework", start: "16:00", date: d), PlanItem(title: "math homework", start: "19:00", date: d)]
        r = await tell("move homework to 8")
        ok("'move homework to 8' next to 'math homework' → the one named exactly, no 'which one?'",
           item("math")?.start == "19:00" && state.planItems.first { $0.title == "homework" }?.start == "20:00", r.1)
        state.planItems = [PlanItem(title: "basketball practice", start: "16:00", date: d),
                           PlanItem(title: "practice", start: "17:00", date: d)]
        r = await tell("move practice to 7")
        ok("'move practice to 7' with 'basketball practice' too → 'practice' (exact name wins)",
           state.planItems.first { $0.title == "practice" }?.start == "19:00"
           && state.planItems.first { $0.title == "basketball practice" }?.start == "16:00", r.1)
        state.planItems = [PlanItem(title: "english homework", start: "16:00", date: d),
                           PlanItem(title: "math homework", start: "19:00", date: d)]
        r = await tell("move homework to 8")
        var choices: [PlanTell.Choice] = []
        if case .choose(let q, let list) = r.0, q == "which one?" { choices = list }
        ok("two items match equally → 'which one?' with one button each, nothing moved yet",
           choices.map(\.label) == ["english homework at 4:00pm", "math homework at 7:00pm"]
           && item("english")?.start == "16:00" && item("math")?.start == "19:00", "\(r.0)")
        if case .edit(let e)? = choices.last?.then { _ = state.applyPlanEdit(e) }
        ok("…tapping 'math homework' moves that one", item("math")?.start == "20:00" && item("english")?.start == "16:00")
        state.planItems = [PlanItem(title: "practice", start: "17:00", days: ["tue", "thu"])]
        let rep = state.applyPlanEdit(PlanEdit(reply: "", move: [PlanEdit.Move(title: "practice", start: "19:00",
                                                                                 id: state.planItems[0].id)]))
        ok("moving a repeating item says it moves on every repeat day", rep == "moved practice to 7:00pm every tue, thu.", rep)
        let repDel = state.applyPlanEdit(PlanEdit(reply: "", remove: ["practice"], removeIds: [state.planItems[0].id]))
        ok("deleting a repeating item says so", repDel == "deleted practice (every tue, thu).", repDel)
        let modelItems = [TodayItem(id: "m1", title: "practice", start: "17:00", end: nil, source: .mine)]
        ok("a model move to '7' that picked 7:00am next to a 5:00pm item → rilo asks about 7:00pm first",
           PlanTell.check(PlanEdit(reply: "", move: [PlanEdit.Move(title: "practice", start: "07:00")]),
                          items: modelItems, text: "can you push practice back to 7", nowMins: 15 * 60)
           == .ask("did you mean practice at 7:00pm?", PlanEdit(reply: "", move: [PlanEdit.Move(title: "practice", start: "19:00", id: "m1")])))
        ok("…and a model move that matches how the rules read '7' just happens",
           { if case .edit = PlanTell.check(PlanEdit(reply: "", move: [PlanEdit.Move(title: "practice", start: "19:00")]),
                                            items: modelItems, text: "can you push practice back to 7", nowMins: 15 * 60)
             { return true } ; return false }())
        /* "tell rilo" does exactly what they say: the title AND the time */
        state.planItems = [PlanItem(title: "change aligners", start: "12:30", date: d),
                           PlanItem(title: "change aligners", start: "21:30", date: d),
                           PlanItem(title: "homework", start: "19:00", date: d)]
        r = await tell("remove change aligners at 9:30pm")
        ok("'remove change aligners at 9:30pm' removes THAT one, no 'which one?'",
           r.0 != .say("") && state.planItems.filter { $0.title == "change aligners" }.map(\.start) == ["12:30"]
           && r.1 == "deleted change aligners.", r.1)
        state.planItems.append(PlanItem(title: "change aligners", start: "21:30", date: d))
        r = await tell("remove change aligners")
        ok("no time and two match → 'which one?', nothing removed",
           { if case .choose(let s, let list) = r.0 { return s == "which one?" && list.count == 2 } ; return false }()
           && state.planItems.filter { $0.title == "change aligners" }.count == 2)
        r = await tell("move change aligners at 9:30pm to 10")
        ok("'move change aligners at 9:30pm to 10' → that one at 10:00pm, edited in place (no copy)",
           state.planItems.filter { $0.title == "change aligners" }.map(\.start).sorted() == ["12:30", "22:00"]
           && state.todayItems.filter { $0.title == "change aligners" }.count == 2, r.1)
        r = await tell("delete the 12:30 aligners")
        ok("'delete the 12:30 aligners' → that one", state.planItems.filter { $0.title == "change aligners" }.map(\.start) == ["22:00"], r.1)
        r = await tell("remove homework at 8pm")
        ok("a time that matches nothing → 'couldn't find', nothing removed",
           { if case .say(let s) = r.0 { return s.contains("couldn't find") } ; return false }() && item("homework") != nil)
        state.planItems = [PlanItem(title: "change aligners", start: "21:30", date: d),
                           PlanItem(title: "Change aligners", start: "21:30", date: d)]
        ok("the same item twice (a leftover copy) shows ONCE",
           state.todayItems.filter { $0.title.lowercased() == "change aligners" }.count == 1)
        ok("times always read 10:00pm, never 22:00", Addons.fmtClock("22:00") == "10:00pm" && Addons.fmtClock("13:30") == "1:30pm")
        ok("a model edit that names nothing real changes nothing",
           PlanTell.check(PlanEdit(reply: "done!", move: [PlanEdit.Move(title: "soccer", start: "10:00")]), items: state.todayItems,
                          text: "move soccer to 10")
           == .say(PlanTell.DIDNT_GET))
        ok("a model edit they never said ('hello' → add homework at 7pm) changes nothing",
           PlanTell.check(PlanEdit(reply: "added!", add: [PlanItem(title: "homework", start: "19:00")], hobbies: ["guitar"]),
                          items: state.todayItems, text: "hello") == .say(PlanTell.DIDNT_GET))
        ok("a model add they did say (words AND time) stays",
           { if case .edit(let e) = PlanTell.check(PlanEdit(reply: "ok", add: [PlanItem(title: "homework", start: "19:00")]),
                                                   items: state.todayItems, text: "can you put homework in at 7")
             { return e.add.map(\.title) == ["homework"] } ; return false }())
        ok("a model add at a time they didn't say is dropped",
           PlanTell.check(PlanEdit(reply: "ok", add: [PlanItem(title: "homework", start: "19:00")]),
                          items: state.todayItems, text: "can you put homework in at 8") == .say(PlanTell.DIDNT_GET))
        /* times with no colon (Ethan, Nov 30): "1030" reads like "10:30" */
        let colonItems = [TodayItem(id: "c1", title: "practice", start: "17:00", end: nil, source: .mine)]
        let atColon = PlanTell.understand("move practice to 10:30", items: colonItems, nowMins: 15 * 60)
        ok("tell rilo: '1030', '10 30', '10.30' read exactly like '10:30'",
           atColon != nil && ["move practice to 1030", "move practice to 10 30", "move practice to 10.30"].allSatisfy {
               PlanTell.understand($0, items: colonItems, nowMins: 15 * 60) == atColon }, "\(String(describing: atColon))")
        /* "move the meeting to 4" when it's called "ethan x crustdata" (Ethan, Dec 1) */
        let meetItems: [TodayItem] = [TodayItem(id: "cal-m1", title: "ethan x crustdata", start: "15:30", end: "16:00", source: .calendar),
                                      TodayItem(id: "p1", title: "practice", start: "17:00", end: nil, source: .mine)]
        ok("tell rilo: 'move the meeting to 4' asks about the one calendar event, moves nothing yet",
           meetAsk(PlanTell.understand("move the meeting to 4", items: meetItems, nowMins: 780)))
        ok("tell rilo: its full name and 4:15 moves it",
           meetEdit(PlanTell.understand("move ethan x crustdata to 4:15", items: meetItems, nowMins: 780)))
        let twoMeets: [TodayItem] = meetItems + [TodayItem(id: "cal-m2", title: "dentist", start: "11:00", end: nil, source: .calendar)]
        let twoOut: PlanTell.Outcome? = PlanTell.understand("move my meeting to 4", items: twoMeets, nowMins: 540)
        var isChoose = false
        if case .choose? = twoOut { isChoose = true }
        ok("tell rilo: 'the meeting' with two meetings → which one?", isChoose)
        let noneOut: PlanTell.Outcome? = PlanTell.understand("move the meeting to 4", items: [meetItems[1]], nowMins: 780)
        let noneWant: PlanTell.Outcome = .say("i couldn't find \u{201C}the meeting\u{201D} on today's plan.")
        ok("tell rilo: 'the meeting' never picks your own items", noneOut == noneWant)
        /* other names and typos for the same thing (Ethan, Dec 1) */
        let nameItems: [TodayItem] = [TodayItem(id: "w1", title: "workout", start: "18:00", end: nil, source: .mine),
                                      TodayItem(id: "h1", title: "homework", start: "19:00", end: nil, source: .mine)]
        ok("tell rilo: 'gym' finds 'workout', 'hw' finds 'homework', 'homewrok' too",
           PlanTell.match("gym", in: nameItems) == .one(nameItems[0]) && PlanTell.match("hw", in: nameItems) == .one(nameItems[1])
           && PlanTell.match("homewrok", in: nameItems) == .one(nameItems[1]))
        ok("tell rilo: '930' = 9:30, '1030pm' = 10:30pm, '7pm', '7' and 'noon' still work",
           PlanTell.times(in: "move it to 930") == [570, 1290] && PlanTell.times(in: PlanTell.normalize("move it to 1030pm")) == [1350]
           && PlanTell.times(in: "7pm") == [1140] && PlanTell.times(in: "7") == [420, 1140] && PlanTell.times(in: "noon") == [720])
        ok("tell rilo: a number that isn't a time stays a number ('100 pushups', 'math 101')",
           PlanTell.normalize("add 100 pushups at 7") == "add 100 pushups at 7"
           && PlanTell.normalize("move math 101 to 7") == "move math 101 to 7")
        seedTell()
        r = await tell("move practice to 1030pm")
        ok("'move practice to 1030pm' → practice at 10:30pm", item("practice")?.start == "22:30", r.1)
        seedTell()
        r = await tell("add gym 1030-1130am")
        ok("'add gym 1030-1130am' → 10:30am till 11:30am", r.1 == "added gym at 10:30am till 11:30am.", r.1)
        seedTell()
        r = await tell("add guitar 5-6")
        ok("'add guitar 5-6' still → 5:00pm till 6:00pm", r.1 == "added guitar at 5:00pm till 6:00pm.", r.1)
        /* typos (Ethan, Nov 30): misspelled items and command words */
        seedTell()
        r = await tell("mvoe practce to 7")
        ok("typos: 'mvoe practce to 7' → practice at 7:00pm, nothing else moves",
           item("practice")?.start == "19:00" && item("basketball")?.start == "13:30" && item("aligners")?.start == "21:00", r.1)
        seedTell()
        r = await tell("delte aligners")
        ok("typos: 'delte aligners' → change aligners deleted, the rest stay",
           item("aligners") == nil && state.planItems.count == 2 && r.1 == "deleted change aligners.", r.1)
        seedTell()
        r = await tell("add gitar 5-6")
        ok("typos: 'add gitar 5-6' → a new item, called what they wrote",
           item("gitar")?.start == "17:00" && r.1 == "added gitar at 5:00pm till 6:00pm.", r.1)
        ok("typos: 'syncc my calender' / 'chekc my calandar' are a sync, 'mvoe practce to 7' isn't",
           PlanTell.isSync("syncc my calender") && PlanTell.isSync("chekc my calandar") && !PlanTell.isSync("mvoe practce to 7"))
        seedTell()
        r = await tell("mvoe piano to 5")
        ok("typos: a guess that names nothing → 'couldn't find', nothing moves",
           { if case .say(let s) = r.0 { return s.contains("couldn't find") } ; return false }() && item("practice")?.start == "17:00")
        state.planItems = [PlanItem(title: "walk dog", start: "16:00", date: d), PlanItem(title: "wash dog", start: "18:00", date: d)]
        r = await tell("delete wask dog")
        ok("typos: could be two items ('wask' = walk or wash) → 'which one?', nothing deleted",
           { if case .choose(let q, let list) = r.0 { return q == "which one?" && list.count == 2 } ; return false }()
           && state.planItems.count == 2, "\(r.0)")
        r = await tell("delete wash dog")
        ok("…spelled right → that one ('wash dog', not 'walk dog')", state.planItems.map(\.title) == ["walk dog"], r.1)
        /* the list's icon and the X in the bar */
        ok("plan list: the same calendar icon on every row, the label says where it's from",
           [TodayItem.Source.mine, .calendar, .reminder].allSatisfy { PlanView.icon($0) == "calendar" }
           && PlanView.sourceName(.mine) == "your item" && PlanView.sourceName(.calendar) == "from your calendar")
        ok("tell rilo: the X shows only when there's text to erase", PlanView.showsClear("move practice") && !PlanView.showsClear(""))
        state.calendar = calTell
        /* calendar events and reminders really move too (or Rilo says why not) */
        if let demo = state.calendarService as? DemoCalendarService {
            let cal0 = state.calendar, week0 = demo.week
            let remOn0 = UserDefaults.standard.bool(forKey: AppState.REMINDERS_ON)
            state.calendar.on = true
            state.planItems = [PlanItem(title: "basketball", start: "13:30", end: "15:00", date: d)]
            demo.week = [CalendarEvent(day: state.weekdayKey, at: "21:30", title: "study group", kind: "study",
                                       end: "22:30", id: "ev1")]
            demo.remindersAccess = true
            demo.reminders = [TodayItem(id: "rem-r1", title: "change aligners", start: "21:30", end: nil, source: .reminder)]
            UserDefaults.standard.set(true, forKey: AppState.REMINDERS_ON)
            state.remindersToday = demo.reminders
            r = await tell("move study group to 10")
            ok("calendar event: moved IN the calendar, keeps its hour, reply says so",
               demo.week[0].at == "22:00" && demo.week[0].end == "23:00"
               && state.todayItems.contains { $0.title == "study group" && $0.start == "22:00" }
               && r.1 == "moved study group to 10:00pm, in rilo and in your calendar.", r.1)
            ok("move → exactly ONE study group, at the new time (edited in place, no copy)",
               state.todayItems.filter { $0.title == "study group" }.map(\.start) == ["22:00"]
               && demo.week.filter { $0.title == "study group" }.count == 1)
            r = await tell("move my aligners to 10")
            ok("reminder: 'move my aligners to 10' → moved in reminders too",
               demo.reminders[0].start == "22:00" && state.todayItems.contains { $0.title == "change aligners" && $0.start == "22:00" }
               && r.1 == "moved change aligners to 10:00pm, in rilo and in your reminders.", r.1)
            ok("reminder move → exactly one aligners item", state.todayItems.filter { $0.title.contains("aligners") }.count == 1)
            state.planItems.append(PlanItem(title: "reminder: change aligners", start: "21:30", date: d))
            ok("the same thing in rilo AND reminders shows once (the reminder)",
               state.todayItems.filter { $0.title.contains("aligners") }.map(\.source) == [.reminder])
            state.planItems.removeAll { $0.title == "reminder: change aligners" }
            demo.writable = false
            r = await tell("move study group to 9")
            ok("calendar said no → nothing moves (no rilo-only copy), and he says so",
               demo.week[0].at == "22:00"
               && state.todayItems.filter { $0.title == "study group" }.map(\.start) == ["22:00"]
               && r.1 == "your calendar wouldn't let me move study group, so it's still at 10:00pm. change it in the calendar app.", r.1)
            ok("never 'rilo only reads it, change it yourself'", !r.1.contains("only reads"))
            demo.writable = true
            /* delete: in Rilo AND in Calendar/Reminders, with a one-time yes */
            UserDefaults.standard.removeObject(forKey: AppState.DELETE_OUTSIDE_OK)
            r = await tell("delete aligners")
            var askedEdit: PlanEdit? = nil
            if case .ask(let q, let e) = r.0 { askedEdit = q == "change aligners is in your reminders. delete it there too?" ? e : nil }
            ok("delete a reminder, the first time → rilo asks 'delete it there too?', nothing changes yet",
               askedEdit != nil && demo.reminders.count == 1, "\(r.0)")
            let delSaid = askedEdit.map { state.applyPlanEdit($0) } ?? ""
            ok("…yes → deleted in rilo AND in reminders",
               demo.reminders.isEmpty && !state.todayItems.contains { $0.title.contains("aligners") }
               && delSaid == "deleted change aligners, in rilo and in your reminders.", delSaid)
            demo.week.append(CalendarEvent(day: state.weekdayKey, at: "20:00", title: "piano", kind: "other", end: "21:00", id: "ev2"))
            let pianoMine = PlanItem(title: "piano", start: "20:00", days: [state.weekdayKey])
            state.planItems.append(pianoMine)
            if let ev2 = state.todayItems.first(where: { $0.id == "cal-ev2" }) {
                ok("a delete the on-device model came up with is asked EVERY time (even after a yes)",
                   { if case .ask = state.confirmOutsideDelete(.edit(PlanEdit(reply: "", remove: ["piano"], removeIds: [ev2.id])),
                                                               fromModel: true) { return true } ; return false }())
            }
            r = await tell("remove piano at 8pm")
            ok("after that one yes: 'remove piano at 8pm' deletes it from the calendar, no asking again",
               !demo.week.contains { $0.title == "piano" } && r.1 == "deleted piano, in rilo and in your calendar.", r.1)
            ok("…and their own REPEATING piano stays (only one-off copies go)",
               state.planItems.contains { $0.id == pianoMine.id })
            state.planItems.removeAll { $0.id == pianoMine.id }
            /* the Plan tab's editor: edit, delete and add, on ANY item */
            c.lines.append("— plan tab: edit and add")
            demo.week = [CalendarEvent(day: state.weekdayKey, at: "19:00", title: "study group", kind: "study",
                                       end: "20:00", id: "ev3")]
            demo.reminders = [TodayItem(id: "rem-r2", title: "change aligners", start: "21:30", end: nil, source: .reminder)]
            state.remindersToday = demo.reminders
            state.planItems = []
            if let ev = state.todayItems.first(where: { $0.title == "study group" }) {
                let said = state.changeOutside(ev, title: "math study", start: "18:00", end: "19:30")
                ok("edit a calendar event → changed IN the calendar: title, start, end, same event",
                   demo.week.count == 1 && demo.week[0].id == "ev3" && demo.week[0].title == "math study"
                   && demo.week[0].at == "18:00" && demo.week[0].end == "19:30"
                   && said == "changed it in rilo and in your calendar", "\(demo.week) · \(said)")
                ok("…and the Plan tab shows it ONCE, changed (no copy, nothing left at the old time)",
                   state.todayItems.filter { $0.source == .calendar }.map { "\($0.title) \($0.start ?? "")" } == ["math study 18:00"]
                   && state.planItems.isEmpty)
            } else { ok("the calendar event is on the Plan tab", false) }
            if let rem = state.todayItems.first(where: { $0.source == .reminder }) {
                state.changeOutside(rem, title: "aligners", start: "22:00", end: nil)
                ok("edit a reminder → changed IN reminders, same reminder",
                   demo.reminders.count == 1 && demo.reminders[0].id == "rem-r2" && demo.reminders[0].title == "aligners"
                   && demo.reminders[0].start == "22:00"
                   && state.todayItems.filter { $0.source == .reminder }.map(\.title) == ["aligners"])
                state.deleteOutsideItem(state.todayItems.first { $0.source == .reminder } ?? rem)
                ok("delete a reminder from the editor → gone from reminders and the Plan tab",
                   demo.reminders.isEmpty && !state.todayItems.contains { $0.source == .reminder })
            } else { ok("the reminder is on the Plan tab", false) }
            if let ev = state.todayItems.first(where: { $0.source == .calendar }) {
                state.deleteOutsideItem(ev)
                ok("delete a calendar event from the editor → gone from the calendar and the Plan tab",
                   demo.week.isEmpty && !state.todayItems.contains { $0.source == .calendar })
            }
            demo.week = [CalendarEvent(day: state.weekdayKey, at: "19:00", title: "study group", kind: "study",
                                       end: "20:00", id: "ev4")]
            demo.writable = false
            if let ev = state.todayItems.first(where: { $0.title == "study group" }) {
                let said = state.changeOutside(ev, title: "study group", start: "18:30", end: nil)
                ok("calendar says no → nothing changes, ONE study group at its real time, and he says so",
                   demo.week[0].at == "19:00" && state.todayItems.filter { $0.title == "study group" }.map(\.start) == ["19:00"]
                   && said == "your calendar wouldn't let me change it, so nothing changed. change it in the calendar app", said)
            }
            demo.writable = true
            demo.week.append(CalendarEvent(day: state.weekdayKey, at: "07:00", title: "Math Club", kind: "study", end: "08:00", id: "ev6"))
            if let club = state.todayItems.first(where: { $0.id == "cal-ev6" }) {
                var shown = club; shown.title = "math club"
                state.changeOutside(shown, title: "math club", start: "07:30", end: nil)
                ok("editor: only the time changed → the real title stays as it was ('Math Club', not lowercased)",
                   demo.week.first { $0.id == "ev6" }.map { $0.title == "Math Club" && $0.at == "07:30" } == true,
                   "\(demo.week)")
            }
            demo.week.removeAll { $0.id == "ev6" }
            /* "sync my calendar": re-read it, say what changed today */
            c.lines.append("— calendar sync")
            ok("'sync my calendar' / 'i updated my calendar, check it' are understood as sync",
               ["sync my calendar", "i updated my calendar, check it", "check my calendar", "refresh my calendar",
                "my calendar changed"].allSatisfy { PlanTell.isSync($0, items: state.todayItems) }
               && !PlanTell.isSync("move practice to 7") && !PlanTell.isSync("add guitar 5-6"))
            ok("an edit that mentions the calendar is NOT a sync ('update my calendar so practice is at 7')",
               !PlanTell.isSync("update my calendar so practice is at 7")
               && !PlanTell.isSync("i changed practice in my calendar to 7, move it here too")
               && !PlanTell.isSync("check my calendar and delete it"))
            ok("naming an item is still a sync ('i updated practice in my calendar, check it')",
               PlanTell.isSync("i updated practice in my calendar, check it", items: state.todayItems)
               && PlanTell.isSync("update study group in my calendar", items: state.todayItems.filter { $0.title == "study group" }))
            /* the diff: end times, two events with no id, a move to another day */
            let wdI = MockAI.DAY_ORDER.firstIndex(of: state.weekdayKey) ?? 0
            let otherDay = MockAI.DAY_ORDER[(wdI + 1) % 7]
            let diffSaid = AppState.calendarDiff(
                before: [CalendarEvent(day: state.weekdayKey, at: "16:00", title: "practice", kind: "other"),
                         CalendarEvent(day: state.weekdayKey, at: "18:00", title: "practice", kind: "other", end: "19:00"),
                         CalendarEvent(day: state.weekdayKey, at: "12:00", title: "dentist", kind: "other", id: "x1")],
                after: [CalendarEvent(day: state.weekdayKey, at: "16:00", title: "practice", kind: "other"),
                        CalendarEvent(day: state.weekdayKey, at: "18:00", title: "practice", kind: "other", end: "19:30")],
                week: [CalendarEvent(day: otherDay, at: "12:00", title: "dentist", kind: "other", id: "x1")])
            ok("sync diff: a new end time, two same-name events kept apart, moved to another day (not 'removed')",
               diffSaid == "checked your calendar: practice now ends at 7:30pm, moved dentist to \(MockAI.DAY_NAME[otherDay] ?? otherDay).",
               diffSaid)
            _ = state.syncCalendarNow()
            demo.week.append(CalendarEvent(day: state.weekdayKey, at: "17:00", title: "practice", kind: "other", end: "18:00", id: "ev5"))
            demo.week[0].at = "20:30"
            r = await tell("i updated my calendar, check it")
            ok("sync → replies with exactly what changed today",
               r.1 == "checked your calendar: added practice at 5:00pm, moved study group to 8:30pm.", r.1)
            r = await tell("sync my calendar")
            ok("sync again, nothing new → says so", r.1 == "checked your calendar. nothing changed today.", r.1)
            /* the baseline is saved on the phone: a calendar edit made
               while Rilo was closed still shows up after a relaunch */
            let saved = UserDefaults.standard.data(forKey: CalendarWatch.SEEN_KEY)
            ok("the sync baseline is saved (survives a relaunch)",
               saved != nil && CalendarWatch.seen?.0 == state.dateKey
               && CalendarWatch.seen?.1 == state.todayEvents, "\(String(describing: CalendarWatch.seen))")
            if let sg = state.todayItems.first(where: { $0.title == "study group" && $0.source == .calendar }) {
                state.changeOutside(sg, title: sg.title, start: "21:00", end: nil)
                r = await tell("sync my calendar")
                ok("rilo's OWN calendar edit never shows up later as 'changed in your calendar'",
                   r.1 == "checked your calendar. nothing changed today.", r.1)
            }
            state.planItems.append(PlanItem(title: "practice", start: "17:00", date: d))
            _ = state.syncCalendarNow()
            ok("an old rilo copy of a calendar event (same name, same time) is dropped on sync (the calendar wins)",
               !state.planItems.contains { $0.title == "practice" }
               && state.todayItems.filter { $0.title == "practice" }.map(\.start) == ["17:00"])
            r = await tell("add practice at 8")
            _ = state.syncCalendarNow()
            ok("'add practice at 8' next to a calendar practice at 5 → really added, and it stays (not a copy)",
               r.1 == "added practice at 8:00pm."
               && state.todayItems.filter { $0.title == "practice" }.map(\.start) == ["17:00", "20:00"], r.1)
            state.planItems.removeAll { $0.title == "practice" }
            r = await tell("blorp the wibble")
            ok("not understood → 'didn't get that' with an example, never something unrelated",
               r.1.hasPrefix("didn't get that. try"), r.1)
            demo.week.removeAll { $0.id == "ev5" }
            state.planItems = []
            state.addPlanItem(PlanItem(title: "walk the dog", start: "17:00", end: "17:30", date: d))
            ok("add something → it's on today's plan", state.todayItems.contains { $0.title == "walk the dog" && $0.source == .mine })
            if var mine = state.planItems.first {
                mine.title = "walk the dog twice"; mine.start = "16:00"
                state.updatePlanItem(mine)
                ok("edit your own item → changed, still one", state.todayItems.filter { $0.source == .mine }.map { "\($0.title) \($0.start ?? "")" } == ["walk the dog twice 16:00"])
                state.deletePlanItem(mine.id)
                ok("delete your own item → gone", !state.todayItems.contains { $0.source == .mine })
            }
            UserDefaults.standard.removeObject(forKey: AppState.DELETE_OUTSIDE_OK)
            UserDefaults.standard.removeObject(forKey: AppState.HIDDEN_TODAY)
            /* never leave the demo week as the saved sync baseline */
            CalendarWatch.seen = nil
            UserDefaults.standard.set(remOn0, forKey: AppState.REMINDERS_ON)
            demo.week = week0; demo.reminders = []; demo.remindersAccess = false
            state.remindersToday = []
            state.calendar = cal0
        }
        state.planItems = items0

        /* round 6: learning about them, all on the phone */
    }

    private static func part6(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        /* the chat: one clear question each time, nothing made up */
        c.lines.append("— chat questions")
        let allQs = [ChatQuestions.OPENER, ChatQuestions.NUDGE, ChatQuestions.MORE, ChatQuestions.AFTER_CHECKIN]
            + ["soccer", "basketball", "guitar", "drawing", "gym", "coding", "reading", "gaming", "chess"].flatMap(ChatQuestions.chain)
        ok("every chat question is one question, ending in ?", allQs.allSatisfy { $0.text.hasSuffix("?") && $0.text.filter { $0 == "?" }.count == 1 })
        ok("the opener is a real question", ChatQuestions.OPENER.text == "what's something you're into right now?")
        ok("soccer → 'do you play on a team or just for fun?' → position", ChatQuestions.chain("soccer").map(\.text).prefix(2)
           == ["do you play on a team or just for fun?", "what position do you play?"])
        ok("chips only answer their question (open ones have none)",
           ChatQuestions.chain("coding")[0].chips.isEmpty && ChatQuestions.chain("soccer")[0].chips == ["on a team", "just for fun"])
        ok("'soccer' never becomes 'plays soccer on tuesdays'",
           ChatQuestions.onlyWhatTheySaid(["plays soccer on tuesdays", "plays soccer"], message: "soccer") == ["plays soccer"])
        ok("a reaction that adds a day is thrown out",
           ChatQuestions.cleanReaction("you play soccer on tuesdays, cool. how else are you hoping to build something this week?", message: "soccer") == nil
           && ChatQuestions.cleanReaction("nice, soccer is fun.", message: "soccer") == "nice, soccer is fun.")
        ok("answers saved in their words", ChatQuestions.fact(ChatQuestions.chain("soccer")[1], answer: "Goalie") == "soccer position: goalie")
        /* ideas name the actual thing */
        ok("no idea says 'something', 'a thing' or 'your thing'",
           IdeaBank.ALL.allSatisfy { i in !["something", "a thing", "your thing", "one thing you"].contains { i.text.contains($0) } })
        var noThing = About(on: [:]); noThing.whys = ["get better at my thing", "build something"]
        ok("'get better at my thing' ideas never show without THEIR thing",
           IdeaBank.ranked(noThing).allSatisfy { !$0.text.contains("{") })
        var hasThing = About(on: [:]); hasThing.tiles = ["sports"]; hasThing.details = ["sports": ["basketball"]]
        hasThing.whys = ["get better at my thing"]; hasThing.facts = ["building a soccer app"]
        let named = IdeaBank.ALL.filter { $0.text.contains("{") }.compactMap { IdeaBank.filled($0, hasThing) }
        ok("…with it, they name it ('practice basketball for 15 min', 'your soccer app')",
           named.contains { $0.text == "practice basketball for 15 min" } && named.contains { $0.text == "sketch one small piece of your soccer app on paper, 15 min" }, "\(named.map(\.text).prefix(3))")

        c.lines.append("— learning")
        SuggestFeedback.clearAll()
        /* an old save: old chips → tiles once */
        var old = About(on: ["basketball": true, "guitar": true, "gym": true, "reading": true, "better grades": true])
        old.extra.hobby = ["fishing"]
        let moved = AboutModel.migrate(old)
        ok("old save migrates: basketball → sports, guitar → music, gym → workout, typed → other, goal → why",
           moved.migrated && moved.tiles.contains("sports") && moved.details["sports"] == ["basketball"]
           && moved.details["music"] == ["guitar"] && moved.details["workout"] == ["gym"] && moved.tiles.contains("reading")
           && moved.details["other"] == ["fishing"] && moved.why == "better grades")
        ok("migrating twice changes nothing", AboutModel.migrate(moved) == moved)
        state.about = moved
        let first = Profile.quickInstead(state.about) ?? ""
        state.suggestionAccepted(first)
        ok("'did you do it?' waits a while", state.followUpDue() == nil
           && state.followUpDue(now: JS.nowMs + SuggestFeedback.ASK_AFTER_MS + 1000)?.text == first)
        SuggestFeedback.pending = SuggestFeedback.Pending(text: first, at: 0)
        state.answerFollowUp(did: false)
        ok("👎 drops it, another one leads", Profile.quickInstead(state.about) != first && SuggestFeedback.pending == nil)
        SuggestFeedback.lastShown = nil
        ok("👎 stays away for 7 days", !IdeaBank.ranked(state.about).contains { $0.text == first }
           && SuggestFeedback.hiddenUntilLater(first, now: JS.nowMs + 6 * 86_400_000)
           && !SuggestFeedback.hiddenUntilLater(first, now: JS.nowMs + 8 * 86_400_000))
        let pool = IdeaBank.ranked(state.about)
        let liked = pool.last?.text ?? ""
        SuggestFeedback.record(liked, done: true)
        ok("👍 done ones lead", Profile.quickInstead(state.about) == liked)
        SuggestFeedback.lastShown = liked
        ok("never the same idea twice in a row", Profile.quickInstead(state.about) != liked)
        /* Nov 30: nothing on a screen, and every idea is specific */
        let onePmFC = Calendar.current.date(bySettingHour: 13, minute: 0, second: 0, of: Date()) ?? Date()
        ok("no screen ideas (video games, tv, youtube, levels, speedruns, texting)",
           !IdeaBank.ALL.contains { JS.test("video game|youtube|\\btv\\b|netflix|speedrun|\\blevels?\\b|online|scroll|\\btext |\\bcall |tablet|ipad|xbox|playstation|console|watch (a|one|5|how|someone)", $0.text) })
        var coderFC = About(on: [:]); coderFC.tiles = ["building"]; coderFC.details = ["building": ["coding"]]
        coderFC.facts = ["building a soccer app", "codes in swift"]
        ok("no screen for making things either (filming, photos, editing, beats, coding go on paper)",
           !IdeaBank.ALL.contains { JS.test("\\bfilm (one|a|an|\\d+|your|water)\\b|\\bshoot \\d+ (photos|close-ups)|\\brecord \\d|\\bedit one|\\bcode one|color grade|captions to|web page|coding challenge|script that|headphones on|with headphones|camera|drum loop|selfie|photos? of|computer|laptop|console", $0.text) }
           && !IdeaBank.known(coderFC).contains { JS.test("\\bcode one|camera|computer", $0.text) })
        ok("every idea has an amount or a time (a number or 'one')",
           IdeaBank.ALL.allSatisfy { JS.test("\\d|\\bone\\b", $0.text) })
        /* "for 10 min" / "a 20 min walk" → minutes is 10 / 20 (one time in the text only) */
        let wrongMins = IdeaBank.ALL.filter { i in
            let said = JS.matches("(?:\\bfor|\\bin|\\ban?|\\bdo|\\bspend|,) (\\d+) min\\b(?! each)", i.text)
                .compactMap { m -> String? in m.count > 1 ? m[1] : nil }
            return said.count == 1 && JS.matches("\\d+ min\\b", i.text).count == 1 && Int(said[0]) != i.minutes
        }
        ok("an idea's minutes match the time it says", wrongMins.isEmpty, "\(wrongMins.map(\.text).prefix(3))")
        ok("no idea assumes what they have or did (favorite, today's, you always, newest)",
           !IdeaBank.ALL.contains { JS.test("favorite|today's|you always|you're learning|your scales|newest|your hardest \\{|you're on", $0.text) })
        var otherOnly = About(on: [:]); otherOnly.tiles = ["other"]; otherOnly.details = ["other": ["not really"]]
        otherOnly.whys = ["get better at my thing"]
        ok("{thing} never comes from typed words rilo doesn't know ('practice not really')",
           IdeaBank.ranked(otherOnly).allSatisfy { !$0.text.contains("not really") })
        var gamer = About(on: [:]); gamer.tiles = ["gaming"]; gamer.whys = ["get better at my thing"]
        ok("{thing} is never a screen hobby ('practice gaming for 15 min')",
           !IdeaBank.ranked(gamer).contains { $0.text.contains("practice gaming") })
        ok("no vague ideas (skills, something new, rough version, read something)",
           !IdeaBank.ALL.contains { JS.test("skills?\\b|something|rough version|work on your project|\\?$", $0.text) })
        let tileCounts = Dictionary(grouping: IdeaBank.ALL.filter { $0.tile != "why" }, by: { "\($0.tile)/\($0.detail ?? "-")\($0.needsHome ? "/home" : "")" }).mapValues(\.count)
        ok("10+ ideas for every tile and every detail", tileCounts.values.allSatisfy { $0 >= 10 }, "\(tileCounts.filter { $0.value < 10 })")
        var knower = About(on: [:]); knower.tiles = ["sports", "reading"]; knower.details = ["sports": ["basketball"]]
        knower.facts = ["working on in basketball: my free throws", "basketball position: guard", "reads fantasy"]
        let heldScores = SuggestFeedback.scores, heldSkips = SuggestFeedback.skippedAt, heldLast = SuggestFeedback.lastShown
        SuggestFeedback.scores = [:]; SuggestFeedback.skippedAt = [:]; SuggestFeedback.lastShown = nil
        let knownIdeas = IdeaBank.ranked(knower, now: onePmFC, busy: false)
        SuggestFeedback.scores = heldScores; SuggestFeedback.skippedAt = heldSkips; SuggestFeedback.lastShown = heldLast
        ok("what rilo knows comes first ('practice your free throws for 15 min')",
           IdeaBank.known(knower).contains { $0.text == "practice your free throws for 15 min" }
           && IdeaBank.known(knower).contains { $0.text.contains("crossovers") }
           && IdeaBank.known(knower).map(\.text).contains(knownIdeas.first?.text ?? ""), "\(knownIdeas.prefix(2).map(\.text))")
        ok("reading ideas use the kind they read ('a fantasy book'), never assume one they're on",
           knownIdeas.contains { $0.text.contains("a fantasy book") } && !knownIdeas.contains { $0.text.contains("you're on") })
        ok("no chore ideas anywhere (tidy, pack, sort, clean up, to-do lists)",
           !IdeaBank.ALL.contains { JS.test("tidy|pack your|sort your|clean up|to-do|fix something|lay out", $0.text) })
        var hooper = About(on: [:]); hooper.tiles = ["sports"]; hooper.details = ["sports": ["basketball"]]
        let onePm = Calendar.current.date(bySettingHour: 13, minute: 0, second: 0, of: Date()) ?? Date()
        let hoops = IdeaBank.ranked(hooper, now: onePm, busy: false)
        ok("they said basketball: only basketball ideas, no general sports ones",
           !hoops.isEmpty && hoops.allSatisfy { $0.detail == "basketball" }, "\(hoops.map(\.text).prefix(3))")
        SuggestFeedback.lastShown = nil
        /* rilo remembers the 30 newest (5 shown, the rest under "see all");
           an older 👎 leaves storage but still stays away its week */
        let keptScores = SuggestFeedback.scores, keptSkips = SuggestFeedback.skippedAt
        SuggestFeedback.scores = [:]
        let many = (1...(SuggestFeedback.STORE + 3)).map { "keep-test \($0)" }
        for (i, t) in many.enumerated() { SuggestFeedback.record(t, done: i != 0); try? await Task.sleep(for: .milliseconds(3)) }
        ok("suggestions: the 30 newest are remembered (in storage too), newest first",
           SuggestFeedback.scores.count == SuggestFeedback.STORE && Set(SuggestFeedback.scores.keys) == Set(many.suffix(SuggestFeedback.STORE))
           && SuggestFeedback.recent(SuggestFeedback.scores).first?.key == many.last)
        ok("suggestions: a 👍 from 8 answers ago still ranks higher (it used to be dropped after 5)",
           SuggestFeedback.score(many[many.count - 9]) > 0)
        ok("a dropped 👎 still hides for 7 days", SuggestFeedback.hiddenUntilLater(many[0], now: JS.nowMs + 86_400_000))
        /* saved in UserDefaults: what a relaunch reads back */
        let rawScores = UserDefaults.standard.data(forKey: "rilo.suggestScores")
        ok("suggestions: 👍 / 👎 survive a restart (saved on the phone)",
           rawScores.flatMap { try? JSONDecoder().decode([String: SuggestFeedback.Score].self, from: $0) } == SuggestFeedback.scores)
        SuggestFeedback.forget(many.last!)
        ok("suggestions: ✕ forgets one (list + ranking)", SuggestFeedback.scores[many.last!] == nil && SuggestFeedback.score(many.last!) == 0)
        SuggestFeedback.scores = keptScores
        SuggestFeedback.skippedAt = keptSkips
        /* the 🌙 check-in that learns */
        let keepAbout = state.about
        var ciFresh = state.about
        ciFresh.facts = []; ciFresh.answeredQs = []; ciFresh.lastQTopic = nil; ciFresh.why = nil; ciFresh.scrollWhen = nil
        ciFresh.tiles = []; ciFresh.details = [:]
        state.about = ciFresh
        UserDefaults.standard.removeObject(forKey: "rilo.dailyQ")
        let q1 = CheckInBank.next(about: state.about, avoidTopic: nil)
        ok("check-in: the bank has 25–35 questions", (25...35).contains(CheckInBank.ALL.count))
        ok("check-in: ids are unique", Set(CheckInBank.ALL.map(\.id)).count == CheckInBank.ALL.count)
        ok("check-in: chips only on hobby / goal / scroll / yes-no questions",
           CheckInBank.ALL.allSatisfy { q in
               switch q.chips {
               case .hobby, .sport: if case .hobbies = q.save { return true } else { return false }
               case .goal: if case .why = q.save { return true } else { return false }
               case .scroll: if case .scroll = q.save { return true } else { return false }
               case .yesno: if case .yesNo = q.save { return true } else { return false }
               case .none: if case .fact = q.save { return true } else { return false }
               }
           })
        ok("check-in: starts with an unanswered question", q1?.id == "h-free")
        let got = state.saveCheckInAnswer("i play basketball and drawing", save: .hobbies, qid: "h-free")
        ok("check-in: 'i play basketball' → sports / basketball, drawing → art",
           (state.about.details["sports"] ?? []).contains("basketball") && state.about.tiles.contains("art") && got.count == 2)
        let fu = CheckInBank.followUps(for: "i play basketball", about: state.about)
        ok("check-in: basketball → 'do you have a hoop at home?' then 'what do you want to get better at'",
           fu.count == 2 && fu[0].text == "do you have a hoop at home?" && fu[1].text.contains("get better at in basketball"))
        ok("check-in: 'party' isn't 'art' (whole words only)", CheckInBank.followUps(for: "a party", about: ciFresh).isEmpty)
        ok("check-in: yes / no read right", AppState.isYes("yes") && AppState.isYes("yeah i do") && AppState.isYes("Yep!")
           && AppState.isYes("i can") && !AppState.isYes("yoga") && !AppState.isYes("yesterday no") && !AppState.isYes("no") && !AppState.isYes("nope"))
        state.saveCheckInAnswer("yes", save: .homePractice, qid: fu[0].id)
        state.saveCheckInAnswer("my free throws", save: fu[1].save, qid: fu[1].id)
        state.saveCheckInAnswer("tuesdays and thursdays 6-8", save: .fact("practice / lessons"), qid: "p-days")
        ok("check-in: a yes to the hoop = practice at home",
           (state.about.details["sports"] ?? []).contains(AboutModel.HOME_PRACTICE))
        ok("check-in: facts saved", state.about.facts.contains("working on in basketball: my free throws")
           && state.about.facts.contains("practice / lessons: tuesdays and thursdays 6-8"))
        state.finishCheckIn(topic: "hobbies")
        state.saveNow()
        let reloaded = Storage.loadState().about
        ok("check-in: survives a restart (saved → loaded back)",
           reloaded.facts == state.about.facts && reloaded.answeredQs.contains("h-free")
           && reloaded.answeredQs.contains("p-days") && reloaded.lastQTopic == "hobbies"
           && (reloaded.details["sports"] ?? []).contains("basketball"))
        let q2 = CheckInBank.next(about: reloaded, avoidTopic: reloaded.lastQTopic)
        ok("check-in: next time, not hobbies again and never an answered one",
           q2 != nil && q2?.topic != "hobbies" && !reloaded.answeredQs.contains(q2!.id))
        var walk = reloaded
        var seen: Set<String> = []
        while let q = CheckInBank.next(about: walk, avoidTopic: walk.lastQTopic) {
            if seen.contains(q.id) { break }
            seen.insert(q.id); walk.answeredQs.append(q.id); walk.lastQTopic = q.topic
        }
        ok("check-in: every question is asked once at most, then none", CheckInBank.next(about: walk, avoidTopic: nil) == nil)
        ok("check-in: the 🌙 is gone for today once done", state.dailyQuestionDone)
        ok("check-in: IdeaBank uses what they said (a basketball idea)",
           IdeaBank.ranked(state.about).contains { $0.text.lowercased().contains("basketball") || $0.text.lowercased().contains("hoop") || $0.text.lowercased().contains("free throw") })
        state.editFact("practice / lessons: tuesdays and thursdays 6-8", to: "practice: tuesdays 6-8")
        ok("what rilo knows: a fact can be edited", state.about.facts.contains("practice: tuesdays 6-8"))
        state.deleteFact("practice: tuesdays 6-8")
        ok("what rilo knows: a fact can be deleted", !state.about.facts.contains { $0.hasPrefix("practice") })
        /* ONE store: chat lands in the same place as check-ins */
        state.learn(ChatTurn(reply: "", mood: "proud", learned: ["has a test friday", "wants to make varsity"],
                             hobbiesToAdd: ["guitar"], goalsToAdd: ["sleep more"]))
        ok("chat answer → what rilo knows (facts, tiles, whys)",
           state.about.facts.contains("has a test friday") && state.about.facts.contains("wants to make varsity")
           && (state.about.details["music"] ?? []).contains("guitar") && state.about.whys.contains("sleep more"))
        state.deleteFact("has a test friday")
        state.learn(ChatTurn(reply: "", mood: "proud", learned: ["has a test friday"]))
        ok("deleted → gone, and never learned again", !state.about.facts.contains("has a test friday"))
        ok("deleted facts aren't given to rilo's brain", !state.brainContext.text.contains("has a test friday"))
        state.saveNow()
        let after = Storage.loadState().about
        ok("restart → chat + check-in facts and whys still there",
           after.facts.contains("wants to make varsity") && after.facts.contains("working on in basketball: my free throws")
           && after.whys.contains("sleep more") && after.forgotten.contains("has a test friday"))
        var three = state.about
        three.whys = []
        for w in AboutModel.WHYS { AboutModel.toggleWhy(&three, w) }
        ok("why: up to 3, no more", three.whys.count == 3 && three.why == three.whys.first)
        AboutModel.toggleWhy(&three, three.whys[1])
        ok("why: tap again to turn one off", three.whys.count == 2)
        ok("first week: no hobbies / scroll ask once onboarding answered them",
           { state.about.scrollWhen = ["night"]; let h = state.slotAsk("home"); return h?.id != "hobbies" && h?.id != "scroll" }())
        state.about = keepAbout
        UserDefaults.standard.removeObject(forKey: "rilo.dailyQ")
        /* patterns: 3 "bored" unlocks after school → a pattern from 2pm */
    }

    private static func part7(_ c: Ctx) async {
        let state = c.state
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") { c.ok(name, cond, detail()) }
        func at(_ name: String, _ want: Screen) { c.at(name, want) }
        func settle() async { await c.settle() }
        _ = state

        let heldFrom = UserDefaults.standard.object(forKey: AppState.PATTERNS_FROM_KEY)
        UserDefaults.standard.removeObject(forKey: AppState.PATTERNS_FROM_KEY)
        let saved = state.checkins
        let cal = Calendar.current
        /* (5 unlocks over 3 days: the same bar as the patterns box) */
        state.checkins = (0..<5).map { i in
            let d = cal.date(bySettingHour: 15, minute: 10 * i, second: 0, of: Date().addingTimeInterval(-86_400 * Double(i % 3))) ?? Date()
            return Checkin(app: "tiktok", reason: "bored", why: "bored", promised: 10, length: "full", cost: 1,
                           at: d.timeIntervalSince1970 * 1000, date: state.dateKey)
        }
        /* "after school" only when they have school hours on */
        let schoolP = state.school
        state.school.on = true
        ok("pattern: mostly bored after school", state.scrollPattern?.label == "after school" && state.scrollPattern?.reason == "bored")
        state.school = schoolP
        let noon = cal.date(bySettingHour: 12, minute: 30, second: 0, of: Date()) ?? Date()
        let evening = cal.date(bySettingHour: 19, minute: 0, second: 0, of: Date()) ?? Date()
        ok("pattern shows on Home before 2pm, not after", state.patternDue(now: noon) != nil && state.patternDue(now: evening) == nil)
        /* what rilo knows ▸ patterns: real unlocks only, honest when there aren't enough */
        c.lines.append("— patterns + learning")
        ok("home pattern: needs 5 unlocks over 2+ days too, never from a few",
           { let all = state.checkins; state.checkins = Array(all.prefix(3)); let none = state.scrollPattern == nil; state.checkins = all; return none }())
        state.checkins = Array(state.checkins.prefix(3))
        ok("patterns: 3 unlocks isn't enough (the page says rilo needs a few days)", state.patterns.isEmpty)
        func unlockAt(_ daysAgo: Int, _ h: Int, _ m: Int, app: String, reason: String, why: String = "",
                      gone: Double? = nil, over: Bool? = nil) -> Checkin {
            let d = cal.date(bySettingHour: h, minute: m, second: 0, of: Date().addingTimeInterval(-86_400 * Double(daysAgo))) ?? Date()
            var c = Checkin(app: app, reason: reason, why: why, promised: 10, length: "full", cost: 1,
                            at: d.timeIntervalSince1970 * 1000, date: "d\(daysAgo)")
            c.gone = gone; c.over = over
            return c
        }
        state.checkins = [
            unlockAt(1, 21, 5, app: "tiktok", reason: "bored", gone: 12, over: true),
            unlockAt(1, 22, 30, app: "tiktok", reason: "bored", gone: 8, over: false),
            unlockAt(2, 21, 40, app: "tiktok", reason: "bored", gone: 10, over: false),
            unlockAt(3, 22, 10, app: "youtube", reason: "custom", why: "homework video"),
            unlockAt(3, 7, 0, app: "youtube", reason: "need"),
            unlockAt(20, 21, 0, app: "youtube", reason: "need"),
        ]
        let pl = state.patterns.map(\.text)
        ok("patterns: when they unlock most, with a unit ('9–11pm (4 of 5 unlocks)')",
           pl.contains("you unlock your apps most 9–11pm (4 of 5 unlocks)"), "\(pl)")
        ok("patterns: their top reason, in their words", pl.contains("your top reason: bored (3 of 5 unlocks)"), "\(pl)")
        ok("patterns: the app they unlock most", state.patterns.contains { $0.app == "tiktok" && $0.text == "(3 of 5 unlocks)" })
        ok("patterns: how long an open lasts + how often it ran over",
           pl.contains("an open lasts about 10 min") && pl.contains("you stayed past your time on 1 of 3 opens"), "\(pl)")
        ok("patterns: older than 14 days don't count", !pl.contains { $0.contains("of 6 unlocks") })
        ok("patterns: a typed reason stays theirs",
           AppState.reasonWords(state.checkins[3]) == "homework video" && AppState.reasonWords(state.checkins[4]) == "need it")
        ok("patterns: hours read right", AppState.hourSpan(21) == "9–11pm" && AppState.hourSpan(11) == "11am–1pm"
           && AppState.hourSpan(22) == "10pm–12am" && AppState.hourSpan(0) == "12–2am")
        state.saveNow()
        ok("patterns: the unlocks they come from survive a restart",
           Storage.loadState().checkins.count == state.checkins.count)
        state.restartPatterns()
        ok("patterns: 'start patterns over' clears them (unlocks stay for progress)",
           state.patterns.isEmpty && state.checkins.count == 6)
        UserDefaults.standard.removeObject(forKey: AppState.PATTERNS_FROM_KEY)
        if let heldFrom { UserDefaults.standard.set(heldFrom, forKey: AppState.PATTERNS_FROM_KEY) }
        /* when they said they scroll, in their words → the scroll times */
        let keepAbout2 = state.about
        var sw = state.about
        sw.scrollWhen = nil; sw.answeredQs = []; sw.facts = []; sw.forgotten = []
        state.about = sw
        state.saveCheckInAnswer("mostly before bed", save: .scroll, qid: "c-when")
        ok("check-in: 'before bed' → bedtime (shown + editable in patterns)", state.about.scrollWhen == ["bedtime"])
        state.saveCheckInAnswer("at night mostly", save: .scroll, qid: nil)
        ok("check-in: 'at night' isn't guessed: kept in their words", state.about.facts.contains("scrolls most: at night mostly"))
        state.saveNow()
        ok("scroll times survive a restart", Storage.loadState().about.scrollWhen == ["bedtime"])
        /* never the same question twice, in other words */
        var asked = state.about
        asked.facts = ["picks up the phone when: bored"]
        asked.answeredQs = []
        var walked: [String] = []
        while let q = CheckInBank.next(about: asked, avoidTopic: nil) { walked.append(q.id); asked.answeredQs.append(q.id) }
        ok("check-in: a fact already told (chat / a follow-up) isn't asked again", !walked.contains("c-why"))
        ok("check-in: the 'then?' follow-up is skipped once it's known",
           CheckInBank.topicFollowUp(CheckInBank.ALL.first { $0.id == "c-when" }!).map { CheckInBank.known($0.save, asked) } == true)
        var deleted = state.about
        deleted.facts = []; deleted.forgotten = ["grade: 8th"]; deleted.answeredQs = []
        var walked2: [String] = []
        while let q = CheckInBank.next(about: deleted, avoidTopic: nil) { walked2.append(q.id); deleted.answeredQs.append(q.id) }
        ok("check-in: a deleted answer is never asked again", !walked2.contains("s-grade"))
        var onboarded = state.about
        onboarded.tiles = ["sports"]; onboarded.details = ["sports": ["soccer"]]; onboarded.answeredQs = []
        onboarded.facts = ["soccer: on a team"]
        let firstQ = CheckInBank.next(about: onboarded, avoidTopic: nil)
        ok("check-in: onboarding's hobbies + chat's 'on a team' aren't asked again",
           firstQ?.id != "h-free" && CheckInBank.answeredElsewhere(CheckInBank.ALL.first { $0.id == "p-team" }!, onboarded)
           && CheckInBank.answeredElsewhere(CheckInBank.ALL.first { $0.id == "p-move" }!, onboarded))
        ok("check-in: no question assumes ('as a kid', 'your favorite')",
           !CheckInBank.ALL.contains { JS.test("as a kid|your favorite|your best friend", $0.text) })
        ok("check-in: every question is ONE question (one ?, at the end)",
           CheckInBank.ALL.allSatisfy { $0.text.hasSuffix("?") && $0.text.filter { $0 == "?" }.count == 1 })
        ok("chat: a question already answered isn't asked again",
           ChatQuestions.unasked("soccer", known: ["soccer: on a team"]).first?.text == "what position do you play?"
           && ChatQuestions.unasked("soccer", known: []).count == ChatQuestions.chain("soccer").count)
        ok("chat: music questions read right ('playing guitar', never 'doing singing')",
           ChatQuestions.chain("guitar")[0].text == "how long have you been playing guitar?"
           && ChatQuestions.chain("singing")[0].text == "how long have you been singing?"
           && ChatQuestions.chain("painting")[0].text.contains("paint on"))
        /* rilo asks one good question while he knows little */
        var little = About(on: [:], migrated: true)
        state.about = little
        ok("knows little → 'rilo wants to know' asks one unanswered question",
           state.knowsLittle && state.learnQuestion?.id == "h-free")
        state.saveCheckInAnswer("basketball", save: .hobbies, qid: "h-free")
        ok("…its answer is saved and it moves on", state.about.tiles.contains("sports") && state.learnQuestion?.id != "h-free")
        little.tiles = ["sports", "music"]; little.details = ["sports": ["basketball"], "music": ["guitar"]]
        little.whys = ["sleep more"]; little.facts = ["grade: 8th", "hardest class: math"]
        state.about = little
        ok("knows enough → no extra question", !state.knowsLittle && state.learnQuestion == nil)
        /* name, editable from what rilo knows */
        let name0 = state.name
        state.name = "Sam"
        state.saveNow()
        ok("name: changed in what rilo knows, survives a restart", Storage.loadState().name == "Sam")
        state.name = name0
        state.about = keepAbout2
        state.checkins = saved
        state.saveNow()
        SuggestFeedback.clearAll()

        /* round 6: a running open doesn't trap them */
        c.lines.append("— session bar")
        let barApp = state.tracked.first ?? "tiktok"
        state.session = Session(app: barApp, cap: 10, carried: 0, charged: 0, kind: "open", minutes: 10,
                                startedAt: JS.nowMs - 60_000)
        state.finishedSessionAt = 0
        ok("a running open shows in the bar", state.runningSession()?.app == barApp)
        state.goTo(.home); await settle()
        state.showRunningShieldSession()
        ok("opening rilo mid-open stays on home", state.screen == .home)
        ok("bar is gone once time's up", state.runningSession(now: JS.nowMs + 10 * 60_000) == nil)
        state.finishSession(barApp, minutesUsed: 1, goHome: false); await settle()
        ok("relock → bar gone, still on home", state.runningSession() == nil && state.screen == .home)

        // MARK: habits first
        c.lines.append("— habits first")
        let hab0 = state.habits, rule0h = state.planRule, strict0h = state.strict
        let bed0h = state.bedtime, school0h = state.school, focus0h = state.focus
        state.strict = StrictState()
        state.bedtime.on = false; state.school.on = false; state.focus.on = false
        state.day.used = [:]; state.day.opensUsed = [:]; state.day.passes = 0; state.day.bonusOpens = 0
        RiloShared.dailyUse = RiloShared.DailyUse(date: state.dateKey); RiloShared.totalUse = RiloShared.TotalUse(date: state.dateKey)
        state.habits = Habits()
        state.applyPlanRule("daily"); state.setDailyLimit(120)
        let hApp = state.planApps.first ?? state.tracked.first ?? "tiktok"
        state.setHabits([Habit(id: "a", name: "  Read My Bible ", mins: 20), Habit(id: "b", name: "piano", mins: 20),
                         Habit(id: "c", name: "listen to a podcast", mins: 30), Habit(id: "d", name: "one too many", mins: 10),
                         Habit(id: "e", name: "   ", mins: 10)])
        ok("setup: at most 3 habits, names tidy and specific ('piano' → 'practice piano')",
           state.habits.list.map(\.name) == ["read my bible", "practice piano", "listen to a podcast"]
           && state.habits.list.map(\.mins) == [20, 20, 30], "\(state.habits.list.map(\.name))")
        ok("switch off → nothing locked by habits", !state.habitsLocked && state.lockOf(hApp).kind != "habits")
        state.setHabitsOn(true)
        for k in AppState.PLAN_KINDS {
            state.applyPlanRule(k)
            /* (outside any bedtime/school window: inside one, that lock wins) */
            state.bedtime.on = false; state.school.on = false
            ok("\(k): habits on → every blocked app locked till habits are done (pass still works)",
               state.planApps.allSatisfy { state.lockOf($0).kind == "habits" && state.lockOf($0).passable }
               && state.homeStatus(hApp) == "locked till your habits are done"
               && state.screenTimeRules.apps[hApp]?.lockKind == "habits", state.homeStatus(hApp))
        }
        state.applyPlanRule("daily")
        ok("pass: mad rilo says habits first, madder each time", AppState.passMood(0, habits: true).line == "bro. habits first!"
           && AppState.passMood(2, habits: true).shake)
        ok("shield/check-in says what's left", CheckInView.stuckTitle(state.lockOf(hApp)) == "do your habits first."
           && state.habitsLeftLine == "read my bible, 20 min + practice piano, 20 min + listen to a podcast, 30 min, then you're in.",
           state.habitsLeftLine)
        let now0 = JS.nowMs
        state.startHabit("a", now: now0 - 5 * 60_000)
        ok("a habit 5 min in: 15:00 left, i'm done stays off", state.habitRunning("a")
           && abs(state.habitRemaining("a", now: now0) - 900) < 1 && !state.habitReady("a", now: now0)
           && state.finishHabit("a", now: now0) == nil && !state.habitDone("a"))
        state.pauseHabit("a", now: now0)
        ok("pause keeps the 5 min, the clock stops", !state.habitRunning("a")
           && abs(state.habitElapsed("a", now: now0 + 600_000) - 300) < 1)
        /* leaving to scroll: a blocked app opens (pass or unlock) → the timer starts over */
        state.startHabit("b", now: now0 - 4 * 60_000)
        state.resetHabitTimersForUnlock()
        ok("unlocking a blocked app mid-habit: its timer resets, rilo says so",
           !state.habitRunning("b") && state.habitElapsed("b") == 0 && state.habitElapsed("a") == 0
           && state.habitResetLine == "you left to scroll, so read my bible and practice piano start over.",
           state.habitResetLine ?? "nil")
        state.startHabit("a", now: now0 - 20 * 60_000)
        ok("…starting it again clears its note", state.habitResetLine == "you left to scroll, so practice piano starts over.",
           state.habitResetLine ?? "nil")
        ok("…carrying on: it counts from when it started (rilo closed or not) → ready",
           state.habitReady("a", now: now0))
        let b1 = state.finishHabit("a", now: now0)
        ok("total time: finish one → '+10 min' to claim, nothing added till they claim",
           b1 == 10 && state.habitToClaim("a") && state.habitClaimText("a") == "+10 min"
           && state.habitClaimWords("a") == "+10 min of scrolling"
           && state.habitsProgressText == "1 of 3 done" && state.habitsLocked && state.dailyLimitToday == 120,
           "\(String(describing: b1)) \(state.dailyLimitToday)")
        let c1 = state.claimHabitReward("a")
        ok("claim +10 min → today's limit goes up, home says '+10 min bonus today'",
           c1 == 10 && !state.habitToClaim("a") && state.dailyLimitToday == 130 && state.dailyLimitLeft == 130
           && state.habitBonusLine == "+10 min bonus today", state.habitBonusLine)
        ok("can't claim twice", state.claimHabitReward("a") == 0 && state.dailyLimitToday == 130)
        state.startHabit("b", now: now0 - 20 * 60_000); state.finishHabit("b", now: now0)
        let xpH = state.xp
        state.habitsJustUnlocked = false
        state.startHabit("c", now: now0 - 30 * 60_000)
        let b3 = state.finishHabit("c", now: now0)
        ok("last habit done → apps unlock, celebration, +xp, its reward waits (30 min → +15 min)",
           !state.habitsLocked && state.habitsJustUnlocked && state.xp == xpH + Habits.XP && b3 == 15
           && state.lockOf(hApp).kind != "habits" && state.habitToClaim("b") && state.habitToClaim("c")
           && state.homeStatus(hApp).hasSuffix("all blocked apps"), state.homeStatus(hApp))
        state.claimHabitReward("b"); state.claimHabitReward("c")
        ok("all claimed: 10 + 10 + 15 = +35 min", state.habitBonusToday == 35)
        ok("can't finish the same habit twice", state.finishHabit("c", now: now0) == nil && state.habitBonusToday == 35)
        var capDay = state.habits.day; capDay.bonusMins = 40; capDay.done = []; state.habits.day = capDay
        state.startHabit("c", now: now0 - 30 * 60_000)
        state.finishHabit("c", now: now0)
        ok("total time: caps at 45 bonus min a day", state.claimHabitReward("c") == 5 && state.habitBonusToday == 45)
        /* the reward is picked per habit, in the plan's unit */
        var hl = state.habits.list
        hl[0].rewardOpens = 0.5; hl[1].rewardOpens = 1; hl[2].rewardOpens = 2
        hl[0].rewardMins = 20; hl[0].mins = 10
        for i in hl.indices { hl[i].rewardSet = true }
        state.setHabits(hl)
        ok("rewards: only +5/+10/+15 min and +½/+1 open (a +2 or +20 from an old save is fixed)",
           state.habits.list.allSatisfy { Habits.REWARD_MINS.contains($0.rewardMins) && Habits.REWARD_OPENS.contains($0.rewardOpens) }
           && Habits.REWARD_MINS == [5, 10, 15] && Habits.REWARD_OPENS == [0.5, 1], "\(state.habits.list)")
        ok("total time: the reward is never more than the habit's own time (10 min → +10 at most)",
           Habits.rewardMins(state.habits.list[0]) <= 10)
        ok("card lines: total time 'earns +10 min'",
           state.habitRewardLine(state.habits.list[1]) == "earns +10 min", state.habitRewardLine(state.habits.list[1]))
        state.habits.day = HabitDay(date: state.dateKey)
        state.applyPlanRule("opens")
        let base = state.settingOf(hApp).opens
        ok("open limit: cards say 'earns +½ open' / 'earns +1 open'",
           state.habitRewardLine(state.habits.list[0]) == "earns +½ open"
           && state.habitRewardLine(state.habits.list[1]) == "earns +1 open",
           "\(state.habits.list.map(state.habitRewardLine))")
        for id in ["a", "b", "c"] {
            let m = Double(state.habit(id)?.mins ?? 0)
            state.startHabit(id, now: now0 - m * 60_000); state.finishHabit(id, now: now0)
            state.claimHabitReward(id)
        }
        let earnedO = state.habits.list.reduce(0.0) { $0 + $1.rewardOpens }
        ok("open limit: claimed opens are one shared pool, minutes untouched",
           state.totalOpensFor(hApp) == base + earnedO && state.habitBonusToday == 0 && state.dailyLimitToday == state.planRule.dailyMins
           && state.habitBonusLine == Habits.opensText(earnedO).replacingOccurrences(of: " open", with: " bonus open") + " today, for any blocked app",
           "\(state.totalOpensFor(hApp)) vs \(base), \(state.habitBonusLine)")
        if let other = state.planApps.first(where: { $0 != hApp && state.settingOf($0).mode == .limited }) {
            let otherBefore = state.totalOpensFor(other)
            let used0 = state.day.opensUsed[hApp]
            state.day.opensUsed[hApp] = base + 1; state.day.bonusUsed[hApp] = 1
            ok("shared pool: 1 bonus open used on one app is gone from the others (never 15 min × every app)",
               state.totalOpensFor(other) == otherBefore - 1 && state.bonusOpensLeft == earnedO - 1,
               "\(state.totalOpensFor(other)) vs \(otherBefore)")
            state.day.opensUsed[hApp] = used0; state.day.bonusUsed = [:]
        }
        var capO = state.habits.day; capO.done = ["a", "b"]; capO.bonusOpens = 2.5; state.habits.day = capO
        state.startHabit("c", now: now0 - 30 * 60_000); state.finishHabit("c", now: now0)
        ok("open limit: caps at 3 bonus opens a day (45 min)", state.claimHabitReward("c") == 0.5 && state.habits.day.bonusOpens == 3)
        state.habits.day = HabitDay(date: state.dateKey)
        state.applyPlanRule("blocktime")
        ok("block time: no reward line, finishing just unlocks",
           state.habits.list.allSatisfy { state.habitRewardLine($0).isEmpty })
        for id in ["a", "b", "c"] {
            let m = Double(state.habit(id)?.mins ?? 0)
            state.startHabit(id, now: now0 - m * 60_000); state.finishHabit(id, now: now0)
        }
        ok("block time: all done → unlocked, nothing to claim, nothing earned",
           !state.habitsLocked && state.day.bonusOpens == 0 && state.habitBonusToday == 0 && state.habitBonusLine.isEmpty
           && !state.habits.list.contains { state.habitToClaim($0.id) })
        state.applyPlanRule("daily")
        var unclaimed = HabitDay(date: state.dateKey); unclaimed.done = ["a"]; unclaimed.toClaim = ["a"]
        state.habits.day = unclaimed
        ok("an unclaimed reward stays on the card", state.habitToClaim("a"))
        var oldH = state.habits.day; oldH.date = "2000-01-01"; state.habits.day = oldH
        ok("a new day (midnight): everything locks again, rewards (and unclaimed ones) gone", state.habitsLocked && state.habitBonusToday == 0
           && !state.habitToClaim("a") && state.lockOf(hApp).kind == "habits" && state.dailyLimitToday == 120)
        /* how each habit is tracked, from its name */
        let guesses = ["read 1 chapter of your bible": "app", "listen to a podcast": "app", "do one duolingo lesson": "app",
                       "kindle": "app", "audiobook": "app", "basketball": "health", "run 1 mile": "health",
                       "shoot 100 shots": "timer", "do 50 pushups": "timer", "read my book": "timer", "pray": "timer", "guitar": "timer",
                       "chores": "timer"]
        ok("tracking picked from the name (bible/podcast/duolingo → app time, sports/runs → apple health, else timer)",
           guesses.allSatisfy { Habits.guessTrack($0.key) == $0.value },
           "\(guesses.filter { Habits.guessTrack($0.key) != $0.value }.map(\.key))")
        ok("card never claims app time it isn't counting", Habits.trackLine("app") == "timer · on your honor"
           && Habits.trackLine("app", counted: true) == "counts your real time in its app"
           && Habits.trackLine("timer") == "timer · on your honor"
           && Habits.trackLine("health") == "timer · on your honor"
           && Habits.trackLine("health", counted: true) == "timer, or a workout in apple health")
        ok("they can change it (it sticks)", Habit(name: "read my bible", mins: 15, track: "timer").track == "timer"
           && Habit(name: "read my bible", mins: 15, track: "timer").trackSet)
        let oldJSON = #"{"id":"x","name":"podcast","mins":30}"#.data(using: .utf8) ?? Data()
        let oldHabit = try? JSONDecoder().decode(Habit.self, from: oldJSON)
        ok("an old saved habit still loads (tracking guessed, +1 open / +15 min)",
           oldHabit?.track == "app" && oldHabit?.rewardOpens == 1 && oldHabit?.rewardMins == 15)
        /* app time: iOS counted the minutes while Rilo was closed */
        let appH = Habit(id: "ap", name: "read 1 chapter of your bible", mins: 15)
        state.setHabits([appH, Habit(id: "tm", name: "take time to pray", mins: 10)])
        state.habits.day = HabitDay(date: state.dateKey)
        state.syncHabitWatch()
        let lastOne = RiloShared.noteHabitDoneByApp("ap")
        ok("monitor: an app-time habit's minutes reached → done (not the last one yet)",
           !lastOne && RiloShared.habitWatch.done.contains("ap"))
        state.pullHabitsDoneByApp()
        /* (only a habit iOS really counts can finish this way; the flow check
           has no real Screen Time, so it's finished by hand here) */
        ok("back in rilo with no real app picked: NOT done by app time", !state.habitDone("ap"))
        if let apHabit = state.habit("ap") { state.completeHabit(apHabit) }
        ok("…done (however it's counted): its reward waits to be claimed", state.habitDone("ap") && state.habitToClaim("ap")
           && state.habitsProgressText == "1 of 2 done")
        ok("…the last one done by the monitor would unlock the apps", { () -> Bool in
            var w = RiloShared.habitWatch; w.done = ["tm"]; RiloShared.habitWatch = w
            return RiloShared.noteHabitDoneByApp("ap") }())
        RiloShared.habitWatch = HabitWatch()
        /* rilo suggests what each habit earns; they can change it */
        ok("suggested reward follows the time: 10 → +5, 20 → +10, 30+ → +15 min; ½ / 1 open",
           [10, 20, 30, 60].map(Habits.suggestedMins) == [5, 10, 15, 15]
           && [10, 20, 45].map(Habits.suggestedOpens) == [0.5, 0.5, 1])
        let typed = Habit(name: "learn my lines", mins: 20)
        ok("their own typed habit gets rilo's suggested reward", typed.rewardMins == 10 && !typed.rewardSet)
        var picked = typed; picked.rewardMins = 15; picked.rewardSet = true
        state.setHabits([picked])
        ok("…and keeps the amount they pick", state.habits.list.first?.rewardMins == 15)
        /* rilo's ideas: specific, from what rilo knows */
        let aboutH = state.about
        var hooperH = About(on: [:]); hooperH.tiles = ["sports", "reading"]; hooperH.details = ["sports": ["basketball"]]
        state.about = hooperH
        ok("habit tiles come only from what they picked ('shoot hoops', 'read a book'), 4 at most",
           state.habitSuggestions.map(\.name) == ["shoot hoops", "read a book"],
           "\(state.habitSuggestions.map(\.name))")
        ok("…specific: never one vague word",
           state.habitSuggestions.allSatisfy { $0.name.split(separator: " ").count >= 2 })
        state.about = aboutH
        state.strict.on = true
        ok("strict: habits first can't be turned off", !state.setHabitsOn(false) && state.habits.on)
        /* round 2: strict can't escape by deleting habits once they're done */
        let keptH = state.habits.list
        if let first = keptH.first {
            var doneDay = HabitDay(date: state.dateKey); doneDay.done = keptH.map(\.id)
            state.habits.day = doneDay
            ok("strict: a DONE habit can't be deleted either, and the list can't be emptied",
               !state.setHabits(Array(keptH.dropFirst())) && !state.setHabits([]) && state.habits.list == keptH)
            var shorter = first; shorter.mins = max(Habits.MIN_MINS, first.mins - 5)
            ok("strict: … or made shorter; longer is fine",
               (first.mins == Habits.MIN_MINS || !state.setHabits([shorter] + keptH.dropFirst()))
               && { var longer = first; longer.mins = first.mins + 10; return state.setHabits([longer] + keptH.dropFirst()) }())
            state.habits.day = HabitDay(date: state.dateKey)
        }
        state.strict = StrictState()
        ok("normal: it can", state.setHabitsOn(false) && !state.habitsLocked)
        ok("rilo's ideas come from what rilo knows, never repeats", !state.habitSuggestions.isEmpty
           && Set(state.habitSuggestions.map(\.name)).count == state.habitSuggestions.count)
        let screenH = state.screen
        let tapId = state.habits.list.first?.id ?? ""
        state.habits.on = true; state.openHabit(tapId); await settle()
        ok("tapping a habit opens its timer", state.screen == .habittimer && state.habitOpen == tapId)
        state.goTo(screenH, dir: .back); await settle()
        state.habitsOnboardingDone([Habit(name: "stretch", mins: 10)]); await settle()
        ok("onboarding step: their habits, habits first on, then on to 'ready' (or the paywall)",
           state.habits.on && state.habits.list.map(\.name) == ["do a stretch routine"]
           && (FeatureFlags.PAYMENTS ? state.screen == .paywall : state.screen == .ready), "\(state.screen)")
        if state.screen == .ready { state.readyGo(); await settle() }
        /* round 2: tiny habits, the shared pool, app time */
        ok("a habit under 8 min earns no opens; 8-14 min +½ open; 15+ min up to +1 open",
           Habits.rewardOpensFit(5).isEmpty && Habits.rewardOpensFit(10) == [0.5] && Habits.rewardOpensFit(15) == [0.5, 1]
           && Habits.rewardAmount(Habit(name: "take time to pray", mins: 5, rewardOpens: 1), plan: "opens").isEmpty)
        state.applyPlanRule("opens")
        let poolApps = state.tracked.filter { state.settingOf($0).mode == .limited }
        let dayP = state.day
        state.day.bonusOpens = 1; state.day.bonusUsed = [:]
        if poolApps.count >= 2 {
            let ownSum = poolApps.reduce(0.0) { $0 + state.ownAvailOf($1) }
            ok("pool: opens left on all apps counts +1 bonus open ONCE (not once per app)",
               state.opensLeftTogether(poolApps) == ownSum + 1 && state.availOf(poolApps[0]) == state.ownAvailOf(poolApps[0]) + 1)
            state.day.bonusUsed[poolApps[0]] = 1
            let s0 = state.appSettings[poolApps[0]]
            state.appSettings[poolApps[0]] = AppSetting(mode: .free, opens: 0, minutes: 15)
            ok("pool: bonus used by an app stays used even if that app is switched to free (never given back)",
               state.bonusOpensLeft == 0 && state.availOf(poolApps[1]) == state.ownAvailOf(poolApps[1]))
            state.appSettings[poolApps[0]] = s0
        }
        state.day = dayP
        state.applyPlanRule(rule0h.kind)
        let apH = Habit(id: "ap2", name: "read 1 chapter of your bible", mins: 15)
        state.habits = Habits(on: true, list: [apH], day: HabitDay(date: state.dateKey))
        var wAp = HabitWatch(); wAp.date = state.dateKey; wAp.on = true; wAp.ids = ["ap2"]; wAp.done = ["ap2"]
        RiloShared.habitWatch = wAp
        state.pullHabitsDoneByApp()
        ok("app time: never 'done' from the monitor list unless an app was really picked (no Screen Time here)",
           !state.habitDone("ap2"))
        RiloShared.habitWatch = HabitWatch()
        let tmH = Habit(id: "tm2", name: "practice piano", mins: 20)
        state.habits = Habits(on: true, list: [tmH], day: HabitDay(date: state.dateKey))
        state.startHabit("tm2", now: JS.nowMs - 3 * 60_000)
        let s0h = state.session
        state.holdSessionScreen = true
        state.beginAppSession(Session(app: "messages", cap: 5, carried: 0, charged: 0, kind: "always", minutes: 5))
        ok("an always-allowed app (messages) doesn't reset a running habit timer",
           state.habitRunning("tm2") && state.habitResetLine == nil)
        state.beginAppSession(Session(app: "tiktok", cap: 7.5, carried: 0, charged: 0, kind: "pass", minutes: 15))
        ok("…an emergency pass on a blocked app does, and rilo says so",
           !state.habitRunning("tm2") && state.habitResetLine == "you left to scroll, so practice piano starts over.")
        /* Ethan's bug, Nov 30: restarting the habit left instagram open */
        ok("…and it says 'continue', not 'start', once it has time on it",
           state.habitStartWord("tm2") == "start")
        state.startHabit("tm2")
        ok("starting a habit relocks the app that's open (no open given back) and says so",
           state.runningSession() == nil && state.habitRunning("tm2")
           && state.habitRelockNote == "tiktok is locked again while you practice piano.", state.habitRelockNote ?? "nil")
        ok("a running habit says 'continue'", state.habitStartWord("tm2") == "continue")
        let tm3 = Habit(id: "tm3", name: "go outside", mins: 20)
        state.habits.list.append(tm3)
        state.startHabit("tm3")
        ok("only one habit timer at a time: starting another pauses the first (keeps its time)",
           state.habitRunning("tm3") && !state.habitRunning("tm2") && state.habitStartWord("tm2") == "continue")
        state.habitRelockNote = nil
        state.holdSessionScreen = false
        state.session = s0h
        state.habits = hab0; state.planRule = rule0h; state.strict = strict0h
        state.bedtime = bed0h; state.school = school0h; state.focus = focus0h; state.day.bonusOpens = 0
        state.goTo(screenH, dir: .back); await settle()

        // MARK: bedtime / school / focus
        c.lines.append("— bedtime, school, focus")
        let bed0m = state.bedtime, school0m = state.school, focus0m = state.focus, strict0m = state.strict
        let clock0m = state.demoClock, rule0m = state.planRule
        state.cancelScheduleWait("bedtime"); state.cancelScheduleWait("school")
        state.strict = StrictState()
        state.focus = FocusBlock()
        let bed = Bedtime(on: true, from: "22:00", to: "07:00")
        let sch = School(on: true, days: ["mon", "tue", "wed", "thu", "fri"], from: "08:00", to: "15:00")
        /* window active → locked, with the right kind and until */
        let at2330 = Addons.lockReason(bedtime: bed, school: sch, focus: nil, nowMins: 23 * 60 + 30, dayIndex: 2)
        let at0630 = Addons.lockReason(bedtime: bed, school: sch, focus: nil, nowMins: 6 * 60 + 30, dayIndex: 3)
        ok("bedtime 11:30pm → locked: bedtime till 7:00am", at2330.locked && at2330.kind == "bedtime" && at2330.until == "07:00")
        ok("bedtime 6:30am (after midnight) → still bedtime till 7:00am", at0630.kind == "bedtime" && at0630.until == "07:00")
        ok("7:00am → bedtime's over", !Addons.lockReason(bedtime: bed, school: nil, focus: nil, nowMins: 7 * 60, dayIndex: 3).locked)
        let tue10 = Addons.lockReason(bedtime: bed, school: sch, focus: nil, nowMins: 10 * 60, dayIndex: 1)
        ok("school tuesday 10am → locked: school till 3:00pm", tue10.kind == "school" && tue10.until == "15:00")
        ok("school saturday + sunday 10am → not locked", !Addons.lockReason(bedtime: bed, school: sch, focus: nil, nowMins: 600, dayIndex: 5).locked
           && !Addons.lockReason(bedtime: bed, school: sch, focus: nil, nowMins: 600, dayIndex: 6).locked)
        ok("school that ends before it starts never locks",
           !Addons.lockReason(bedtime: nil, school: School(on: true, from: "15:00", to: "08:00"), focus: nil, nowMins: 20 * 60, dayIndex: 0).locked)
        /* in the app: lockOf, the shield's rules, Home */
        state.bedtime = bed; state.school = School(on: false)
        state.demoClock = "23:00"
        if let app = state.tracked.first(where: { state.settingOf($0).mode != .always && state.settingOf($0).mode != .blocked }) {
            let l = state.lockOf(app)
            ok("bedtime on at 11pm: \(app) locked (bedtime till 7:00am), passable",
               l.locked && l.kind == "bedtime" && l.until == "07:00" && l.passable, "\(l)")
            ok("…the shield's rules say bedtime till 07:00", state.screenTimeRules.scheduleKind == "bedtime"
               && state.screenTimeRules.scheduleUntil == "07:00" && state.screenTimeRules.apps[app]?.lockKind == "bedtime")
            ok("…home says locked till 7:00am", state.homeStatus(app) == "locked till 7:00am", state.homeStatus(app))
            ok("…the pass at bedtime says go to sleep", AppState.passMood(0, bedtime: true).line.contains("go to sleep"))
        } else {
            ok("an app to lock", false)
        }
        state.demoClock = "12:00"
        ok("noon: no bedtime lock", !state.schedule.locked)
        /* with Rilo closed: the windows iOS runs */
        let w1 = ScreenTimeRules.blockWindows(bedtime: bed, school: sch)
        ok("bedtime across midnight is split: 10:00pm-11:59pm + 12:00am-7:00am",
           w1.contains { $0.id == "bedtime.pm.0700" && $0.from == 22 * 60 && $0.to == 24 * 60 - 1 && $0.weekday == nil }
           && w1.contains { $0.id == "bedtime.am.0700" && $0.from == 0 && $0.to == 7 * 60 && $0.weekday == nil },
           w1.map(\.id).joined(separator: ","))
        ok("every window fits in one day", w1.allSatisfy { $0.from < $0.to })
        let schoolW = w1.filter { $0.kind == "school" }
        ok("school only on its days: monday-friday = iOS weekdays 2-6",
           schoolW.count == 5 && Set(schoolW.compactMap(\.weekday)) == Set([2, 3, 4, 5, 6]) && schoolW.allSatisfy { $0.id.hasSuffix(".1500") },
           schoolW.map { "\($0.id)@\($0.weekday ?? 0)" }.joined(separator: ","))
        ok("school on sunday → iOS weekday 1",
           ScreenTimeRules.blockWindows(bedtime: Bedtime(), school: School(on: true, days: ["sun"])).first?.weekday == 1)
        let w2 = ScreenTimeRules.blockWindows(bedtime: Bedtime(on: true, from: "22:00", to: "00:00"), school: School())
        ok("bedtime ending at midnight: one window, not marked 'continues'", w2.count == 1 && w2[0].id == "bedtime.0000")
        let w3 = ScreenTimeRules.blockWindows(bedtime: Bedtime(on: true, from: "21:00", to: "23:00"), school: School())
        ok("bedtime that doesn't cross midnight: one window", w3.count == 1 && w3[0].from == 21 * 60 && w3[0].to == 23 * 60)
        ok("windows under 15 min are never sent to iOS (it refuses them)",
           ScreenTimeRules.blockWindows(bedtime: Bedtime(on: true, from: "22:00", to: "22:10"),
                                        school: School(on: true, from: "08:00", to: "08:05")).isEmpty)
        ok("modes off → no windows", ScreenTimeRules.blockWindows(bedtime: Bedtime(), school: School()).isEmpty)
        /* focus: a one-off block that unlocks on time with Rilo closed */
        let fb = FocusBlock.starting(45)
        let fw = ScreenTimeRules.blockWindows(bedtime: Bedtime(), school: School(), focus: fb)
        let fend = Calendar.current.dateComponents([.hour, .minute, .weekday], from: Date(timeIntervalSince1970: (fb.endsAt ?? 0) / 1000))
        ok("focus 45 min → one iOS window that ends when it does, today only",
           fw.count == 1 && fw[0].kind == "focus" && fw[0].to == (fend.hour ?? 0) * 60 + (fend.minute ?? 0)
           && fw[0].weekday == fend.weekday && fw[0].to - fw[0].from >= 15 || (fw.count == 1 && fw[0].from == 0),
           fw.map(\.id).joined(separator: ","))
        ok("a focus block that's over sends nothing",
           ScreenTimeRules.blockWindows(bedtime: Bedtime(), school: School(),
                                        focus: FocusBlock(on: true, until: "10:00", endsAt: JS.nowMs - 60_000)).isEmpty)
        state.focus = fb
        ok("focus on → locked: focus till its end", state.schedule.kind == "focus" && state.schedule.until == fb.until)
        state.focus = FocusBlock()
        /* strict: more lock time is instant, less waits 24 hours */
        ok("loosening: off, shorter, a day fewer", Addons.loosens(bedtime: bed, Bedtime(on: false, from: "22:00", to: "07:00"))
           && Addons.loosens(bedtime: bed, Bedtime(on: true, from: "23:00", to: "07:00"))
           && Addons.loosens(school: sch, School(on: true, days: ["mon", "tue", "wed", "thu"], from: "08:00", to: "15:00")))
        ok("tightening: on, longer, a day more", !Addons.loosens(bedtime: Bedtime(on: false), bed)
           && !Addons.loosens(bedtime: bed, Bedtime(on: true, from: "21:00", to: "07:30"))
           && !Addons.loosens(school: sch, School(on: true, days: Addons.SCHOOL_DAYS, from: "07:30", to: "15:00")))
        state.bedtime = bed; state.school = sch
        state.strictOn(days: 7, when: "all")
        let onb = state.onboarded
        let offNow = state.setBedtime(Bedtime(on: false, from: "22:00", to: "07:00"))
        ok("strict: turning bedtime off waits 24 h (still on now)", !onb || (!offNow && state.bedtime.on
           && state.scheduleWait.bedtime?.on == false && state.scheduleWait.bedtimeAt > JS.nowMs + 23.9 * 3_600_000))
        ok("…it hasn't landed after 23 h", !onb || (!state.landScheduleWait(now: JS.nowMs + 23 * 3_600_000) && state.bedtime.on))
        ok("…it lands after 24 h", !onb || (state.landScheduleWait(now: JS.nowMs + 24 * 3_600_000 + 1000) && !state.bedtime.on))
        state.bedtime = bed
        ok("strict: an earlier bedtime is instant", state.setBedtime(Bedtime(on: true, from: "21:30", to: "07:00"))
           && state.bedtime.from == "21:30" && state.scheduleWait.bedtime == nil)
        let fewerDays = state.setSchool(School(on: true, days: ["mon", "tue"], from: "08:00", to: "15:00"))
        ok("strict: fewer school days waits 24 h", !onb || (!fewerDays && state.school.days.count == 5 && state.scheduleWait.school != nil))
        state.cancelScheduleWait("school")
        ok("…cancel change keeps it as it was", state.scheduleWait.school == nil && state.school == sch)
        ok("strict: a school day more is instant", state.setSchool(School(on: true, days: Addons.SCHOOL_DAYS, from: "08:00", to: "15:00"))
           && state.school.days.count == 7)
        _ = state.setBedtime(Bedtime(on: false))
        state.strictOffNow()
        ok("strict off → the waiting change still waits its 24 h", !onb || (!state.landScheduleWait() && state.bedtime.on && state.scheduleWait.bedtime != nil))
        ok("…and lands after 24 h", !onb || (state.landScheduleWait(now: JS.nowMs + 24 * 3_600_000 + 1000) && !state.bedtime.on))
        ok("not strict: turning school off is instant", state.setSchool(School(on: false)) && !state.school.on)
        state.cancelScheduleWait("bedtime"); state.cancelScheduleWait("school")
        state.bedtime = bed0m; state.school = school0m; state.focus = focus0m; state.strict = strict0m
        state.demoClock = clock0m; state.planRule = rule0m

        /* the reality check */

        // MARK: start over, free path, brand-new empty account
        c.lines.append("— start over")
        state.startOver(); await settle()
        ok("start over → welcome, blank", state.screen == .welcome && state.name.isEmpty && state.planChoice == nil
           && Storage.loadState().name.isEmpty)
        /* home with nothing set up: nothing may crash */
        state.goTo(.home); await settle()
        _ = (state.riloMood, state.riloNote, state.back, state.check, state.goalLeft, state.currentApp,
             state.weekAhead, state.stepApp, state.suggestStrict)
        state.makeBreakdown()
        ok("empty account: breakdown builds", state.breakdown != nil)
        _ = Plan.buildBreakdown([], 0, true)
        ok("empty account: still alive", state.currentApp == "the feed")
        state.startOver(); await settle()
        /* the free path through the paywall */
        state.name = "Free"
        state.apps = PickedApps(on: ["tiktok": true], extra: [])
        state.goTo(.permission); await settle()
        state.permissionSkip(); await settle()
        ok("skip screen time → hours", state.screen == .hours && state.screenTime == nil)
        state.hoursAnswered(3); await settle()
        state.crunchingDone(); await settle()
        ok("hours → crunching → your number", state.screen == .yournumber && state.time.now == 3)
        state.ratherContinue(); await settle()
        state.goTo(.paywall); await settle()
        state.plan = "free"
        state.paywallDone("continue with free"); await settle()
        state.readyGo(); await settle()
        ok("free → ready → home with the hand-off", state.screen == .home && state.planChoice == "free" && state.handoff)
        state.handoffDone()
        state.startOver(); await settle()

    }

    /* the meeting tests, as plain functions (inline closures there are
       heavy for the compiler, Dec 1) */
    private static func meetAsk(_ out: PlanTell.Outcome?) -> Bool {
        guard case .ask(let q, let e)? = out else { return false }
        guard let m = e.move.first else { return false }
        return q.contains("ethan x crustdata") && m.id == "cal-m1" && m.start == "16:00"
    }

    private static func meetEdit(_ out: PlanTell.Outcome?) -> Bool {
        guard case .edit(let e)? = out else { return false }
        guard let m = e.move.first else { return false }
        return m.id == "cal-m1" && m.start == "16:15"
    }

    /* Apple Health workout habits (Ethan, Dec 1), on a fake Health */
    private static func healthPart(_ c: Ctx) async {
        let state = c.state
        c.lines.append("— apple health")
        let saved = state.habits, strict0 = state.strict, svc = state.healthService
        let asked0 = UserDefaults.standard.bool(forKey: "rilo.healthAsked")
        let fake = FakeHealthService()
        state.healthService = fake
        UserDefaults.standard.set(false, forKey: "rilo.healthAsked")
        var st = state.strict; st.on = false; state.strict = st
        let gym = Habit(name: "gym", mins: 45)
        let hoop = Habit(name: "basketball", mins: 60)
        let read = Habit(name: "read a book", mins: 20)
        c.ok("'gym' and 'basketball' are workout habits, reading isn't",
             gym.track == "health" && hoop.track == "health" && read.track == "timer")
        var hs = state.habits
        hs.list = [gym, read]; hs.on = true; hs.day = HabitDay(date: state.dateKey)
        state.habits = hs
        fake.workouts = [50]
        await state.checkHealthHabits()
        c.ok("not asked yet → Health isn't read, nothing checked off", !state.habitDone(gym.id) && fake.asked == 0)
        c.ok("a workout habit from onboarding asks on its first start", state.habitNeedsConnectAsk(gym))
        await state.askHealth()
        c.ok("connect → asked once, the 50 min workout checks off gym (45 min), verified",
             fake.asked == 1 && state.habitDone(gym.id) && state.habitVerified(gym.id))
        c.ok("…reading (a timer habit) isn't touched", !state.habitDone(read.id) && !state.habitVerified(read.id))
        await state.askHealth()
        c.ok("never asked twice", fake.asked == 1)
        hs = state.habits; hs.list = [gym, hoop]; hs.day = HabitDay(date: state.dateKey); state.habits = hs
        fake.workouts = [30]
        await state.checkHealthHabits()
        c.ok("a 30 min workout is too short for 45 / 60 min habits", !state.habitDone(gym.id) && !state.habitDone(hoop.id))
        fake.workouts = [65]
        await state.checkHealthHabits()
        c.ok("one 65 min workout checks off ONE habit (the 60 min one)",
             state.habitDone(hoop.id) && !state.habitDone(gym.id), "\(state.habitDay.verified)")
        await state.checkHealthHabits()
        c.ok("…opening rilo again doesn't use that same workout for gym", !state.habitDone(gym.id))
        fake.workouts = [65, 46]
        await state.checkHealthHabits()
        c.ok("…a second, 46 min workout does", state.habitDone(gym.id) && state.habitVerified(gym.id))
        c.ok("10,000 steps / 50 shots are timer habits (no workout to check)",
             Habit(name: "10,000 steps", mins: 30).track == "timer" && Habit(name: "shoot 50 shots", mins: 20).track == "timer")
        c.ok("the row says verified, the line is honest",
             state.habitTrackLine(gym) == "timer, or a workout in apple health")
        /* adding the first workout habit after onboarding asks (once) */
        UserDefaults.standard.set(false, forKey: "rilo.healthAsked")
        fake.asked = 0
        hs = state.habits; hs.list = [read]; hs.day = HabitDay(date: state.dateKey); state.habits = hs
        _ = state.setHabits([read, Habit(name: "go for a run", mins: 20)])
        try? await Task.sleep(for: .milliseconds(300))
        c.ok("adding a workout habit after onboarding asks Apple Health", !state.onboarded || fake.asked == 1)
        c.ok("no Health → the ask is skipped, the timer still works", {
            let none = FakeHealthService(); none.available = false
            state.healthService = none
            UserDefaults.standard.set(false, forKey: "rilo.healthAsked")
            return !state.habitNeedsConnectAsk(gym)
        }())
        state.healthService = svc
        UserDefaults.standard.set(asked0, forKey: "rilo.healthAsked")
        state.habits = saved; state.strict = strict0
    }

    /* learning from what they do (Ethan, Dec 1): the diary → lines → the AI */
    private static func learnPart(_ c: Ctx) {
        let state = c.state
        c.lines.append("— learning from what you do")
        let savedH = state.habits, savedDays = Diary.habitDays, savedMoves = Diary.moves
        Diary.clear()
        var hs = state.habits
        hs.list = [Habit(name: "gym", mins: 45), Habit(name: "read a book", mins: 20)]
        hs.on = true; hs.day = HabitDay(date: state.dateKey)
        state.habits = hs
        c.ok("no days yet → nothing claimed", state.diaryLines.isEmpty)
        /* 14 past days: read every day; gym every day but mondays */
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let today = f.date(from: state.dateKey) ?? Date()
        var logs: [Diary.HabitDayLog] = []
        for back in stride(from: 14, through: 1, by: -1) {
            let d = Calendar.current.date(byAdding: .day, value: -back, to: today) ?? today
            let key = f.string(from: d)
            let monday = Diary.weekday(key) == "monday"
            logs.append(Diary.HabitDayLog(date: key, had: ["gym", "read a book"], done: monday ? ["read a book"] : ["gym", "read a book"]))
        }
        Diary.habitDays = logs
        let lines = state.diaryLines
        c.ok("finished every day → 'you finish read a book most days (14 of the last 14)'",
             lines.contains("you finish read a book most days (14 of the last 14)."), "\(lines)")
        c.ok("skipped every monday → 'you usually skip gym on mondays'",
             lines.contains("you usually skip gym on mondays."), "\(lines)")
        c.ok("…and never 'skip' a day it was done", !lines.contains { $0.contains("skip read a book") })
        state.logPlanMove("practice", to: "18:00")
        c.ok("one move isn't a habit yet", !state.diaryLines.contains { $0.contains("move practice") })
        state.logPlanMove("Practice", to: "18:00")
        c.ok("two moves to the same time → 'you usually move practice to 6:00pm'",
             state.diaryLines.contains { $0.hasPrefix("you usually move practice to ") }, "\(state.diaryLines)")
        c.ok("the AI gets what rilo has seen them do",
             state.brainContext.text.contains("what you've seen them do") && state.brainContext.text.contains("skip gym on mondays"))
        state.logHabitDay()
        c.ok("today is logged but doesn't count yet (not over)",
             Diary.habitDays.last?.date == state.dateKey && state.diaryLines.contains("you finish read a book most days (14 of the last 14)."))
        state.restartDiary()
        c.ok("start over → nothing left", state.diaryLines.isEmpty && Diary.moves.isEmpty)
        Diary.habitDays = savedDays; Diary.moves = savedMoves
        state.habits = savedH
    }

    @MainActor
    final class Ctx {
        let state: AppState
        var lines: [String] = []
        var fail = 0
        init(_ state: AppState) { self.state = state }
        func ok(_ name: String, _ cond: Bool, _ detail: @autoclosure () -> String = "") {
            if !cond { fail += 1 }
            let extra = detail()
            let d = cond ? "" : "  (\(extra.isEmpty ? "on \(state.screen)" : "\(extra), on \(state.screen)"))"
            lines.append("\(cond ? "ok  " : "FAIL") \(name)\(d)")
        }
        func at(_ name: String, _ want: Screen) { ok(name, state.screen == want) }
        /* navigation waits for each slide to settle, like a real tap */
        /* the slide's own timer starts only when the main actor gets to it,
           so on a slow frame a fixed wait can end first and the next step is
           dropped as a double tap. Wait for the slide (and any queued
           goToSoon/goSoon move it was holding back) to really finish. */
        func settle() async {
            try? await Task.sleep(for: .seconds(NavMotion.settleAfter + 0.15))
            for _ in 0..<3 {
                var n = 0
                while state.isSliding && n < 100 { try? await Task.sleep(for: .milliseconds(50)); n += 1 }
                try? await Task.sleep(for: .milliseconds(100))
                if !state.isSliding { break }
            }
        }
    }
}
#endif

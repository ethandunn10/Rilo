# Rilo work queue

How it works: write tasks below, then in Claude Code (in ~/Projects/rilo) type /run-queue and walk away.
Claude does them top to bottom, checks each one, and keeps going until the list is done.

Format for a task (the "done when" line is what Claude checks against, so make it specific):
- [ ] Short name of the task
  done when: what you'd see on screen if it worked

Marks Claude uses:
- [x] done and checked
- [!] blocked (Claude writes why underneath and moves on)
- [phone] built and checked in the simulator, but only YOUR iPhone can prove it really works (Screen Time, shield, Live Activity)

## Tasks (overnight Nov 29: fixes + full-app bug hunt)

Rules for tonight: Ethan is asleep. Don't ask questions, make the call and write it down. Never change the mascot, logo, skins art, grass theme, signing, entitlements, bundle IDs or the .xcodeproj. Small changes only; anything big goes under the task as [!] with a one-line reason. Every task: build, screenshot, look at it, commit.

### Fixes Ethan asked for
- [x] Toasts and banners never block buttons
  done when: every pop-up toast/banner in the app ("relocked early...", "you're all set for...", level-up, etc.) disappears by itself after 3 seconds, can be swiped away or tapped to dismiss right away, and nothing behind it is blocked once it's gone. Use ONE shared toast component everywhere. Screenshot a toast over Home, then Home after it's gone.
  did: new shared RiloToast (Components/Toast.swift) used by the "relocked early" toast, Rilo's over-the-promise toast and the "you're all set" banner: gone after 3s, tap or swipe clears it, takes no taps once gone. Level up is a full screen, not a toast, so it's unchanged. Shots: screenshots/queue/toast-on-home.png, toast-gone-home.png

- [x] "you're all set" banner text looks right
  done when: the banner reads "you're all set for instagram. go open it 👋" in one font (fredoka), app name lowercase, no space before the period, fits on one line on iPhone SE (shrink text if needed).
  did: one Text in fredoka, app name lowercased, period right after it, one line that shrinks down to 60% if needed (SE is only ~7% narrower than the iPhone 17 shot, so it fits). Shot: screenshots/queue/open-banner.png (iPhone 17). Both SE simulators on this Mac are broken (they never launch apps), so no SE shot.

- [phone] Instagram should open directly, not fall back to the banner
  done when: you found why tapping open for Instagram still showed the "you're all set" banner instead of opening Instagram, fixed it if possible, and wrote under this task which apps open directly. Mark [phone] since only the real iPhone can prove it.
  why: Apple's Screen Time picks are sealed, so Rilo never knows a pick is "instagram". It only opens an app directly if you named it in You ▸ your apps ▸ "let rilo open them for you" (onboarding stopped asking), so it fell back to the banner.
  fix: the shield DOES see the real app name (it's how it says "rilo locked instagram"). Now every time the shield shows, it saves that name for that app (on the phone only, never over a name you picked). After you've hit the shield once, the breathing opens the app directly.
  opens directly: instagram, tiktok, youtube, snapchat, x/twitter, reddit, discord, spotify, roblox, pinterest, facebook, whatsapp, threads, twitch, tumblr, bereal, telegram, messenger, linkedin, duolingo, netflix, hulu, disney+, prime video, max, minecraft, fortnite, pokémon go. Anything else, or a whole category, still shows the banner.
  test on phone: block instagram, open it (shield shows), open rilo → unlock → breathe → it should jump into instagram.

- [x] "how rilo's suggestions went" keeps only the last 5
  done when: on What rilo knows, that list shows only the 5 most recent suggestions (older ones are dropped from the list AND from storage, but their 👎 7-day hide still works). Screenshot with 8 seeded suggestions shows 5.
  did: each answer now has a time; saving keeps only the 5 newest (older ones deleted from storage). The 👎 7-day hide is kept in its own list, so it still works. FlowCheck: 2 new checks pass. Shot: screenshots/queue/suggestions-last5.png (flags: -screen you -suggestions8 -openknows -knowsbottom)

- [x] Breathing times
  done when: normal unlock = 5s, strict mode unlock = 15s, any emergency pass (normal or strict) = 15s (was 30). FlowCheck tests updated and passing. Screenshot of the emergency pass breathing showing 15.
  did: normal 5s and strict 15s were already right; emergency pass 30s → 15s (both modes), and the pass sheet now says "then 15 seconds of breathing." FlowCheck pass checks updated to 15s, all FlowCheck passes. Shot: screenshots/queue/pass-breathing-15.png (caught at 12, a few seconds into the 15s countdown; flags -outofopens2 -unlockto passbreathe).

### Full-app bug hunt (go screen by screen, fix what's broken or ugly)
For each one: launch it in the simulator (DemoSeed flags + -demoscreentime), click through EVERYTHING on it, screenshot on iPhone SE AND iPhone 15 Pro sizes into screenshots/queue/, look at them, fix anything cut off, overlapping, hidden behind the keyboard/tab bar/toast, unreadable, broken, a dead button, fake/demo data, or saying "pro"/paywall. Write a one-line list of what you fixed under each task.

- [x] Bug hunt: onboarding, start to finish
  done when: a fresh install goes welcome → name → permission → notifications → pick apps → estimate → hobbies tiles → follow-ups → why (up to 3) → plan → Home with no dead ends, every back button works, every text field is above the keyboard, nothing cut off on SE.
  checked: screenshots of every step (screenshots/queue/onb-*.png); FlowCheck walks the whole flow and every back button, all pass; no paywall on the way in (plan → home).
  fixed: about you's "other" / typed-why field sat under a fixed 12-tile grid, so on a small phone the keyboard would cover it. The step now scrolls and jumps to the field when you start typing.
  not checked: iPhone SE size. Both SE simulators on this Mac are broken (apps never launch), so SE wasn't checked for ANY task tonight. iPhone 17 only.

- [phone] Bug hunt: Home
  done when: all cards look right with 0, 1 and 4+ apps; screen time card loading/no-data/over-goal states look right; do-this-instead card works; session bar + relock work; check in and chat buttons open the right screens.
  checked: 0 / 1 / 6 apps, over the goal, session bar (screenshots/queue/home-*.png, new flags -apps N, -usedmins N); FlowCheck covers relock, check in, chat, do-this-instead, all pass.
  fixed: Rilo's bubble said "he's not thrilled" / "he's chilling" / "rilo's asleep" about himself → "i'm …". Session bar had a gap before "· 8:37 left" (name was in a fixed-width box) → name sits right next to it. 0 apps line → "pick your apps on the you tab and they show up here."
  phone: the real screen time card (loading / no data) is drawn by Apple's report extension, which doesn't run in the simulator.

- [phone] Bug hunt: unlock flow
  done when: (demo) shield → open rilo → suggestion → reason → breathing → open works for an app with opens left, with half an open left, with none left (normal mode emergency pass with mad Rilo 1st/2nd/3rd), and in strict mode (1 pass then locked for the day). Right app name everywhere. Mark [phone] for the parts only the real shield can prove.
  checked: unlock → instead → reason → breathing (5s) → open; out of opens with 0/1/2 passes used (Rilo gets madder: "bro. go outside!" → "again?? …" → "GO OUTSIDE!!!"); strict with 0 passes (one pass) and 1 pass ("locked for the rest of the day"). App name right on every screen. Shots: screenshots/queue/unlock-*.png. FlowCheck unlock checks all pass.
  fixed: out-of-opens line said "you said you'd rather: plan tomorrow's practice?" (you never said that) → "or instead: plan tomorrow's practice?"
  note (not changed): strict mode offers "or borrow ½ an open from tomorrow" INSTEAD of the day's pass. The code does this on purpose (borrow and pass can't both be used), but AGENTS.md says strict = no borrowing. Your call.
  phone: the real shield → notification → rilo hand-off.

- [x] Bug hunt: opens math
  done when: FlowCheck covers and passes: early relock = 0.5, late relock = 1, reopen = fresh session, 3 quick reopens = 1.5, only 0.5 left = half session, emergency pass = half session, and Home circles + Live Activity text agree.
  checked: FlowCheck already had early relock ½, late relock 1, reopen = fresh 15 min, 3 quick reopens = 1½, only ½ left = 7.5 min, pass = half session; all pass. Added: Home's circles = the Live Activity's circles (both read the same opens-left number Rilo hands Screen Time); passes. Both say "2½ … left" the same way. No app bugs found.

- [x] Bug hunt: new day reset
  done when: when the date changes (simulate it), opens, emergency passes, borrowed opens, today's screen time and the daily check-in question all reset correctly and nothing from yesterday leaks into today. FlowCheck test added.
  checked: new FlowCheck test fills a whole "yesterday" (opens used, 2 passes, a borrow, 95 min used, open count, check-in done, toasts) then changes the date: all reset, check-in question comes back. 4 new checks pass.
  fixed: yesterday's "relocked early" / "you said 10 min" toast could still show on the new day → cleared at midnight. Yesterday's open counts are now cleared at midnight too (before, they were only ignored).
  no screenshot: logic only, nothing on screen changed.

- [x] Bug hunt: Plan tab
  done when: it only shows the user's real schedule, the edit button works, "tell rilo what to change" works and its field is above the keyboard, empty state looks good, no made-up items.
  checked: plan only lists your own items + your real calendar/reminders (no demo items); edit, add, change and delete are covered by FlowCheck and pass. Shots: screenshots/queue/plan*.png.
  fixed: the empty state said "connect your calendar or tell rilo what's going on" with no way to do either (and "tell rilo" only exists on phones with Apple's on-device AI) → now "+ add something" and "connect calendar" buttons, and back from the calendar screen returns to plan.
  note: "tell rilo what to change" only shows on phones with Apple Intelligence, so the simulator can't show it; it sits in the scrolling page, so the keyboard pushes it up. Check on your iPhone.

- [x] Bug hunt: Progress tab
  done when: charts/bars scale right with 0 days, 1 day and 30 days of data; days-back bar scales with the number; nothing fake.
  checked: 0, 1 and 30 days of history (new flag -historydays N), top and bottom (screenshots/queue/progress-*.png). Week bars scale to the tallest day, the "x of 7 under" count and the streak / days-under numbers follow the data. Nothing broken found.
  note: "where your time goes" (4 apps at the same 1h 15m) is the demo-only estimate; it only shows with demo screen time, never in a real build.

- [x] Bug hunt: your rilo (skins)
  done when: level locks show correctly, wearing a skin works and sticks after restart, no "pro" anywhere.
  checked: grid top + bottom, locked skins show "lv N" locks, wearing is covered by FlowCheck (level up → wear) and the save/reload check. Shots: screenshots/queue/skins*.png. All the paid-plan "pro" text only shows when payments are on (they're off in v1).
  fixed: the level 2 skin was called "pro band" (it showed as "next: pro band at level 2" on progress) → renamed to "sweatband". Only the name; the art and its id are the same. Easy to change back in Models/Levels.swift if you liked it.

- [x] Bug hunt: You tab + settings
  done when: every row opens something real, every toggle saves after restart, limits/plan editing works (stricter is instant, looser follows strict mode rules), calendar/reminders connect + "stop using" work, no debug/demo rows in Release builds.
  checked: every section (screenshots/queue/you-*.png). SettingsCheck clicks through the rows, toggles, limits, strict on/off, goal, start over: all pass. The "demo: +500 xp" etc. rows are inside DEBUG-only code, so they can't be in TestFlight/App Store.
  fixed: SettingsCheck had 5 failures, all testing the paywall, which is switched off in v1 (the test was wrong, not the app). Those checks now only run when payments are on, plus 2 new checks that the paywall never opens. Creator mode's line was capitalized and dry → "posting isn't scrolling. turn it on for a home button that times posting or research on its own."
  phone: real calendar/reminders permission prompts.

- [x] Bug hunt: What rilo knows
  done when: one page only; tiles, why, things you told rilo, calendar, patterns and last-5 suggestions all show; edit/delete works and survives restart; empty states read well.
  checked: full and empty versions, top to bottom (screenshots/queue/knows-*.png). One page; tiles, follow-ups, why, things you told rilo, calendar, patterns, schedule sources and the last 5 suggestions all show. Edits live in the saved state (FlowCheck's save/reload check passes).
  fixed: "0 things you added yourself (edit them on the plan tab)" → "nothing you added yourself yet. add things on the plan tab."

- [x] Bug hunt: check-in + chat
  done when: a full check-in goes question → follow-ups → "here's what i got" → done with no repeats, no parroting, chips only on matching questions, answers saved to What rilo knows; chat after that says "anything else on your mind?". Fields above the keyboard on SE.
  checked: FlowCheck walks the check-in (bank of questions, each asked once, follow-ups from what you said, answers saved and back after reload); all pass. Shots: screenshots/queue/checkin-chat.png, talk-chat.png. The text bar is pinned to the bottom, so the keyboard pushes it up.
  fixed: "yes" detection counted anything starting with "y" as yes ("yoga", "yesterday…") → now it reads the first word; new FlowCheck check.
  not checked: typing a full conversation by hand (the simulator can't type for me), and SE size.

- [x] Bug hunt: big text + small screen
  done when: with the largest normal Dynamic Type size and on iPhone SE, no screen has cut-off or overlapping text (scroll or shrink where needed).
  checked: largest normal text size (the app caps there) on home, plan, progress, you, welcome, pick apps, your plan, out-of-opens and strict screens (screenshots/queue/bigtext-*.png). Nothing cut off or overlapping; long lines wrap, lists scroll. No changes needed.
  not checked: iPhone SE (simulator broken, see onboarding). The SE is 27 points narrower than the iPhone 17; worth a quick look on a real small phone.

- [x] Bug hunt: crash-proofing
  done when: you searched the app for force unwraps (!), unsafe array indexes and fatalError on user data paths, made them safe, and the app still builds. List what you changed.
  checked: searched the app and all extensions (not the debug-only test files) for !, try!, as!, fatalError and [0]/[1] indexes. No fatalError or try! anywhere. Loading the save uses a safe decode (a broken save falls back to a fresh start, no crash). Almost every ! is already behind a nil check.
  changed (just in case, none could crash today): Rilo's random line picker no longer assumes the list isn't empty (RiloLines), the animation keyframes helper no longer force-unwraps its last stop (Motion), and the plan builder's sort no longer force-unwraps app settings (MockAI). Build passes, FlowCheck passes.

- [phone] Bug hunt: restart test
  done when: set up a full day (picks, sessions, a pass, check-in answers, skin), kill and relaunch the app in the simulator, and everything is still there and correct.
  checked: set up a day (bamboo skin worn, 1 emergency pass, 1h 20m used, opens used, a running tiktok open), sent the app to the background, killed it, relaunched with no setup flags. Skin, pass, time, opens, name, picks all came back (screenshots/queue/restart-before.png / restart-after.png). Check-in answers and suggestions: covered by FlowCheck's save/reload check (passes). New flag -wear <skin>.
  phone: the running open (session bar) didn't come back in the simulator, but that's only demo mode: with real Screen Time the running open is kept in the shared App Group and Rilo puts the bar back on launch (showRunningShieldSession). Test on your iPhone: unlock an app, swipe Rilo away, reopen it, the session bar should still be counting down.

- [x] Bug hunt: all FlowCheck tests pass
  done when: every FlowCheck test passes. Any test that was wrong (not the app) is fixed and explained in one line.
  result: FlowCheck 270/270 (with real and demo screen time), SettingsCheck all passed, SelfCheck all good.
  tests that were wrong: (1) emergency pass breathing checks expected 30s, now 15s like you asked. (2) SettingsCheck's 5 paywall checks assumed payments were on; v1 has them off, so those only run when payments are on.

- [x] Bug hunt: words
  done when: every user-facing line in the app is lowercase Rilo voice, short, no typos, no "pro"/price/subscription talk, no dev words (debug, demo, probe, token). List anything you reworded.
  checked: searched every screen, the shield, widget, Live Activity and notifications for capitals, "pro", prices, subscription and dev words. Everything with "demo", "pro", prices or "subscription" is hidden in v1 (debug-only, demo-screen-time-only, or payments-only). "pro" in suggestions means a pro athlete ("watch how a pro moves off the ball"), left alone.
  reworded tonight: "meet Rilo again" → "meet rilo again"; start over / delete pop-ups now lowercase rilo voice ("start over? this clears…", "delete all your data?", buttons "start over" / "delete"); Rilo's bubble "he's not thrilled" → "i'm not thrilled" (+2 more); "you said you'd rather:" → "or instead:"; creator mode line; plan empty state; "0 things you added yourself"; level 2 skin "pro band" → "sweatband".
  left alone: the Creator Mode screens are full of capitals and "demo" text, but they only exist with demo screen time (never in TestFlight/App Store). The "Cancel" buttons and iOS's own permission sheet stay iOS-style.

- [x] Final check + report
  done when: build passes, all FlowCheck tests pass, and the report at the bottom of QUEUE.md lists in simple words: what got fixed, what needs Ethan's iPhone to prove ([phone]), what got blocked and why, and the 3 most important things to test first in the morning.

## Report Nov 29

Branch: queue/1129-0109 (not pushed). Build passes. FlowCheck 270/270, SettingsCheck all passed, SelfCheck all good.

**What got fixed**
- Toasts and banners: one shared toast everywhere. Goes by itself after 3s, tap or swipe clears it, never blocks a button after.
- "you're all set for instagram. go open it 👋": one font, lowercase, no space before the period, one line (shrinks if needed).
- Instagram opening directly: Rilo never knew which app a Screen Time pick was. Now the shield (which does see the name) teaches Rilo once, so after the breathing it jumps straight into the app. Works for ~28 apps (list under that task).
- "how rilo's suggestions went" keeps only the last 5. Older 👎 ideas still stay hidden for 7 days.
- Emergency pass breathing 30s → 15s (normal 5s, strict 15s were already right).
- Onboarding: the typed "other" field now scrolls above the keyboard.
- Home: Rilo says "i'm not thrilled" instead of "he's not thrilled". Fixed a gap in the session bar. Better line when no apps are picked.
- Unlock: "you said you'd rather: plan tomorrow's practice?" → "or instead: …".
- New day: yesterday's toasts and open counts no longer carry into today (new test).
- Plan tab: the empty state now has "+ add something" and "connect calendar" buttons (before, it pointed at things you couldn't tap).
- Skins: "pro band" → "sweatband" (name only).
- Words: lowercase Rilo voice on the start over / delete pop-ups and "meet rilo again"; small wording fixes.
- Check-in: "yoga" no longer counts as a "yes".
- Tests: 2 tests were wrong (30s pass, paywall checks while payments are off); fixed. Added tests for last-5 suggestions, home vs Live Activity circles, new day reset and yes/no.

**Needs your iPhone ([phone])**
- Instagram opens directly: block instagram, open it once (shield shows), then unlock in rilo → breathe → it should land in instagram.
- Home: the real screen time card (loading / no data).
- Unlock flow: real shield → notification → rilo.
- Restart: unlock an app, swipe rilo away, reopen: the session bar should still count down.
- You: real calendar / reminders permission prompts.
- "tell rilo what to change" on the plan tab (only on phones with Apple Intelligence).

**Blocked / couldn't check**
- iPhone SE: both SE simulators on this Mac are broken (apps never launch, even after a reset), so every check tonight was on the iPhone 17 size only. Nothing looked tight there, but SE wasn't proven.
- Couldn't type a whole check-in conversation by hand in the simulator (logic is covered by tests).
- Your call: strict mode offers "borrow ½ an open from tomorrow" instead of the pass. The code does this on purpose, but AGENTS.md says strict = no borrowing.

**Test these 3 first in the morning**
1. Instagram opens straight after the breathing (hit the shield once first).
2. Emergency pass: breathing is 15s, and the "you're all set" / "relocked early" pop-ups vanish after 3s without blocking anything.
3. On a small phone (or big text): onboarding's "other" field and the plan tab's "+ add something" sit above the keyboard.

## Tasks (Nov 29 day run)

Rules: Ethan is away. Don't ask questions, make the call and write it down. Never change the mascot, logo, skins art, grass theme, signing, entitlements, bundle IDs or the .xcodeproj. Every task: build, screenshot, look at it, commit.

### Blockers (do these first)
- [x] Plan tab keyboard never goes away
  done when: on the Plan tab, after typing in "tell rilo what to change", the keyboard closes when you tap send, tap outside, scroll, or swipe down, and the tab bar works again. Check EVERY text field in the app for the same trap: the keyboard can always be dismissed and the user can always leave the screen.
  did: the plan box was a multi-line field, so "return" added a new line instead of sending and the keyboard never closed. Now return sends, send closes the keyboard, and dragging the page down closes it. App-wide (every screen and sheet): a tap anywhere that isn't a text field closes the keyboard (the tap still works on the button under it), and dragging any scroll view down closes it. The check-in chat's box had the same return trap, fixed the same way. Every other field is one line, so return already closes it. Shot: screenshots/queue/plan-keyboard-closes.png (cursor in the box, then gone after a tap outside; this simulator hides the on-screen keyboard).

- [x] "tell rilo what to change" actually understands
  done when: "move aligners to 10" moves "reminder: change aligners" to 10:00pm (not basketball, not 13:30). Rules: match the item by its words (fuzzy match on the title, never just the first or nearest item); times without am/pm pick the one that makes sense (near the item's current time, evening stays evening); always show times as "10:00pm", never "13:30"; if unsure which item or time, Rilo asks ("did you mean change aligners at 10:00pm?") instead of guessing; it NEVER says it did something it didn't, and its reply is checked against the real schedule after the change. If the item comes from Apple Calendar/Reminders, show a confirm ("move it in your calendar too?") before changing it there. FlowCheck tests: move aligners to 10, move practice to 6, add "homework 7-8", delete an item, a nonsense request -> Rilo says it didn't understand.
  did: new Models/PlanTell.swift reads "move X to T", "add X 7-8" (also "i have practice tuesdays 6-8pm") and "delete X" with plain rules first. It finds the item by its words (aligner = aligners, small typos ok) and never just the first one. A time without am/pm picks the one closest to the item's current time, so evening stays evening. When two items match, or am and pm are both likely, Rilo asks ("did you mean lunch at 6:00pm?" with yes / no) and changes nothing until you answer. Anything else goes to the on-device model, and its answer is checked the same way. Rilo's reply is written from the plan AFTER the change, so he only says what really happened. Times always show as "10:00pm".
  decided: calendar and reminders items are NOT changed. The calendar code promises "rilo never writes an event", so instead of "move it in your calendar too?" Rilo says "practice is from your calendar, and rilo only reads it. change it in the calendar app." If you want Rilo to write to your calendar, that's your call (it's a new permission-ish promise).
  tests: 11 new FlowCheck tests (aligners to 10, practice to 6, add homework 7-8, tuesdays, delete, nonsense, not found, ask on a tie, ask which one, 10:00pm format, model edits checked). Shot: screenshots/queue/tell-rilo-aligners.png

### Onboarding
- [x] Every onboarding option is centered and looks clean
  done when: on EVERY onboarding page with choices (estimate, follow-ups like "what do you build?", why, plan, any other), the options are centered as a group, never left-aligned with empty space on the right. Restyle the plain white pill buttons into the same clean card/tile style as the hobby tiles screen (rounded, Rilo border, emoji or icon where it fits, green when picked). Screenshot every onboarding page on iPhone SE + 15 Pro.
  did: one new shared tile picker (Components/OptionTiles.swift): the hobby tiles' look (rounded, Rilo border, green when picked, an emoji per answer like 🏀 ⚽️ 🎸 📷), centered as a group, so a short last row sits in the middle. Used on the estimate screen, every follow-up ("which sport?", "what do you build?"…), and "can you practice at home?" (👍 / 👎). The "why" tiles now center their last row too ("other" was stuck on the left). The plan cards were already centered.
  phones: both new and old iPhone SE simulators hang on this Mac (made a fresh one today, same thing), so shots are iPhone 17 only. The tiles shrink their text to fit, so SE should be fine, but check it. Shots: screenshots/queue/onboarding-estimate.png

- [x] Estimate question is clear
  done when: the estimate screen asks "what's your screen time right now?" with a small line under it like "a normal day, roughly".
  did: now reads "what's your screen time right now?" with "a normal day, roughly" under it. Shot: screenshots/queue/onboarding-estimate.png

- [x] The recommended plan uses their real numbers
  done when: the plan Rilo recommends (daily limit / open limit / block time) is worked out from what they entered: current screen time estimate, goal, and how many apps they picked. Example: they say ~3h, so Rilo starts them at a real step down (about 25% less, rounded to 15 min) and steps toward their goal each week, not a flat "2h". The card says why in one short line ("you're at ~3h. we'll start at 2h 15m and drop each week."). Every plan card follows the same logic. FlowCheck tests with 1h, 3h, 6h, 8h+ estimates.
  did: new StartPlan (Models/Plan.swift) works out where Rilo starts them from their estimate, goal and number of apps. It starts about 25% under where they are, rounded to 15 min, never under the goal (3h → 2h 15m, 8h+ → 6h 45m). The open limit card adds up to the same time (e.g. 3 apps, 2h 15m → 4-5 opens × 10 min), the daily limit card uses it too, and one line under the title says why: "you're at ~3h. we'll start at 2h 15m and drop each week." The weekly step-down already there takes them toward the goal.
  tests: 7 new FlowCheck tests (1h 30m, 3h, 5h, 8h+, goal = now, and both cards using it). Shot: screenshots/queue/onboarding-plan.png

### Suggestions
- [x] Better "do this instead" ideas
  done when: you went through the whole IdeaBank and cut boring, random, chore-like ideas ("tidy a space" and anything like it). Every idea is something a teen who picked that hobby would actually want to do: specific, fun, tied to their picks and details. Nothing generic shows when Rilo knows their hobbies. List every idea cut and added under this task.
  did: went through all ~300 ideas in Models/IdeaBank.swift. When Rilo knows their exact thing (basketball, guitar, coding…), he now only suggests ideas made for it, not the general ones for the tile. Ideas only ever come from what they picked (that was already true).
  cut (chores, boring or random): "write down one thing you want to get better at this week", "plan tomorrow's lift in your notes", "pack your gym bag for tomorrow", "plan this week's runs in your notes", "lay out your running clothes for tomorrow", "write down 3 songs you want to learn", "sort and name your sample folder", "write down one line you liked from your book", "play solitaire with real cards", "clean up your project folders", "write down a recipe you want to try", "fix something small that's broken", "write a to-do list for your project", "clean up some old code", "read one page of docs for a tool you use", "learn one new keyboard shortcut", "sort your pieces by color", "pack your bag for tomorrow", "help someone at home with something", "tidy your workspace so it's ready", "tidy one small spot", "drink a glass of water and stretch".
  added: "try a trick shot and film it", "try one exercise you've never done, 3 sets", "time a 1 mile loop, then try to beat it next time", "learn the intro to the song you've had on repeat", "flip a sample from an old song into something new", "read the first chapter of something totally new", "try to beat your best time on a level you love", "recut a movie trailer to your own music", "make your favorite takeout at home", "build a chain reaction out of stuff in your room", "make a tiny game someone can beat in 1 minute", "automate one annoying thing with a script", "build a car that actually rolls", "quiz yourself on tomorrow's topic, 10 questions", "teach someone at home a game or a trick you know", "make a rough tiny version of it today", "dance to one song like nobody's watching", "stretch slowly to a song you love".
  decided: "why" ideas (better grades → homework, sleep more → phone across the room) still show, because they're the user's own goal, not something generic.
  tests: 2 new FlowCheck tests (no chore words anywhere; a basketball kid gets only basketball ideas). Shot: screenshots/queue/ideas-home.png

### Full app bug hunt (fresh eyes)
- [x] Bug hunt: tap through every screen
  done when: you launched every screen (DemoSeed flags + -demoscreentime), tapped every button, opened and closed every sheet, typed in every field, and switched every tab, on iPhone SE + 15 Pro. Fixed everything broken, stuck, cut off, off-center, overlapping or ugly. One-line list of every fix.
  did: launched all 35 screens and looked at each one (contact sheets). This simulator can't tap or type by itself, so taps and typing were checked in code and by the tests. Fixes:
  - "i'm bored" screen: the same idea was printed twice (bubble + card). The bubble now says "bored? here's one. tiktok will still be here." and the card holds the idea.
  - The keyboard can always be closed now (task 1): a tap outside or a drag down closes it on every screen and sheet.
  - Nightly check-in time screen had no way back (see next task).
  - Times and lowercase fixes (see "everything consistent").
  Looked fine: welcome, name, pick apps, permission, notifications, estimate, goal, about you, connect, your plan, limits, home, plan, progress, pick rilo, you, chat, day summary, why open, shield, intercept, check-in, tired, break, share card, level up.
  phones: SE simulators still hang (a fresh one too), so iPhone 17 only.

- [x] Bug hunt: never get stuck
  done when: from every screen there's a way back or out (back button, swipe, done, tab bar), no sheet or keyboard can trap the user, and no screen is a dead end. List any you fixed.
  did: every screen has a back button, done/close, "never mind" or the tab bar. Fixed: the "when should i check in?" screen had none, so it now has a back button. No sheet blocks swipe-down, and the keyboard can always be closed (task 1). Shot: screenshots/queue/bughunt-nighttime.png

- [x] Bug hunt: Rilo never lies or makes things up
  done when: every place Rilo says he did something ("moved", "added", "saved", "locked") only says it after it really happened, and Rilo never mentions a hobby, event or fact the user didn't give him.
  did: checked every "moved / added / saved / locked / done" line. Fixed:
  - the break screen ALWAYS said "ap bio homework is done" (made up). Now: "you earned it. enjoy it, then i'll come get you."
  - chat: when Rilo learned nothing he still said "i'll keep that in mind". Now: "got it. tell me something you're into and i'll remember it."
  - "tell rilo what to change" replies are written from the plan after the change (task 2).
  - the on-device model's rules now say: never claim you did something the app didn't do.
  Everything else checked out: "added X" in chat really saves X, "locked" lines come from real locks, and ideas only come from their own picks. Shot: screenshots/queue/bughunt-break.png

- [x] Bug hunt: everything consistent
  done when: same fonts, centered layouts, button styles, spacing and lowercase voice on every screen. Times always "10:00pm" style. No leftover demo/debug text in Release builds.
  did:
  - times: the time pickers (bedtime/school, check-in time) showed "09:00 PM", and the check-in time list showed "9:00". All now "9:00pm".
  - lowercase: creator mode was in Title Case ("What are you opening Instagram for?"). Now lowercase like the rest.
  - Release safety: debug launch options (-screen etc.) are now ignored completely in Release builds, and "demo: fill it in for me" is DEBUG-only. The other demo buttons were already DEBUG-only and only show with demo Screen Time.
  - layouts: onboarding options centered (task 3).
  left alone: the Apple-style permission sheet copy ("Don't Allow", "Continue") copies Apple's real dialog on purpose. Shots: screenshots/queue/bughunt-creator.png, bughunt-suggestion.png

- [x] Final check + report
  done when: build passes, all FlowCheck tests pass, and a new report at the bottom of QUEUE.md says in simple words: what got fixed, what needs Ethan's iPhone to prove ([phone]), what got blocked and why, and the 3 most important things to test first.
  did: the CLAUDE.md build passes, FlowCheck 290/290 (demo and real Screen Time), SettingsCheck 26/26, SelfCheck all good. Report below.

## Report Nov 29 (day run)

Branch: queue/1129-1017 (on top of last night's queue/1129-0109). Nothing pushed. All 11 tasks done. Every check passes: FlowCheck 290 of 290 in both Screen Time modes (20 new tests), SettingsCheck, SelfCheck.

**What got fixed**
- Keyboard: it can always go away now, on every screen. Tap anywhere outside the box, drag the page down, or hit send. The Plan box used to add a new line on "return" instead of sending, so the keyboard never closed. The check-in chat box had the same bug.
- "tell rilo what to change": "move aligners to 10" now moves change aligners to 10:00pm. It finds the item by its words (not the first one on the list), picks the time that makes sense (evening stays evening), and asks "did you mean …?" with yes / no when it isn't sure. It only says what really changed. "add homework 7-8", "i have practice tuesdays 6-8pm" and "delete basketball" work too, and nonsense gets "i didn't get that".
- Onboarding: every choice screen uses the hobby-tile look now (rounded, emoji, green when picked), centered. The estimate asks "what's your screen time right now?" with "a normal day, roughly".
- Your plan: the numbers come from what you told Rilo. At ~3h he starts you at 2h 15m (about 25% less) and drops each week, and he says so in one line. The open limit adds up to the same time.
- Ideas: cut 22 boring or chore ideas (tidy, pack your bag, sort pieces…) and added 18 fun, specific ones. If you said basketball, you get basketball ideas, not general sports ones. The full list is under that task.
- Rilo stopped making things up: the break screen always said "ap bio homework is done", and chat said "i'll keep that in mind" when it saved nothing. Both fixed.
- Consistency: every time reads "9:00pm" (the pickers said "09:00 PM"), creator mode is lowercase, and debug launch options can't do anything in Release builds.
- No dead ends: the "when should i check in?" screen got a back button.

**Needs your iPhone**
- "tell rilo what to change" only shows on phones with Apple Intelligence. Try "move <something> to 10" on a real plan.
- iPhone SE size: I made a brand-new SE simulator and it hangs like the old ones, so everything was checked on iPhone 17 only. Look at onboarding (the tiles) and the Plan tab on a small phone.
- The keyboard closing (tap outside / drag down). The simulator here hides the on-screen keyboard, so I could only prove the typing cursor goes away.

**Blocked / your call**
- Calendar and reminders items: Rilo does NOT move them, because the calendar code promises "rilo never writes an event". He says "practice is from your calendar, change it in the calendar app" instead. If you want him to write to your calendar, say so.
- Still open from last night: strict mode offers "borrow ½ an open", which AGENTS.md says strict shouldn't.

**Test these 3 first**
1. Plan tab: type "move <one of your items> to 10", hit send. The keyboard should close and the item should move to the right time.
2. Do onboarding again (You ▸ start over): the estimate and follow-up tiles, then check that "here's what i'd do" uses your real hours.
3. Tap Home's "do this instead" a few times: the ideas should be about YOUR hobby, no chores.

## Tasks (Nov 29 afternoon run: plans that make sense + everything real)

Rules: Ethan is away. Don't ask questions, make the call and write it down. Never change the mascot, logo, skins art, grass theme, signing, entitlements, bundle IDs or the .xcodeproj. Every task: build, screenshot, look at it, commit.

### THE PLAN RULES (final, Ethan's decisions; every plan task follows these)
- NO gradual step-down. The plan goes straight to the user's goal from day 1. Remove all "we'll drop each week" logic and text.
- The goal is TOTAL screen time. Rilo can only lock the picked apps, and texting/school/music still count toward total. So the picked apps share: goal minus 1h (minimum 30m). 3h goal -> 2h for the locked apps TOGETHER. Always explain it in one line: "your goal is 3h. about 1h goes to texts, school and music, so your locked apps get 2h together."
- Daily limit plan: ONE shared pool for all locked apps (e.g. 2h together). Every unlock starts a session that counts down the POOL ("1h 32m left today"), never "15 min". Relock early = time stays in the pool. Pool hits 0 -> locked; emergency pass rules apply (normal mode: unlimited passes, half of 15 min = 7.5 min, 15s breathing, mad Rilo; strict: 1 pass then locked).
- Open limit plan: 15 min per open. Opens per app = pool / 15 / number of apps, rounded, minimum 1. (2h pool, 2 apps -> 4 opens each; 3 apps -> 3 each.) Half-open rules stay as they are.
- Block time plan: windows when the apps are fully locked (emergency pass only): bedtime 10:00pm-7:00am by default, plus school hours if the calendar shows them (otherwise weekdays 8:00am-3:00pm). Show the real times on the card, editable. Outside the windows, apps are still shielded: unlocking gives a 15 min session, unlimited times.
- EVERY plan type: the picked apps are ALWAYS shielded. The user must go through Rilo (shield -> open rilo -> breathing -> open) every time, no matter which plan. Never leave an app unblocked.
- Onboarding plan page: show ONLY the 3 plan cards with their real numbers. NO current screen time estimate on this page (it's on Home already).

### Tasks
- [x] Plan math follows THE PLAN RULES
  done when: Plans/Limits code follows every rule above. FlowCheck tests: goal 3h with 2 apps -> daily limit 2h together, opens 4 each; goal 1h -> 30m pool minimum; goal 6h with 3 apps; no step-down anywhere. Every plan card shows its why-line. Screenshot the 3 plan cards for a 3h goal.
  done: pool = goal − 1h (min 30m); opens = pool/15/apps (min 1, max 12 = the editor's cap); 15 min each. Goal 3h/2 apps → 2h, 4 each; 1h → 30m, 1 each; 6h/3 apps → 5h, 7 each. Weekly step-down switched off (FeatureFlags.STEP_DOWN = false: no Home card, no paywall perk, no strict-table row). Block time preset is 10:00pm-7:00am + school 8:00am-3:00pm (or a weekday "school" event from the calendar). Each card has a why-line. Shots: screenshots/queue/plan-math*.png. FlowCheck 293/293.

- [phone] Daily limit plan works end to end
  done when: with the daily limit plan, Instagram and YouTube are shielded right away; unlocking shows breathing then opens the app; the session bar, Home card and Live Activity show the POOL left ("1h 32m left today"), never "15 min"; using YouTube eats the same pool as Instagram; pool at 0 locks both; emergency pass works. Mark [phone] for what only the real shield can prove.
  done: every unlock on the daily limit is a "daily" session as long as what's left of the shared pool; relock early and the rest stays (Home toast "1h 40m still left today"). Pool left = 2h minus the larger of iOS's count and Rilo's own sessions on the picked apps; at 0 every picked app locks ("locked till midnight"), pass only (normal: unlimited, 7½ min, 15s breathing; strict: 1). Session bar "· 1h 31m left today", Home rows and the unlock screen "1h 32m left today · all your apps together", Live Activity "1:31:00 left today". FlowCheck tests for all of it (298/298). Shots: screenshots/queue/daily-*.png. Needs the phone: the real shield going up/down and the Live Activity.

- [phone] Every plan always blocks first
  done when: for daily limit, open limit AND block time, picking the plan in onboarding immediately shields every picked app (no app is ever left open), and changing plans in settings keeps them shielded. Find and fix why Instagram had no block on the daily limit plan. FlowCheck test per plan type: after onboarding, all picked apps are shielded. Mark [phone].
  why Instagram had no block: the daily limit and block time plans made the apps "free" and only put the shield up once the limit ran out or a block window started (AppState+ScreenTime `byRule`). Now every picked app is shielded on every plan. The shields go up the moment they tap "let's do it" (not earlier in onboarding: if they quit half-way, nothing is stuck locked without Rilo set up). FlowCheck: each plan after onboarding and after switching → every picked app shielded in the rules AND what the Screen Time service got. Home on block time now says "15 min an unlock · locks at 10:00pm" (it said "free till 10:00pm"). Needs the phone: the real shields.

- [x] Remove the screen time estimate from the plan page
  done when: the onboarding plan page shows only the 3 plan cards (+ why-lines) and the button. No "you're at ~Xh" anywhere on it.
  done: the "you're at ~3h…" line is gone (done with task 1); the page is Rilo, the title, the 3 cards with their why-lines and "let's do it". Nothing on it reads the estimate any more. Shot: screenshots/queue/plan-page-no-estimate.png.

- [phone] "tell rilo what to change" really changes it, including calendar items
  done when: "move my aligners to 10" moves "reminder: change aligners" to 10:00pm in Rilo's schedule, AND if it came from Apple Calendar or Reminders, Rilo changes it there too (EventKit, write access; if Rilo only has read access, ask for full access once with a clear reason, and if the user says no, still change it in Rilo's own schedule and say "moved it in rilo. your calendar still says 9:30pm."). Never reply "rilo only reads it, change it yourself". The reply always matches what really happened. FlowCheck tests for a Rilo item, a calendar event and a reminder. Mark [phone] for the real calendar write.
  done: "move my aligners to 10" moves a Rilo item, a calendar event (in the Calendar itself, keeping its length; a repeating one only today) or a reminder (in Reminders). If iOS won't let Rilo change it, it moves in Rilo's plan for today and he says "moved it in rilo. your calendar still says 9:30pm." "rilo only reads it" is gone. Decision: "delete" on a calendar event / reminder only takes it off Rilo's plan for today and says it's still in your calendar; Rilo never deletes anything of theirs (can't be undone). Rilo already asks for FULL calendar/reminders access when they connect (iOS has no read-only level), so there's no second permission ask. The calendar permission text still says "never changes your events": it's in the Xcode project, so I wrote it in nextsessions/OPEN-ASKS.md for Ethan. FlowCheck: Rilo item, calendar event, reminder, calendar-says-no, delete (307/307). Shot: screenshots/queue/tell-calendar.png. Needs the phone: the real Calendar/Reminders write.

- [x] Agent audit: everything is REAL data
  done when: you used subagents (the Agent tool) to audit the WHOLE app in parallel, one per area: onboarding, Home, plan/limits, unlock flow + sessions, Plan tab/schedule, Progress, skins/XP, You/settings, what rilo knows, check-in/chat, widgets/Live Activity, Screen Time report extension. Each one lists every number, name, app, time, streak, stat or sentence the user sees and where it comes from. Anything hard-coded, fake, a demo default (like "7h" for everyone), a placeholder or made up gets fixed to come from the user's real input, real Screen Time, real picked apps, real calendar, or is removed / shows an honest empty state. DemoSeed stays DEBUG-only behind launch flags and can never run in Release. Write the full audit list (area -> what was fake -> what you did) under this task.
  How: 12 read-only agents, one per area, each listed every number/name/time/stat the user sees and where it comes from (and every control, for the next task). ~85 findings; I fixed the real ones. DemoSeed/checks: arg()/flag() return nil/false in Release, all hooks are #if DEBUG, the demo calendar/Screen Time services are DEBUG-only (agents confirmed).
  Area → what was fake → what I did:
  - Home / Progress / widget / XP → Rilo's mood + line, the day's score, XP, streak, the week bars, "time left" and the widget all compared time on the PICKED apps against the TOTAL goal (3h), so almost every day "won" → now against what the picked apps get (goal − 1h, or the daily pool). Home card: "40m of 2h on your apps today".
  - Progress → at midnight the finished day was scored with TODAY's first minutes (iOS's number for yesterday was thrown away) → iOS's number for the finished day is kept and used.
  - Progress → "N of 7 under" counted today while it's still going → only finished days ("3 of 5 under"). "week N" (step-down weeks, meaningless now) → "this week".
  - Progress / share card → "time I got back" used a made-up 5h when they never gave an estimate, every relock on the daily limit "saved" the whole pool, and every "no" added 15 min with no cap → no estimate = no number; the baseline is the apps' share of their estimate; daily-pool leftovers aren't counted; "no" minutes count for the first 3 a day.
  - Share card → the saved image showed different stats ("time i got back") than the card on screen → it saves exactly what's shown.
  - Check-in / chat → the "tomorrow" card promised "apps locked for an hour", "bedtime moves up tonight", "the one you keep skipping" (nothing did any of it) → plain tips; the model is told never to promise a lock or change.
  - Check-in → "put it in tomorrow's plan" added rows nobody ever saw → real Plan items dated tomorrow (they show on the Plan tab tomorrow).
  - Chat brain → was told daily-limit apps are "free" and fed stale night-check-in rows as "today's plan" → told the real plan (pool / 15 min / block times) and today's real items.
  - You → "these allow 0m a day. that fits." and "3 free" on daily limit / block time → the real plan line ("3 apps share 2h a day"). Calendar "connected" even after iOS access was turned off → checks access.
  - What rilo knows → hobby/goal answers from the first-week questions went into a field nothing showed → saved like every other answer (shown, editable, used for ideas). Patterns said "after school" with school off, skipped lunch/late night, and showed raw ids → real buckets and plain words.
  - Widget → small widget printed internal words ("letdown", "coach") → plain words. "phone down a while" with no evidence (no session yet) → only after a real quiet stretch.
  - Shield → a sad panda on daily-limit/block-time apps even with time left → coach face when it can open.
  - Plan cards → "2h together is 2 opens of 15 min, so 1 each for your 5 apps" (math didn't add up) → says every app gets at least 1.
  Not changed (written down): "rilo's pick" is open limit for everyone (it's his general pick, not personal; Ethan's call if it should depend on answers). The chat brain's "age: 13 or older" stays (Rilo is 13+). iOS only reports picked-app time in 15-min steps up to 8h. Days the app is never opened leave no gap in the bars (needs a bigger history change). GoalPick's "rilo suggests" is half their own estimate (honest). RiloReport's week-average scenes are built but unused.
  Shots: screenshots/queue/real-*.png. FlowCheck 307/307.

- [x] Agent audit: every option does what it says
  done when: subagents went through every button, toggle, picker and setting in the app and checked it really changes what it claims (plans, limits, strict mode, breathing, calendar connect, notifications, skins, themes, what rilo knows edits). Anything that does nothing gets wired up or removed. List under this task.
  How: the same 12 agents also traced every button, toggle, picker and setting into the code. What did nothing (or something else), and what I did:
  - SHIELDS (big one) → the Screen Time monitor dropped the shield at midnight and after bedtime/school on daily limit + block time, so apps opened with no check-in until Rilo was opened → always shielded, same rule as the app.
  - Strict "how long?" (1 day / 3 days / 1 week) → saved, never ended strict → it now really ends then (and Home's "lock it down for a week" too). Strict "when?" (school / after 10pm) → did nothing → removed (strict is all day).
  - Strict "24 hours to loosen anything" → you could dodge it by switching plan cards or raising the daily limit → both blocked in strict, with a line saying so.
  - Your limits on daily limit / block time → offered per-app opens that fought the plan → only "blocked" there, plus what the plan gives the app.
  - Daily goal stepper (You, and going back in onboarding) → changed a number, never the plan → the plan's pool and opens follow the goal (in strict, a looser plan waits). Changing apps mid-onboarding refits too.
  - Focus block → never switched off, and locked again every morning until that time; one started late at night never locked → it ends at a real time, once.
  - Night check-in "put it in tomorrow's plan" → tasks went nowhere → real Plan items for tomorrow (see task above).
  - Home "do this instead" (chevron) → only opened the Plan tab → tapping takes the idea ("on it. i'll ask how it went later.") and the "did you do it?" follow-up comes. Same for "i'm going" on the bored screen.
  - Running out of opens/pool during the breathing → still counted an open and launched a shielded app, then the old pop-up → no open spent, back to the locked screen with the pass.
  - "never mind (+xp)" after 3 a day → no xp → says just "never mind". All "no" buttons (never mind, i'm going, put it down, tired) share one 3-a-day xp cap (they could be farmed).
  - "using your one pass?" in normal mode (unlimited) → "using a pass?" (strict keeps "one"). Tired "+20 xp" → +5 (what it gives). "just put it down: no points" → it gives 5, copy fixed. Strict table "loosening: instant" → "asks first" (it does).
  - New-rilo celebration → skipped after the day summary/sessions → shows. The +500 "plan fits" bonus paid every week → step-down only, once.
  - "delete all my data" → left the picked apps, app names and usage in the App Group → wiped too, shields come down.
  - Daily chat check-in → +5 xp every time it was opened with nothing to ask → only when he asked. Facts: saving an empty one didn't forget it, editing left the old one to come back → fixed. ✕ on a suggestion kept it hidden 7 days → really forgotten. 4th "your own reason" was silently dropped → says "that's 3. tap one off".
  - Plan editor: an end before the start → dropped. Plan tab now reloads Calendar/Reminders when you come back to Rilo.
  - Night check-in card said "he asks at 9pm" with notifications off → says to turn them on. Live Activity said "tap to relock" (it opens Rilo) → "open rilo to relock it".
  Left as is (written down): bedtime/school toggles in strict mode are still instant (needs the pending-change system for schedules); moving a repeating item of your own moves every day it repeats on; dead code nobody can reach (old shield unlock path, old RiloReport-files copy, unused tour branch) left alone; two skins unlocked at once only celebrates the second.
  FlowCheck 307/307, SettingsCheck 27/27, SelfCheck all good. Shot: screenshots/queue/options-limits-daily.png.

- [!] Full bug hunt again
  done when: tapped through every screen on iPhone SE + 15 Pro (every button, sheet, field, tab), fixed anything broken, stuck, cut off, off-center, ugly or confusing. One-line list of fixes.
  blocked: the iPhone SE and 15 Pro size simulators never finish booting on this Mac (tried SE again and the 17e: both hang, same as last night), so every screen was checked on the iPhone 17 only. SE size still needs a look on a real small phone.
  done on the iPhone 17: all 24 main screens screenshotted (screenshots/queue/hunt/), plus every flow tapped through by FlowCheck (309 steps: onboarding, unlock, sessions, plan tab, check-ins, settings). Fixes:
  - open limit card said "2h is only 8 opens… every app gets at least 1" for 3 apps → "about 3 each" (the min-1 line only when there really are fewer opens than apps)
  - connect calendar still said "read-only" → "he only changes something when you ask"
  - day summary said "2h 5m used · 2h 30m goal" (the apps' share, called the goal) → "2h 5m of 2h 30m on your apps"
  - progress said "0 of 1 under" on day one → "first day"
  - nothing else broken, cut off or stuck on the 17; the earlier fixes (keyboard, back buttons, tiles) all still hold.

- [x] Final check + report
  done when: build passes, all FlowCheck tests pass, and a new report at the bottom of QUEUE.md says in simple words: what got fixed, the plan math with a 3h-goal example, what was fake and is now real, what needs Ethan's iPhone ([phone]), what got blocked and why, and the 3 most important things to test first.
  done: Debug + Release build, FlowCheck 309/309 (demo and real), SettingsCheck 27/27, SelfCheck all good. Report below.

## Report Nov 29 (afternoon run)

Branch: queue/1129-1313 (on top of this morning's queue/1129-1017). Nothing pushed. The app builds (Debug and Release), FlowCheck 309/309 in both demo and real Screen Time modes, SettingsCheck 27/27, SelfCheck all good.

**The plan math (3h goal, 2 apps)**
- Your goal is your TOTAL screen time: 3h. About 1h goes to texts, school and music, so the picked apps get **2h together**.
- Daily limit: Instagram + YouTube share 2h. Every unlock counts that 2h down ("1h 32m left today"). Relock early and the rest stays. At 0 both lock; pass only.
- Open limit: 2h = 8 opens of 15 min → **4 each** (3 apps → about 3 each).
- Block time: locked 10:00pm–7:00am and school 8:00am–3:00pm (or the school hours in your calendar). Any other time each unlock is 15 min.
- No more weekly step-down: the plan is the goal from day 1. Change the goal in You and the plan follows it.
- Goal 1h → 30m for the apps (the minimum). Every plan card has a one-line "why".

**What got fixed**
- **Instagram had no block on the daily limit**: daily limit and block time used to leave apps open until the limit ran out, and the Screen Time monitor dropped shields at midnight and after bedtime/school. Now every picked app is shielded on every plan, all the time.
- The plan page only shows the 3 cards and the button (no "you're at ~3h").
- "move my aligners to 10" really moves it, also in Apple Calendar / Reminders. If iOS says no, it moves in Rilo and he says "your calendar still says 9:30pm". "Delete" never deletes anything in your calendar, it only takes it off Rilo's plan for today.
- Strict mode really ends after the days you picked, and you can't get around it by switching plans.
- Lots of small things from the audits: the focus block that never turned off, night check-in tasks that went nowhere, XP you could farm, wrong XP numbers on buttons, "delete all my data" that left your app picks behind.

**What was fake and is now real**
- Rilo's mood, the day's score, XP, the streak, the week bars and the widget compared your picked apps against your WHOLE goal, so almost every day counted as a win. They're now measured against what the apps really get (2h on a 3h goal).
- At midnight the finished day was scored with the NEW day's first minutes. It's now scored with what iOS measured that day.
- "Time I got back" made up a 5h baseline if you never answered. Now there's no number without your answer.
- The saved share image showed different stats than the card on screen. They match now.
- The night check-in's "tomorrow" card promised "apps locked for an hour" / "bedtime moves up" (nothing did that). Now it gives plain tips.
- The full list is under the two audit tasks above.

**Needs your iPhone ([phone])**
- The daily limit's shared pool with the real shield and the Live Activity ("1:31:00 left today").
- Every plan shielding right after "let's do it", and staying shielded overnight.
- Moving a real Calendar event / Reminder from "tell rilo". This box only shows on phones with Apple Intelligence.

**Blocked / your call**
- **iPhone SE / 15 Pro sizes:** those simulators never finish booting on this Mac, so I checked everything on the iPhone 17 only.
- **Calendar permission text** still says "never changes your events". It lives in the Xcode project, so it's a 1-minute change for you; the exact text is in nextsessions/OPEN-ASKS.md.
- **"rilo's pick"** is open limit for everyone. Tell me if it should depend on their answers.
- In strict mode, turning bedtime/school off is still instant.
- Days you never open Rilo leave no gap in the week bars.

**Test these 3 first**
1. Pick the daily limit, then open Instagram. It should be shielded, and after the breathing the timer should say "left today". Then open YouTube and check it shows less time left (same pool).
2. Leave Rilo closed overnight, then try Instagram at 7:30am. It must still be shielded.
3. On the Plan tab, type "move <a calendar event> to 9". It should move in the Calendar app too.

## Tasks (Nov 29 evening: each plan works on its own + real data + real questions)

Rules: Ethan is away. Don't ask questions, make the call and write it down. Never change the mascot, logo, skins art, grass theme, signing, entitlements, bundle IDs or the .xcodeproj. Every task: build, check, commit.

### THE 3 PLANS (FINAL. This replaces every earlier plan rule, including "goal minus 1h")
1. TOTAL SCREEN TIME (daily limit): the user's number (e.g. 3h) is ONE shared pool for ALL their locked apps together. NO per-app limit, NO opens, NO circles, NO "15 min each", NO 15-minute timer anywhere. Apps are always shielded; unlocking (shield -> open rilo -> breathing -> open) starts a session that counts down the POOL ("2h 41m left today"). Relock early = unused time stays in the pool. Pool hits 0 -> every locked app locks; emergency pass rules apply. Home app cards say "2h 41m left today · all your apps together". Optional: user can set per-app caps in settings, off by default.
2. OPENS: X opens per app, 15 min each, half-open rules, circles. This is the ONLY plan with opens, circles or a 15-minute timer.
3. BLOCK TIME: locked fully during set windows (bedtime 10:00pm-7:00am default, school hours from calendar or weekdays 8:00am-3:00pm), editable. Outside windows apps are still shielded; unlocking gives a 15 min session, unlimited times. Card shows the real times.
Whatever plan the user picks in onboarding is the plan that actually runs. Switching plans in settings fully switches (no leftover opens/timers from the old plan).

### Tasks
- [phone] The picked plan is the plan that runs
  done when: you found why Ethan picked total screen time (3h) but Home showed "6 opens left · 15 min each" and a 15-min timer, and fixed it. FlowCheck tests for EACH plan: pick it in onboarding -> saved plan type is correct -> Home shows the right thing (pool / opens / windows) -> unlock gives the right session (pool countdown / 15 min open / 15 min outside windows) -> nothing from the other plans shows. Also test switching plans in settings both ways. Mark [phone] for the shield parts.
  WHY: on the onboarding plan page, swiping to a card only SHOWED it. Only a tap on the card picked it, and the card's "tap to pick" was cut off at the bottom. So you could swipe to daily limit, press "let's do it", and Rilo's default (open limit, 6 opens · 15 min) kept running.
  FIX: in onboarding the card on screen IS the plan (swiping picks it). Rilo re-building his opens (going back in onboarding, the goal stepper) no longer turns a daily/block time plan back into opens. Switching plans fully switches: a running session from the old plan ends right away, no carry-on. Opens are always 15 min each (Rilo's plan used to make some 10 min).
  TESTS: FlowCheck "the picked plan is the plan that runs": each of the 3 plans picked -> saved -> Home line -> unlock session -> nothing from the other plans, plus switching opens<->daily<->block time. 343 passed, 0 failed.

- [phone] Total screen time plan works exactly like THE 3 PLANS #1
  done when: no opens/circles/15-min timer anywhere with this plan (Home, session bar, unlock screens, Live Activity, shield text, monitor). Session bar, Home and Live Activity all count down the same pool end date. Pool at 0 locks everything. FlowCheck tests.
  FIXED: the pool is now the user's own number (3h = 3h a day for all locked apps together). The old "goal minus 1h for texts, school and music" is gone everywhere (plan card, You tab, Progress). The Live Activity never shows opens circles on a pool session. Checked: Home, unlock screen, timer note, shield text ("open rilo", no opens) and the monitor have no opens or 15-min timer on this plan. Session bar, Home and Live Activity all count to the same end time.
  DECIDED: optional per-app caps were NOT added (they're optional and off by default; adding them is a new feature). Written down for later.
  TESTS: FlowCheck "plan rules" + new checks (one end date, no opens/15 min anywhere, pool at 0 locks every app). 344 passed. Needs the phone: the shield staying up and the Live Activity countdown.

- [phone] Opens plan and block time plan each work on their own
  done when: opens plan = opens + circles + 15 min sessions + half-open rules; block time = fully locked inside windows (emergency pass only), 15 min sessions outside. FlowCheck tests for each.
  RESULT: both already worked once task 1's fixes were in; no app code changed here. New FlowCheck sections "opens plan on its own" (opens + circles on Home, 15 min open, relock by half = ½ open, past half = 1, none left = locked with pass only) and "block time plan on its own" (10:00pm-7:00am + school presets, the card shows the real times, 3 unlocks in a row are each 15 min with no opens counted, inside a window "unlock" does nothing, the shield is up and only the pass gets in). 356 passed. Needs the phone: the real bedtime/school shield.

- [x] Plan cards fit on screen
  done when: on the onboarding plan page, the total screen time card is no longer cut off at the top/bottom. Shorten its text (title + one short line + the number) so all 3 cards are the same size and fully visible on iPhone SE and 15 Pro.
  FIXED: each card is now just: (rilo's pick tag), icon, title, the big number, one short line, "✓ on / edit". The daily card is renamed "total screen time" and says "3h a day" / "all your apps together. then they lock till tomorrow." Opens: "3 opens a day" / "per app, 15 min each." Block time: "10:00pm-7:00am" / "+ school 8:00am-3:00pm. other times: 15 min unlocks." Cards are shorter (282pt, all the same), and the top/bottom border is no longer clipped. On a small phone (under 700pt, like the SE) Rilo above the cards is drawn smaller so everything fits.
  NOTE: checked by screenshot on the iPhone 17 (about the same size as a 15 Pro). The SE simulator still never finishes starting on this Mac, so the SE fit is worked out on paper, not seen. Worth a quick look on a small phone.

- [phone] "tell rilo what to change" does exactly what the user says
  done when: "remove change aligners at 9:30pm" removes THAT one (the user gave the time, so no "which one?"). Matching uses the title AND any time/day the user mentions; Rilo only asks "which one?" if two items still match after that. Remove deletes the item in Rilo and, if it came from Apple Calendar/Reminders, deletes that same event/reminder there too (with a one-time confirm). Moving edits in place, never duplicates. Also clean up: if the same item shows twice (calendar + rilo copy, or a leftover from the old move bug), show it once. FlowCheck tests: remove with a time, remove with no time and two matches -> asks, move -> one item at the new time.
  FIXED: Rilo now reads a time in what you say ("at 9:30pm", "the 12:30 aligners") and only looks at items at that time, so "remove change aligners at 9:30pm" removes that one with no "which one?". He only asks "which one?" if two items still match after that. Remove now deletes the event/reminder in Apple Calendar/Reminders too: the first time he asks "change aligners is in your reminders. delete it there too?", and after one yes he just does it. If iOS won't let him, he takes it off Rilo's plan and says so. Moving edits in place (no copies). Anything showing twice at the same time (two calendars, a leftover copy) shows once.
  TESTS: remove with a time, remove with no time and 2 matches (asks), move with a time (one item at the new time), "the 12:30 aligners", a time that matches nothing, duplicates show once, the one-time "delete it there too?" yes, then a calendar delete with no asking. 364 passed.
  NOTE for Ethan: the Calendar permission text in Info.plist still says Rilo never changes your events. Now he moves AND deletes them (only when you tell him), so that text needs updating by hand in Xcode (I'm not allowed to touch Info.plist). Needs the phone: deleting in the real Calendar and Reminders apps.

- [x] Chat + check-in questions are real questions that make sense
  done when: you read EVERY question, follow-up and opener Rilo can say in chat and check-in. Every one is a clear, specific question a 13-year-old instantly gets, about what they just said. Rilo never adds facts the user didn't say (no made-up days/times/places). No statements pretending to be questions ("try me..."). Quick-reply chips only appear when they are answers to the question on screen. Write the full final list of questions + chips under this task.
  FIXED: "what sport or workout do you like?" had hobby chips (gaming, reading...) that don't answer it; now it has sport chips. "anything else you're into?" (yes/no shape, with hobby chips) is now "what else are you into?". The chat said "got it. nice. what else...?" (two reactions); now one. The goal question no longer puts their goal in quotes. The no-model chat line "got it. tell me something you're into and i'll remember it." (an order, not a question) is now "got it. what's something you're into?". Night: "anything on tomorrow?" -> "what do you have going on tomorrow?". Plan-my-day: "when are you free from?" -> "when are you free today?", "when's bed?" -> "what time do you go to bed?", chip "my thing" -> "a hobby". Rilo never adds facts: model reactions with days/times/people they didn't say are still thrown out (FlowCheck).
  THE FULL LIST (chips in brackets; none = type it):
  CHAT
  - opener: what's something you're into right now? [basketball, soccer, gym, gaming, drawing, music, coding, reading]
  - after "idk": what do you do when you're not on your phone? [same hobby chips]
  - after a check-in: what else are you into lately? [same hobby chips]
  - when a chain ends: what else are you into? (after an answer: "got it. what else are you into?") [same hobby chips]
  - soccer/basketball/football/baseball/volleyball/hockey: "nice, <sport>." do you play on a team or just for fun? [on a team, just for fun] -> what position do you play? [that sport's positions] -> how often do you play? [once a week, a few times a week, every day]
  - guitar/piano/drums/music/singing: how long have you been doing <it>? [just started, a few months, a year or more] -> do you learn songs or make your own? [learn songs, make my own, both]
  - drawing/painting/art: do you draw on paper or on a tablet? [paper, tablet, both] -> what do you like to draw most? [none]
  - gym/running/workout/lifting: how many days a week do you go? [1-2, 3-4, 5 or more] -> are you training for something? [a sport, just to get fit, not really]
  - coding: what are you building right now? [none] -> what language do you code in? [python, swift, javascript, something else]
  - reading: what kind of books do you like? [fantasy, mystery, true stories, comics]
  - gaming: what game are you playing the most? [none]
  - making videos: what kind of videos do you make? [none]
  - anything else they name: how often do you get to do <it>? [once a week, a few times a week, every day]
  - a goal they name: what's one small thing you could do today for <goal>? [none]
  CHECK-IN (one at a time, never repeated)
  - what do you like doing when you're not on your phone? [hobby tiles] / what's a new hobby you want to try? / what's something you're really good at? / what did you love doing as a kid? / what would you do with a totally free saturday? [hobby tiles]
  - what's one thing you want to get done this week? / what do you want to get better at this year? / why do you want less screen time? [their reasons] / what's one thing you keep putting off?
  - what grade are you in? / what's your hardest class right now? / what test or project do you have coming up? / when do you usually do homework?
  - do you play on a team? [yes, no] / what days do you have practice or lessons? / what sport or workout do you like? [basketball, soccer, football, baseball, tennis, gym, running]
  - who do you like hanging out with most? / when do you usually see your friends? / what do you like doing with your family?
  - when do you scroll the most? [scroll times] / what usually makes you pick up your phone? / which app is the hardest to put down? / how do you feel after scrolling for a long time?
  - what time do you usually fall asleep? / do you scroll in bed? [yes, no] / how many hours of sleep do you usually get?
  - what do you wish you had more time for? [hobby tiles] / if you got an extra hour today, what would you do? / what's something you used to do and miss? / what's something you want to learn?
  - follow-ups from their answer: do you have a hoop at home? / can you practice <sport> at home? [yes, no]; what do you want to get better at in <sport>?; what song are you learning right now? / what are you learning on <instrument> right now?; how many days a week do you do <workout>?; what do you like to make the most?; what are you reading right now?; what kind of videos do you make?; what are you building right now?; what's your favorite game right now?; what's the best thing you can cook?; how often do you get to do <it>?; what's one small thing you could do for that this week?; what usually makes you pick up your phone then?; what time do you want to be asleep by?; what would make that class easier?
  NIGHT CHECK-IN: how'd today go? / what do you have going on tomorrow?
  FIRST WEEK: what are you working toward right now? / want me to plan around practice and tests? [connect it] / when are you in school? [8-3, 8:30-3:30, 9-4] / when do you scroll the most? [scroll times] / what else are you into? [music, cooking, drawing, gaming, being outside, coding]

- [x] Agent audit: all data real, every option works
  done when: subagents (Agent tool) audited the whole app in parallel by area (onboarding, Home, plans/limits/sessions, unlock flow, Plan tab, Progress, skins, You/settings, what rilo knows, chat/check-in, Live Activity/widget, report extension). Every number, name, app, time and sentence comes from the user's real data or shows an honest empty state; every button/toggle/setting really does what it says. Fix what's wrong. One-line list per area under this task.
  HOW: 6 read-only subagents in parallel (2 areas each) reported ~45 findings; I fixed the small clear ones, the rest are in nextsessions/OPEN-ASKS.md. 369 FlowCheck checks pass (new "audit fixes" section).
  - onboarding: swiping onto block time turned bedtime+school on and they stayed on after picking another plan -> leaving block time now turns off what IT turned on (your own bedtime stays). About-you multi-pick has no skip (open ask).
  - Home: "BEFORE IN THE MORNING" label -> "BEFORE YOU USUALLY SCROLL". Strict pop-up said "no half opens, no borrowing" on every plan -> right words per plan. Block time card minutes number: open ask.
  - plans/limits/sessions: open limit had a "minutes per open" stepper (20 min) -> removed, always 15 min each. Daily pool timer showed "161:00 left" -> "2:41:00 left today".
  - unlock flow: unlocking the SAME app again mid-session restarted it for free -> the running one is charged first. Locked screen in strict at bedtime said "locked for the rest of the day" + "opens again at 7am" -> bedtime/school/focus title.
  - Plan tab: reminders with no time showed "at 12:00am" in "which one?" -> "(no time)". New item "ends" toggle saved no end -> an hour after start.
  - Progress: XP bar sat at ~95% at every level past 10 -> progress inside the level. Week bars after skipped days + 30-day cap: open asks.
  - skins: clean.
  - You/settings: strict card said "no borrowing" but borrowing only exists IN strict -> "one pass a day" + table row fixed. Block time summary said "locked at set times" with none set -> "pick your locked hours". Strict guards on bedtime/school toggles + goal: open ask.
  - what rilo knows: "idk"/"nothing" saved as facts -> not saved. "keeps putting off: running" turned on running -> not for put-off/miss/as-a-kid. "every night lol" to "do you scroll in bed?" saved "doesn't scroll in bed" -> saved in their words. "building" chip landed in other -> building tile. Hidden extra goals / scroll times: open ask.
  - chat/check-in: word matching found hobbies inside other words ("using" -> music, "happy" -> build something, "football" -> basketball) -> whole words only. Night check-in saved model facts unchecked -> only facts made of their own words.
  - Live Activity/widget: pool Live Activity said the one app's name -> "all your apps". Widget preview + daily plan could show "3 opens left" -> opens only on the opens plan; "opens left across your apps". Blank widget line with no goal -> "open rilo to set a goal."
  - report/shield extensions: in-app + extension shield said "no opens left. fresh ones at midnight." when the daily pool ran out -> "that's your time for today. back at midnight."; opens line only on the opens plan. Old "minus 1h for texts, school and music" math removed from the code.

- [phone] Home screen time card is labeled
  done when: the big Home card (e.g. "4h 34m of 4h today") has a small label "total screen time" so it's clear it's the whole phone's screen time vs the goal, not the locked apps' pool. Fits on iPhone SE.
  DONE: the real card (iOS draws "4h 34m of 4h today", only with real Screen Time) now has a small "TOTAL SCREEN TIME" label on top, in the same style as "DO THIS INSTEAD". VoiceOver says "total screen time, ..." (and no longer "of 0m" with no goal). When that card can't show (simulator, or the report not installed), Rilo's own card shows instead; it only counts the locked apps, so it's labeled "YOUR LOCKED APPS" to stay honest. A one-line label is small, so it fits on an SE. Needs the phone to see the real card.

- [phone] Live Activity looks like Rilo and says the right thing
  done when: the lock screen Live Activity is no longer a yellow box saying "your app" with the panda half off the left edge and no timer. It must: use Rilo's cream background (set activityBackgroundTint explicitly + match in the view, never system yellow), dark green fredoka text, the panda fully inside the card on the left with padding, the REAL app name (e.g. "instagram", never "your app"; if the name can't be known, "your locked apps"), and the right countdown for the plan: total screen time -> pool left ("2h 41m left today"), opens -> this open's time left + opens left, block time -> session time left. Countdown uses the same end date as the app (Text(timerInterval:)), no "..." truncation. Dynamic Island compact/minimal/expanded match. Also check what shows inside the "Allow Live Activities?" preview (it renders the activity itself), it must look right there too. Mark [phone].
  WHY IT BROKE: the countdown was glued to " left" with .fixedSize(). iOS gives a countdown a LOT of room, so the row got wider than the card: the panda got pushed off the left edge and the timer off the right. The "your app" came from the fallback when Rilo doesn't know the app's name (Apple never tells Rilo it; only a name you typed for that app).
  FIXED: the card is Rilo's cream, set both as the Live Activity tint AND as the view's own background (so the "Allow Live Activities?" preview and the lock screen can't show system yellow). Panda 54pt fully inside on the left with padding. Dark green Fredoka text (loaded from the app's own fonts; rounded system font if iOS can't load it). Title = the real app name, or "your locked apps" (never "your app"). The countdown gets its own line (no "..."), drawn by iOS to the same end time as the app. The line under it depends on the plan: total screen time "left today · all your apps together"; opens: circles + "left on this open"; block time "left, then it locks again". Dynamic Island compact/expanded/minimal use the same pieces.
  NOT SEEN: the simulator here runs without a screen, so its screenshots don't draw Live Activities or the Dynamic Island. Debug flags to look on a phone/simulator: -liveactivity [-lakind daily|free] [-laname none].

- [x] Final check + report
  RESULT: build passes (the CLAUDE.md command), FlowCheck 369 passed, 0 failed. Report below.
  done when: build passes, all FlowCheck tests pass, and a new report at the bottom of QUEUE.md says in simple words: what got fixed, how each of the 3 plans works now (one line each), what needs Ethan's iPhone ([phone]), what got blocked and why, and the 3 most important things to test first.


## Report Nov 29 (evening)
Branch: queue/1129-1637 (on top of queue/1129-1313). Nothing pushed. Build passes, all 369 FlowCheck checks pass.

**What got fixed**
- **The big one:** you picked total screen time but got opens. On the plan page, swiping to a card only showed it; you had to tap the card, and the "tap to pick" was cut off. Now the card on screen in onboarding IS your plan.
- Switching plans fully switches: the old plan's timer ends, nothing carries over, and bedtime/school that block time turned on go off again.
- Total screen time is now your own number (3h = 3h for all your locked apps). The old "minus 1h for texts, school and music" is gone.
- Plan cards are shorter and fit: title, big number, one line.
- "tell rilo": "remove change aligners at 9:30pm" removes that one. Remove also deletes it in Calendar/Reminders, after asking once. Anything showing twice shows once.
- Chat/check-in questions: chips now always answer the question, no orders pretending to be questions, and Rilo stops "hearing" hobbies inside other words ("using" was turning into music).
- Audit: about 20 small fixes. The biggest: unlocking the same app again was a free reset; the lock screen said "no opens left" on total screen time; the XP bar sat almost full; the Live Activity named one app on the shared pool. The full list is under the audit task.

**How each plan works now**
1. **Total screen time:** one pool (your number) for all locked apps. Every unlock counts it down ("2h 41m left today"). Relocking early keeps the rest. At 0, everything locks till midnight (pass only). No opens, no circles, no 15-min timer.
2. **Opens:** X opens per app, 15 min each, circles. Leaving by half costs ½, longer costs 1.
3. **Block time:** fully locked at bedtime (10pm-7am) and school hours (pass only). Any other time, every unlock is 15 min, as many as you want.

**Needs your iPhone [phone]**
- The new Live Activity look (cream card, panda inside, real name, countdown per plan). The simulator here can't draw it.
- The "TOTAL SCREEN TIME" label on Home's real card (iOS only draws that card on a phone).
- Picking each plan and seeing the real shield behave (tasks 1-3).
- The Live Activity counting down the pool.
- Deleting an event/reminder in the real Calendar and Reminders apps.

**Blocked / your call**
- iPhone SE: the SE simulator still never finishes starting on this Mac. The plan page shrinks Rilo on small screens so it should fit, but I couldn't see it. Please check on a small phone.
- Calendar permission text: the new wording is in nextsessions/OPEN-ASKS.md ("only changes an event when you ask it to"), and it covers deletes too. It's a 1-minute change in Xcode.
- Optional per-app caps for total screen time: not built (optional, off by default).
- Bigger audit items (week bars after skipped days, the 30-day cap, strict mode on bedtime toggles, the midnight bedtime reset, widget vs Home numbers) are written up in nextsessions/OPEN-ASKS.md.

**Test these 3 first**
1. Start over, go through onboarding, swipe to "total screen time" and press "let's do it". Home must say "3h left today · all your apps together" (no opens), and unlocking Instagram must count that down.
2. Swipe to block time in onboarding, then back to total screen time. At 10pm your apps must NOT lock for bedtime.
3. On the Plan tab, type "remove <a reminder> at <its time>". Say yes once, and it should be gone from the Reminders app too.

## Tasks (Nov 29 night: total screen time = REAL phone screen time, relock, plan edits)

Rules: Ethan is away. Don't ask questions, make the call and write it down. Never change the mascot, logo, skins art, grass theme, signing, entitlements, bundle IDs or the .xcodeproj. Every task: build, check, commit. Be honest in the report about what iOS does and doesn't allow.

### FINAL RULE for the total screen time plan (replaces the "pool for locked apps" idea)
The number the user picks (e.g. 4h) is their goal for their WHOLE PHONE's real screen time (same number as Home's TOTAL SCREEN TIME card). Time left = goal minus their real total screen time today. Example: goal 4h, phone shows 30m used -> "3h 30m left today". If they're already over (5h 54m of 4h) -> 0 left -> all locked apps are locked, only emergency passes work. Every place that shows time left (Home app cards, session bar, Live Activity, unlock screens, relock toast) shows this SAME number. The "1h 30m" pool must be gone everywhere.
Opens plan: shows opens left. Block time plan: shows locked / unlocked + the window times. Each plan only ever shows its own thing.

### Tasks
- [x] Find where "1h 30m" comes from and kill it
  done when: you found why a 4h total screen time plan showed "1h 30m left today" on every app, the session bar and the toast, explained it in one line under this task, and removed that logic completely. FlowCheck test: 4h plan never shows 1h 30m.
  WHY: "time left" was 4h minus the time iOS counted on your PICKED apps only, counted from midnight (including time before you picked the plan), so 2h 30m of Instagram/TikTok earlier that day made it "1h 30m left" everywhere. That "picked apps pool" (dailyPoolUsed) is gone: time left is now your number minus the WHOLE phone's screen time (totalUsedToday), one line (dailyLeftText) for every screen. FlowCheck: "4h plan, 2h 30m on the picked apps: never 1h 30m", "phone at 30m → 3h 30m left", "5h 54m of 4h → all locked, pass only".

- [phone] Total screen time plan uses REAL total screen time
  done when: time left = goal - real total phone screen time today, everywhere (same source as Home's TOTAL SCREEN TIME card). When real total screen time reaches the goal, every locked app locks (RiloActivityMonitor threshold event on ALL activity / all categories at the goal, not just the picked apps), even if Rilo isn't open. Already over goal = locked right away, emergency passes only. HONEST NOTE: iOS may not let the main app read the exact total number live (it lives in the report extension). If so: use DeviceActivity threshold events every 5 minutes of total usage to keep a "used so far" number in the App Group, show "about Xh Ym left today", and have the report extension draw the exact number wherever it can. Write exactly what you did and why under this task. Mark [phone].
  WHAT I DID: iOS does NOT let Rilo read the exact total (only the report extension can draw it, and it can't send it back). So: (1) Home shows a one-time card "COUNT YOUR WHOLE PHONE": tap it, tick "All Apps & Categories" in Apple's picker, done. That's only counted, never locked. (2) The background monitor now gets an iOS event every 5 minutes of WHOLE-PHONE screen time (every 15 after 8h, up to 16h) and saves "used so far" in the App Group. (3) There's one more event at your number: when the whole phone reaches it, every picked app locks, even with Rilo closed. If you're already over, iOS fires it right away (it counts earlier usage), so they lock at once and only passes work. (4) Time left = your number minus that "used so far", plus any Rilo unlock that ended since the last 5-minute mark. It's never below what Rilo timed itself. It reads "about 3h 30m left today" on a real phone because iOS counts in 5-minute steps. Home's TOTAL SCREEN TIME card still draws the exact number. Until you tick All Apps, Rilo falls back to counting just your picked apps (the card asks you to fix that). Simulator can't run real Screen Time, so the card and events need your iPhone.

- [phone] Relock keeps the right time
  done when: unlocking at 1h 30m left, using it 2 minutes, then relocking shows "1h 28m left today" (not back to 1h 30m), and the next unlock starts from 1h 28m. Session bar, Home, Live Activity and toast all agree. Same check for the opens plan (relock = half/full open used). FlowCheck tests. Mark [phone].
  DONE: FlowCheck now proves it: at 1h 30m left, unlock, use 2 min, relock → 1h 28m on Home, the toast and both apps, and the next unlock runs 1h 28m. The session bar and Live Activity count to the same end time. On a real phone (iOS counts every 5 min) a 2-min unlock counts right away and isn't counted twice when the next mark comes. Opens relock (half/full open) was already covered by tests and still passes. Also fixed the demo -savednote toast, which said "half an open" on the total screen time plan. Needs your iPhone for the real iOS counting.

- [x] Each plan shows only its own thing
  done when: total screen time plan -> Home app cards say "3h 30m left today · total screen time" (no opens, no 15 min). Opens plan -> opens + circles + "15 min each". Block time -> "locked till 7:00am" or "open · locks at 10:00pm". Switching plans in "your plan" changes all of it instantly. FlowCheck test per plan.
  DONE: Total screen time → "3h 30m left today · total screen time" (no opens, no 15 min). Opens → circles + "2 opens left · 15 min each". Block time → "open · locks at 10:00pm" outside the window, "locked till 7:00am" inside it (bedtime used to say "unlocks at"). Switching plans changes Home right away. FlowCheck has a test for each plan and for each switch.

- [phone] Plan tab: edit and add actually work
  done when: on the Plan tab, tapping "edit" then any item (including ones with the calendar icon) opens an editor where you can change the title, start and end time, or delete it, and saving really changes it (in Apple Calendar/Reminders too if it came from there, same item, no duplicates). "add something" opens the same editor and adds a new item. Calendar items say "from your calendar" in the editor so it's clear where the change goes. FlowCheck tests for edit, delete, add.
  DONE: in edit mode, tapping ANY item opens the editor, including calendar and reminder items (before, only your own items did anything). Calendar/reminder items show "from your calendar" / "from your reminders" and "changes here change it in your calendar too." Save changes the SAME event or reminder in Apple Calendar/Reminders (title, start, end; for a repeating event only today's one changes), no copy. If iOS refuses, Rilo changes his own plan for today and says so. Delete works on every row (trash button) and in the editor. "add something" uses the same editor. FlowCheck tests cover editing and deleting a calendar event, editing and deleting a reminder, the "calendar said no" case, and adding/editing/deleting your own item. Needs your iPhone to prove real Calendar/Reminders writes.

- [x] Final check + report
  done when: build passes, all FlowCheck tests pass, and a new report at the bottom of QUEUE.md says in simple words: what got fixed, where the 1h 30m came from, exactly how total screen time time-left is calculated now and what iOS limits there are, what needs Ethan's iPhone ([phone]), what got blocked, and the 3 most important things to test first.
  DONE: build passes, FlowCheck 392 ok, all passed. Report below.

## Report Nov 29 (night)

Branch: queue/1129-2029 (on top of queue/1129-1637). Nothing pushed. Build passes, FlowCheck: 392 checks, all passed.

**Where the "1h 30m" came from.** "Time left" was your number minus the time iOS counted on your PICKED apps only, counted from midnight. So 2h 30m of Instagram/TikTok earlier in the day turned a 4h plan into "1h 30m left" on every app, the session bar and the toast. That logic is gone.

**How time left works now (total screen time plan).** Time left = your number minus your whole phone's real screen time today. Example: 4h plan, phone at 30m → "about 3h 30m left today · total screen time". Home's app cards, the session bar, the Live Activity, the unlock screens and the relock toast all use this one number.

**What iOS allows (honest version).**
- Rilo can't read the exact total screen time number. Only the report extension can draw it (that's Home's TOTAL SCREEN TIME card), and it isn't allowed to send it back.
- What Rilo CAN do: ask iOS to tap the background monitor on the shoulder every 5 minutes of screen time ("at least 35m now"). Rilo saves that number, which is why the app says "about".
- iOS has no "every app" option for this. So Home shows a one-time card, "COUNT YOUR WHOLE PHONE": tap it, tick "All Apps & Categories", done. That's only counted, never locked. Until you do it, Rilo counts just your picked apps.
- At your number, iOS tells the monitor and every picked app locks, even with Rilo closed. If you're already over, they lock right away and only emergency passes work.
- A 2-minute unlock counts right away, without waiting for the next 5-minute tap.

**What got fixed**
1. The 1h 30m: explained above, and removed.
2. Total screen time uses the whole phone (the 5-minute counts, the lock at your number, the "count your whole phone" card).
3. Relock keeps the right time: 1h 30m left, use 2 min, relock → 1h 28m everywhere, and the next unlock starts at 1h 28m.
4. Each plan shows only its own thing:
   - Total screen time: "3h 30m left today · total screen time".
   - Opens: circles plus "2 opens left · 15 min each".
   - Block time: "open · locks at 10:00pm" or "locked till 7:00am".
   - Switching plans changes Home instantly.
5. Plan tab: in edit mode, tap any item, including calendar and reminder ones. You can change the title, start and end, or delete it. Saving changes the same item in Apple Calendar/Reminders (no copies). The editor says "from your calendar" so you know where the change goes. "add something" uses the same editor.

**Needs your iPhone ([phone])**
- The whole-phone counting and the lock at your number.
- The "count your whole phone" card (the simulator can't run real Screen Time).
- The relock numbers on a real phone.
- Calendar/Reminders edits in the real apps.

**Blocked:** nothing.

**Test these 3 first**
1. Pick total screen time at 4h. On Home, tap "COUNT YOUR WHOLE PHONE", tick "All Apps & Categories", done. Within a few minutes the apps should say "about Xh Ym left today", where X+Y ≈ 4h minus the number on the TOTAL SCREEN TIME card.
2. Unlock Instagram, use it 2 minutes, relock. The toast and Home should both show 2 minutes less than before. Unlock again: the timer should start from that number.
3. Plan tab → edit → tap a calendar event, change its time and save. It should move in Apple Calendar too, with only one copy.

## Tasks (Nov 29 late: blocked-apps limit, life-math page, wording pass on EVERYTHING)

Rules: Ethan is away. Don't ask questions, make the call and write it down. Never change the mascot, logo, skins art, grass theme, signing, entitlements, bundle IDs or the .xcodeproj. Every task: build, check, commit.

### FINAL RULE: the limit is for the BLOCKED APPS ONLY (replaces every "whole phone" rule)
- The number the user sets is a COMBINED daily limit for their blocked apps together (e.g. 3h on Instagram + YouTube + Netflix together). It is NOT their whole-phone screen time. Say this clearly everywhere.
- Time left = limit minus real time spent on the blocked apps today (from the monitor's usage events). Same number everywhere: app cards ("1h 12m left today · your apps together"), session bar, Live Activity, unlock screens, toasts. Hits 0 -> all blocked apps lock (emergency pass rules). Relock keeps the real number.
- Home's TOTAL SCREEN TIME card shows the whole phone's real screen time as info only: "6h 54m today" (NO "of Xh" goal on it). Right under it, one line: "your blocked apps: 1h 12m left of 3h".
- Remove the "count your whole phone" card and the All Apps picker step completely.
- Opens plan and block time plan unchanged (each shows only its own thing).

### Tasks
- [phone] Blocked-apps limit everywhere
  done when: everything in the FINAL RULE above is true. Every number checked with FlowCheck: limit 3h, 2h used on blocked apps -> "1h left" everywhere; 0 left -> all blocked apps locked; relock after 2 min -> 2 min less; other plans unaffected. The "count your whole phone" card and picker step are gone. Mark [phone] for the monitor/shield parts.
  did: the background monitor now counts ONLY your blocked apps (a mark every 5 min + the lock at your number); the "count your whole phone" card and its picker are deleted. Every screen says "Xh left today · your apps together" (app cards, session bar, Live Activity, toast). Home's TOTAL SCREEN TIME card (real phone) now shows just "6h 54m today", no goal, with "your blocked apps: 1h 12m left of 3h" under it. Decided: the plan card is renamed "daily limit" (calling it "total screen time" would sound like the whole phone). Also fixed: after 10pm, block time forgot "locks at 1:25am" for a bedtime after midnight. FlowCheck: 3h limit + 2h used -> "1h left" on every app and the unlock; 50m+70m on two apps -> 1h left; 3h used -> all locked, pass only; relock 2 min -> 2 min less; opens/block time checks unchanged. 394 ok, all passed. Shot: screenshots/queue/blocked-apps-home.png. Phone: the monitor counting and the TOTAL SCREEN TIME card.

- [x] Onboarding asks the right question for the limit
  done when: the onboarding goal/plan step clearly asks about the BLOCKED apps, e.g. title "how much time on your blocked apps?" + sub "all of them together, per day". Rilo suggests a number based on their estimate (about half of what they said, rounded to 30m, min 30m) and they can change it. The total screen time plan card says "3h a day on your blocked apps, all together. then they lock till tomorrow." Nothing in onboarding implies it limits the whole phone. Same number is what the plan actually uses.
  did: the goal page now says "how much time on your blocked apps?" / "all of them together, per day. rilo suggests 2h 30m." The slider starts at Rilo's pick (half the estimate, rounded to 30m, min 30m) and goes up to their estimate; the button says "that's my limit". The plan card says "daily limit · 3h a day · your blocked apps, all together. then they lock till tomorrow." FlowCheck: the suggestion math for every estimate; picking 3h -> the daily limit runs 180 min with that exact text. All passed. Shots: screenshots/queue/onb-limit-question.png, onb-plan-daily.png.

- [x] New onboarding page: what your screen time adds up to
  done when: right after the "what's your screen time right now?" estimate, a new page shows the real math from their pick. Use the middle of their range: under 2h -> 1.5h, 2-4h -> 3h, 4-6h -> 5h, 6-8h -> 7h, 8h+ -> 9h. Show: big "7 hours a day" then "that's 106 days a year on your phone" (hours x 365 / 24, rounded) and "about 44% of your waking hours" (hours / 16 awake hours). A simple visual that matches the number exactly: a 365-dot year grid with that many days filled in (or a 16-block day bar with the waking-hours share filled). Rilo (let-down mood) says one short line like "that's a lot of life. let's get some back." Every number must be the real math for their pick, no made-up stats. One continue button. Fits on iPhone SE.
  did: new page between the estimate and the limit question. Big "5 hours a day", "that's 76 days a year on your phone", "about 31% of your waking hours", a 365-dot year with exactly that many days orange, let-down Rilo saying "that's a lot of life. let's get some back.", one continue button. Math: hours from the middle of their pick (1.5/3/5/7/9) -> days = hours x 365 / 24 rounded (23/46/76/106/137), waking % = hours / 16 (9/19/31/44/56%). Back goes to the estimate; the limit page's back comes here. FlowCheck checks every pick's numbers + the back/forward order. Fits on iPhone SE. Shots: screenshots/queue/onb-life-math.png, onb-life-math-se.png.

- [x] Wording pass: every screen, short and clear
  done when: you (use subagents, one per area) read EVERY line of text a user can see: onboarding (every page incl. notifications ask, permission, plan, estimate, life math), Home, unlock flow + emergency pass, shield, Live Activity, Plan tab, Progress, skins, You/settings, what rilo knows, chat/check-in, every toast and empty state. Rewrite anything confusing, long or weird into short, plain, lowercase Rilo voice a 13-year-old instantly gets. Every Rilo line must make sense for that exact screen (example: the notifications ask page should say WHY in one line, like "so i can tell you when your time's almost up"). Cut words wherever possible. List every line you changed (old -> new) under this task.
  did: 4 agents read every user-facing line (onboarding, home+unlock+shield+live activity, plan+progress+skins, you+chat). 141 lines changed, all build + FlowCheck pass. Biggest: notifications page now says why ("so i can bring you back here when an app's locked." Decided against "when your time's almost up" because Rilo doesn't send that notification); lock lines everywhere say "locked till 7:00am"; daily limit lines say "your apps' time is up", never the whole phone; creator mode no longer says "web demo"/"daily goal"; plan reasons say "% of your time on these" instead of "% of your screen time". Also fixed a FlowCheck test that failed on Mondays/Wednesdays (the demo calendar's "basketball practice" made "move practice" a "which one?"; the app was right). Shots: screenshots/queue/wording-notifyask.png, wording-shield.png.
  every line changed (old -> new):
    onboarding + paywall + tour (23):
    - WelcomeView.swift: "your screen-time buddy. i don't just block your apps, i help you figure out what to do instead." -> "your screen-time buddy. i lock your apps and help you find something better to do."
    - NotifyAskView.swift: "this is how i get you back to me when an app's locked." -> "so i can bring you back here when an app's locked."
    - NotifyAskView.swift: "tap “open rilo” on a locked app and i'll send you one tap back here." -> "tap “open rilo” on a locked app and i'll ping you. tap it to unlock."
    - NotifyAskView.swift: "no worries — you can turn them on later in settings." -> "no worries. you can turn them on later in settings."
    - PickAppsView.swift: "pick at least one app to get help with." -> "pick at least one app."
    - PickAppsView.swift: "i'll check in when you open these." -> "these are the apps i'll lock."
    - PermissionView.swift: "i need screen time to put limits on your apps. it stays on your phone." -> "i can't lock your apps without screen time. it all stays on your phone."
    - PermissionView.swift: "screen time isn't on for rilo yet. it's how rilo locks your apps." -> "screen time is still off. try again, or turn it on in settings."
    - YourPlanView.swift: "your limits allow X a day — Y over the Z you picked." -> "your limits allow X a day. that's Y over the Z you picked."
    - PaywallView.swift: "free for 7 days, then it bills. cancel whenever." -> "free for 7 days, then you pay. cancel any time."
    - PaywallView.swift: "it bills today. cancel whenever." -> "you pay today. cancel any time."
    - PaywallView.swift: "waiting on a yes. pro turns on as soon as it goes through." -> "waiting on approval. pro turns on once it goes through."
    - PaywallView+Data.swift: "no half opens, 24 hours to loosen anything" -> "no half opens, and 24 hours to loosen a limit"
    - PaywallView+Data.swift: "the per-app breakdown and your trends" -> "time per app, and your trends"
    - PaywallView+Data.swift: "thirty seconds before bed, and tomorrow is planned" -> "30 seconds before bed to plan tomorrow"
    - PaywallView+Data.swift: "helps with up to 3 apps" -> "locks up to 3 apps"
    - PaywallView+Data.swift: "opens in halves, with the wait and the \"what are you opening this for?\"" -> "a short wait and a \"what for?\" before each open"
    - PaywallView+Data.swift: "your daily goal, your streak and your screen-time number" -> "your limits, your streak and your screen time"
    - PaywallView+Data.swift: "rilo's moods, and a word from him when you go around a limit" -> "rilo's moods, and a word from him when you skip a limit"
    - MeetRiloTourOverlay.swift: "these are your apps, and what's left on each. when one's locked, just open rilo." -> "your blocked apps and what's left today. when they lock, open rilo."
    - MeetRiloTourOverlay.swift: "Do you post a lot?" -> "do you post a lot?"
    - MeetRiloTourOverlay.swift: "level up and you unlock a new me." -> "level up to unlock a new me."
    - ConnectionsView.swift: "rilo plans around what's really on. he only changes something when you ask, and it all stays on your phone." -> "so i can plan around your day. it all stays on your phone."
    home, unlock, emergency pass, shield, live activity, toasts (44):
    - HomeView+Hero.swift: "how today went, then tomorrow gets planned" -> "tell rilo how today went"
    - HomeView+Cards.swift: "pick your apps on the you tab and they show up here." -> "pick apps to block on the you tab."
    - HomeView+Cards.swift: "over your apps' time" -> "over your limit"
    - HomeView+Cards.swift: "\(Int(pct)) percent of your apps' time" -> "\(Int(pct)) percent used"
    - HomeInsteadCard.swift: "you usually reach for your apps \(p.label) -> "you usually scroll \(p.label)
    - HomeView+Notes.swift: "want me to get strict for a week? no half opens, one pass a day, and loosening anything waits 24 hours." -> "want me to go strict for a week? no half opens, 1 pass a day, and loosening takes 24 hours."
    - HomeView+Notes.swift: "want me to get strict for a week? one pass a day, and loosening anything waits 24 hours." -> "want me to go strict for a week? 1 pass a day, and loosening takes 24 hours."
    - CreatorModeView.swift: "focused instagram sessions for posting a video or doing research, with creator time kept separate from your daily goal." -> "instagram time just for posting or research. it doesn\u{2019}t count toward your daily limit."
    - CreatorModeView.swift: "counted separately from your daily goal" -> "doesn\u{2019}t count toward your daily limit"
    - CreatorModeView.swift: "this demo simulates instagram. on iphone, rilo can limit the whole app; it can\u{2019}t see reels or pop up over that screen." -> "just a demo. rilo can lock all of instagram, but can\u{2019}t see reels or pop up inside it."
    - CreatorModeView+Session.swift: "you opened instagram for \(taskLabel). reels can wait. go back to your \(posting ? "video" : "research")." -> "this is for \(taskLabel), not reels."
    - CreatorModeView+Session.swift: "that\u{2019}s two reels tries." -> "that\u{2019}s two tries at reels."
    - CreatorModeView+Session.swift: "rilo is closing instagram in this demo. if you open it again, your usual instagram limits apply." -> "closing instagram. open it again and your usual limits apply."
    - CreatorModeView+Session.swift: "rilo is closing instagram in this demo. your usual instagram limits apply if you open it again." -> "closing instagram. open it again and your usual limits apply."
    - CreatorModeView+Session.swift: "look for ideas with a purpose" -> "find ideas, then get out"
    - CreatorModeView+Session.swift: "this sample screen stands in for instagram. no post or research content is created in rilo." -> "pretend this is instagram. nothing really gets posted."
    - CreatorModeView+Session.swift: "this is a click-through web demo. iphone can limit the whole instagram app, but rilo can\u{2019}t see reels inside it." -> "just a demo. rilo can lock all of instagram, but can\u{2019}t see reels inside it."
    - CheckInView.swift: "it opens again at \(Addons.fmtClock(lock.until))." -> "locked till \(Addons.fmtClock(lock.until))."
    - CheckInView.swift: "your daily limit resets at midnight." -> "it resets at midnight."
    - CheckInView.swift: "it stays blocked." -> "it stays locked today."
    - CheckInView.swift: "it's bedtime. it's locked." -> "it's bedtime."
    - CheckInView.swift: "school hours. it's locked." -> "school hours."
    - CheckInView.swift: "focus block. it's locked." -> "focus time."
    - CheckInView.swift: "that's your time for today." -> "your apps' time is up today."
    - CheckInView.swift: "fresh opens at midnight." -> "new opens at midnight."
    - ShieldView.swift: "bedtime. open again at \(at)" -> "bedtime. locked till \(at)"
    - ShieldView.swift: "school hours. open again at \(at)" -> "school hours. locked till \(at)"
    - ShieldView.swift: "focus block. open again at \(at)" -> "focus time. locked till \(at)"
    - ShieldView.swift: "that's your time for today. back at midnight." : "no opens left. fresh ones at midnight." -> "your apps' time is up. back at midnight." : "no opens left. new ones at midnight."
    - AppOpenView.swift: "this counts down your daily limit. relock early and the rest stays yours." -> "this uses your daily limit. relock early to save the rest."
    - AppOpenView.swift: "always allowed. this one never costs you anything." -> "always allowed. this one's free."
    - AppOpenView.swift: "still half an open — leave before \(JS.num(half)) min and it stays that way." -> "leave before \(JS.num(half)) min and it only costs half an open."
    - InterceptView+Parts.swift: "\(f.goalLeft) min left today — that's all that's between you and losing a \(f.streak)-day streak." -> "\(f.goalLeft) min left before you lose your \(f.streak)-day streak."
    - InterceptView+Parts.swift: "fresh opens at midnight. go do something better." -> "new opens at midnight. go do something fun."
    - InterceptView+Parts.swift: "no opens on this one. the pass still works." -> "no opens on this one. your pass still works."
    - WhyOpenView+Stages.swift: "strict mode: no halves. any session costs a whole open." -> "strict mode: no half opens. this costs a whole one."
    - WhyOpenView+Stages.swift: "half an open left, so this one maxes out at \(WhyOpenView.mins(half))." -> "only half an open left, so \(WhyOpenView.mins(half)) max."
    - LimitsView.swift: "no apps yet. pick some on the you tab and they’ll show up here." -> "no apps yet. pick some on the you tab."
    - LimitsView.swift: "strict mode. loosening anything takes 24 hours." -> "strict mode. easing up takes 24 hours."
    - BypassGuilt.swift: "your plan gets easier than the one you chose." -> "this makes your plan easier."
    - Notifications.swift: "rilo’s asleep. so should you be." -> "rilo’s asleep. you should be too."
    - ShieldConfigurationExtension.swift: " till \(fmtClock(rules.scheduleUntil))" -> ". locked till \(fmtClock(rules.scheduleUntil))"
    - ShieldConfigurationExtension.swift: kind == "focus" ? "focus block" -> kind == "focus" ? "focus time"
    - RiloWidget.swift: "open rilo to set a goal." -> "open rilo to set your limit."
    plan tab, progress, skins (30):
    - PlanView.swift: "nothing planned yet. add something, or connect your calendar and rilo plans around it." -> "nothing planned yet. add something or connect your calendar. rilo plans around it."
    - PlanView.swift: "e.g. “i have practice tuesdays 6-8” or “move homework to 7”. stays on your phone." -> "try “practice tuesdays 6-8” or “move homework to 7”. stays on your phone."
    - PlanView.swift: "changes here change it in your \(calendar/reminders) too." -> "changing it here changes your \(calendar/reminders) too."
    - PlanView.swift: "repeats on (none = just today)" -> "repeats on (leave blank for today only)"
    - PlanView.swift: "change it" (nav title) -> "edit it"
    - PlanCards.swift: a11y "15 minutes more" / "15 minutes less" -> "add 15 minutes" / "take away 15 minutes"
    - StrictCard.swift: "no half opens, one pass a day, 24 hours to loosen anything." -> "no half opens. one pass a day. loosening takes 24 hours."
    - StrictCard.swift: "one pass a day, 24 hours to loosen anything." -> "one pass a day. loosening takes 24 hours."
    - StrictCard.swift: "get through 24 hours first?" -> "wait 24 hours first?"
    - StrictCard.swift: "waiting it out is the one that works — one more day, then it switches itself off, and you can cancel any time. or turn it off now. up to you." -> "wait a day and it turns off by itself. you can cancel any time. or turn it off now. up to you."
    - StrictCard.swift: "pending · tomorrow at \(time)" -> "turns off tomorrow at \(time)"
    - StrictCard.swift: "cancel, keep it on" -> "keep it on"
    - StrictCard.swift: "no end date — it stays on until you turn it off, and that takes 24 hours." -> "no end date. it stays on till you turn it off, which takes 24 hours."
    - StrictCard.swift: "this starts the second you tap. turning it back off takes 24 hours." -> "starts the second you tap. turning it off takes 24 hours."
    - StrictCard.swift: "every session costs a whole one" -> "always a whole one"
    - StrictCard.swift: "the wait before an app opens" -> "wait before an app opens"
    - StrictCard.swift: "your emergency pass works in both. making a limit stricter is instant in both." -> "your emergency pass works in both. tightening a limit is always instant."
    - ScheduleCard.swift: "locks on a schedule, not where you are." -> "locks your apps at the times you set."
    - ScheduleCard.swift: "lock everything for a while, starting now." -> "lock your apps for a while, starting now."  (no whole-phone implication)
    - ScheduleCard.swift: "always-allowed apps keep working, and so does your emergency pass" -> "always-allowed apps and your emergency pass still work" (the ", even after \(time)." tail is unchanged)
    - StepDown.swift: "…you’re hitting it. this is the plan now." -> "…you’re hitting it. this is your plan now."
    - StepDown.swift: "strict mode, so this happens by itself. you can move it to another app, and skipping it waits 24 hours." -> "strict mode is on, so this happens by itself. you can move it to another app. skipping takes 24 hours."
    - StepDown.swift: "one thing a week. accept it, skip it, or move it somewhere else." -> "one small step a week. accept it, skip it, or pick another app."
    - StepDown.swift: "skip pending · it stops in \(countdown)" -> "skipping in \(countdown)"
    - StepDown.swift: "tighten something else instead" -> "tighten another app instead"
    - ProgressScreenView+Week.swift: "check-ins: \(a) of \(b) stayed inside the time you asked for." -> "check-ins: \(a) of \(b) done on time."
    - ProgressScreenView+Week.swift: "your week, as a card" -> "share your week"
    - ProgressScreenView+Week.swift: "\(color) bars came in under \(mins) on your apps (your daily number)" -> "\(color) bars = days under \(mins) on your blocked apps"
    - PickRiloView.swift: "every rilo is unlocked while we're testing · \"pro\" shows what the paid plan will cover later" -> "every rilo is free while we test. \"pro\" ones need rilo pro later."
    - PickRiloView.swift: "level \(state.level) of \(cur.info.level) · keep going" -> "unlocks at level \(cur.info.level)"
    you/settings, what rilo knows, chat + check-in (41):
    - YouView.swift: "start the 24 hours" -> "start the 24h wait"
    - YouView.swift: "start over? this clears your name, picks, xp and progress." -> "start over? this clears your name, apps, xp and progress."
    - YouView.swift: "A Rilo Pro subscription is billed by Apple and keeps going until you cancel it in iPhone Settings → your name → Subscriptions." -> "rilo pro is billed by apple. it keeps going until you cancel it in iphone settings → your name → subscriptions."
    - YouView+Settings.swift: "your apps with rilo" -> "your apps"
    - YouView+Settings.swift: "posting isn't scrolling. turn it on for a home button that times posting or research on its own." -> "posting isn't scrolling. turn it on for a home button that times posting and research separately."
    - YouView+Settings.swift: "thirty seconds before bed, and tomorrow is planned for you." -> "30 seconds before bed, and tomorrow gets planned for you."
    - YouView+Limits.swift: "no half opens, no borrowing, 24 hours to loosen anything." -> "24h wait to loosen anything. no half opens, no borrowing."
    - YouView+Limits.swift: "\(n) apps · 15 min an unlock, \(times)" -> "\(n) apps · 15 min per unlock, \(times)"
    - YouView+Limits.swift: "these allow X a day — Y more than your goal." -> "these allow X a day, Y over your goal."
    - YouView+Limits.swift: "replay the quick tour of what he can do" -> "replay the quick tour"
    - OpenAppsView.swift: "apple doesn't tell rilo which app is which. say it once and after the breathing rilo opens the app for you." -> "apple hides which app is which. name each one once, and rilo opens it for you after the breathing."
    - OpenAppsView.swift: "no single apps picked (whole categories can't be opened directly)." -> "no single apps picked. rilo can't open a whole category."
    - OpenAppsView.swift: "\(n) to name, once" -> "\(n) left to name"
    - AboutYouSettingsView.swift: "it all stays on your phone. rilo only suggests things from here." -> "it all stays on your phone. rilo uses it to suggest things."
    - AboutYouSettingsView.swift: "not enough yet. after a few unlocks, rilo shows when you usually reach for your apps and why." -> "not enough yet. after a few unlocks, you'll see when and why you reach for your apps."
    - AboutYouSettingsView.swift: "schedule sources" -> "where your plan comes from"
    - AboutYouSettingsView.swift: "\(n) things you added yourself (edit them on the plan tab)" -> "\(n) things you added (edit them on the plan tab)"
    - AboutYouSettingsView.swift: "hobbies, whys, things you told rilo, patterns" -> "hobbies, goals, things you told rilo"
    - NightTimeView.swift: "thirty seconds before bed. how today went, what's on tomorrow. i'll have your plan ready when you wake up." -> "30 seconds before bed: how today went, what's on tomorrow. your plan's ready when you wake up."
    - NightTimeView.swift: "you can check in any time from the home screen, and change this whenever you like." -> "you can check in anytime from home, and change this later."
    - MockAI.swift: "\(pct)% of your screen time. two short goes a day." -> "\(pct)% of your time on these. two short opens a day."
    - MockAI.swift: "you post here, so this is work. N goes of M min — long enough to film, edit and put it up." -> "you post here, so it's work. N opens of M min, enough to film and post."
    - MockAI.swift: "you said you want to grow this, so you keep three goes a day." -> "you want to grow this, so you get three opens a day."
    - MockAI.swift: "\(pct)% of your day. three goes, then it's done." -> "\(pct)% of your time on these. three opens, then done."
    - MockAI.swift: "barely a blip. it counts toward your day, nothing more." -> "you barely use it. no limit, it just counts toward your day."
    - MockAI.swift: "there was no version of this that fit your goal. blocked." -> "nothing smaller fit your goal, so it's blocked."
    - MockAI.swift: "you post all the time, so i left the apps you publish to longer. that's work, not scrolling." -> "you post a lot, so your posting apps get longer opens. that's work, not scrolling."
    - MockAI.swift: "you post sometimes, so you get a proper sitting on those — just not an unlimited one." -> "you post sometimes, so those apps get longer opens. just not unlimited."
    - MockAI+Day.swift: "you said that's the plan" -> "you said it's your goal"
    - MockAI+Day.swift: "bored is the one i can actually help with." -> "bored? i can help with that."
    - MockAI+Day.swift: "before you do — \(title) is on your plan." -> "wait, \(title) is on your plan."
    - MockAI+Day.swift: "before you do." -> "one sec first."
    - MockAI+Day.swift: "you've got X thursday. heads up: maybe keep Y off 7–9 wednesday." -> "you've got X thursday. maybe keep Y off 7–9 wednesday."
    - IdeaBank.swift: "50 push-ups in sets, whatever it takes?" -> "50 push-ups, in as many sets as you need?"
    - IdeaBank.swift: "footwork ladder drills, chalk or tape works?" -> "footwork ladder drills with chalk or tape?"
    - IdeaBank.swift: "go for a 15 minute jog to build your wind?" -> "go for a 15 minute jog?"
    - IdeaBank.swift: "sing along to a full album side?" -> "sing along to 5 songs in a row?"
    - IdeaBank.swift: "make breakfast for tomorrow tonight?" -> "make tomorrow's breakfast tonight?"
    - IdeaBank.swift: "film a quick day-in-the-life of your room?" -> "film a quick tour of your room?"
    - IdeaBank.swift: "paint a quick sunset from memory?" (duplicate of the tiny-sunset idea) -> "paint a quick landscape from memory?"
    - AppState+Learn.swift patternLine: `case "need it": why = "when you need something"` -> "when you need it" (vague as written: "you usually reach for your apps after school, mostly when you need something.")
    by hand after the agents (so lines match each other):
    - Addons.swift: "i’m asleep. so should you be." -> "i’m asleep. you should be too." (same as the bedtime notification)
    - AppState+Learn.swift: "...mostly when you need something." -> "...mostly when you need it."
    - GoalStepper.swift (VoiceOver): "daily screen time goal" -> "daily goal for your blocked apps"

- [x] Click-through test of the whole app
  done when: you (use subagents per area) went to every page, tapped every button, link, toggle, card, tab, sheet and field in the app (DemoSeed flags + -demoscreentime, iPhone SE + 15 Pro), for each of the 3 plans. Fixed anything broken, stuck, dead, cut off, off-center, wrong number or confusing. One-line list of every fix under this task.
  did: 3 agents traced every button, toggle, card, sheet and field in code for all 3 plans (this simulator still can't tap by itself), and I launched Home, Plan, You and the unlock screen for each plan on iPhone 17 + SE (screenshots/queue/click/sheet-*.png). Build + FlowCheck all passed. Fixes:
  - notifications page: tapping back right after "not now" got pulled forward again by a timer. Now it only moves on if you're still there.
  - limit question: going back from the calendar step reset your number to Rilo's suggestion. Now it keeps yours.
  - limit question: "8h+" let you pick 9h, but the limit maxes at 8h (then "+" lowered it). Slider now tops at 8h.
  - plan cards: tapping a card peeking in from the side picked it but didn't scroll to it. Now it scrolls.
  - your plan page (SE): with a name the title went 2 lines and pushed buttons off the edges. Tighter on small phones.
  - life math page (SE): the two number lines could get cut off with "…". Now the dots shrink instead.
  - strict mode: you could turn bedtime/school/focus off or shorten them instantly (that's loosening). Now locked; you can add, not remove.
  - strict mode: "edit" on another plan opened its editor even though switching was refused. Now it stops.
  - strict mode: lowering the goal reset apps you'd made tighter back up. Now they stay tighter.
  - plan tab edit: the trash icon deleted a real Calendar/Reminders event in one tap. Now it asks first.
  - night check-in: double-tapping "put it in tomorrow's plan" added every task twice. Fixed.
  - you tab: daily limit / block time plans showed the plan line in the red "over your goal" style. Now only on open limit.
  - goal stepper: "+" could lower the goal if it was above the max. Never now.
  - strict borrow: borrowing ½ an open gave you nothing (strict counted ½ as 0 min, then "locked"). Now you get the 7½ minutes.
  - unlock: text typed in "what would you rather be doing?" showed up in the reason box. Cleared now.
  - breathing screen (SE): didn't fit, Rilo and "never mind" went off the edges. Smaller ring on small phones.
  - bedtime lock: Rilo said "bro. go outside!" at midnight. Now "bro. go to sleep!" during bedtime.
  left for Ethan (decisions, not bugs): in strict mode a goal raise is just refused, never queued for after 24h; "put it in tomorrow's plan" lands on the Plan tab, which only shows today; a 15-min block-time unlock started at 9:55pm isn't cut at a 10:00 bedtime (check on the phone if iOS re-locks at 10); typed "other" hobby can be a 6th pick when the screen says "up to 5"; the editor's "delete" on a calendar item still deletes in Calendar without asking (the footer says so); on SE the onboarding "connect your calendar" page is ~10pt too tall.

- [x] Final check + report
  done when: build passes, all FlowCheck tests pass, and a new report at the bottom of QUEUE.md says in simple words: what got fixed, how the blocked-apps limit works now (one line), the life-math formula, the biggest wording changes, what needs Ethan's iPhone ([phone]), what got blocked, and the 3 most important things to test first.
  DONE: build passes, FlowCheck 401 ok, all passed. Report at the bottom ("Report Nov 30").

## Tasks (Habits First: build on its OWN branch, after everything above is done)

Rules: do these ONLY after every task above is marked. Ethan wants to test the current app and this feature separately, so: build it on a separate branch, then switch back. Never touch main, signing, entitlements, capabilities, bundle IDs or the .xcodeproj. HealthKit needs a capability Ethan must add by hand in Xcode, so do NOT add HealthKit; leave a clear spot for it and write that in the report. Plan details: Ethan's doc "rilo-earn-time-plan" (summary below).

What it is: blocked apps start LOCKED every day until today's habits are done (like the Habits First app). User sets 1-3 daily habits (name + minutes, e.g. "read my bible 20 min", "basketball 20 min", "podcast 30 min"); Rilo suggests habits from what rilo knows. Each finished habit also earns bonus minutes (default 2:1, 20 min -> 10 min, max 60 bonus min/day, expires at midnight). After habits are done, the user's normal plan (blocked-apps limit / opens / block time) runs. Emergency pass still works (mad Rilo). Proof = Rilo timer (honor system) + optional photo that stays on the phone.

- [x] Make the habits-first branch
  done when: from the current branch (with all the work above), you ran `git checkout -b habits-first` and wrote the starting commit hash under this task.
  did: branched habits-first from queue/1129-2310 at commit c83facd.

- [phone] Habits first: setup + daily lock
  done when: on branch habits-first: a "habits first" switch in your plan settings + an optional onboarding step after the plan ("want to earn your apps each day?"), where the user adds 1-3 habits (name + 10/20/30/45/60 min) or taps Rilo's suggestions. With it on, every day at midnight all blocked apps are locked until all of today's habits are done. Home shows today's habits as big cards with progress ("1 of 2 done"). Works with all 3 plans. FlowCheck tests. Mark [phone] for the lock.
  did: (this commit holds the code for all 3 habits tasks; they share the same files)
  - Setup: You > your plan now has a "habits first" switch plus "add/edit habits". The optional onboarding step comes right after the plan: "want to earn your apps each day?" Add 1-3 habits (name + 10/20/30/45/60 min) or tap Rilo's ideas (from what rilo knows, then read / walk / homework / stretch), or "not now".
  - The lock: with it on, every blocked app is locked each day until all of today's habits are done, on all 3 plans. Inside a bedtime/school window, that lock shows instead. The emergency pass still works. A new day starts locked again.
  - Home: big habit cards with "1 of 2 done", each opens its timer, plus a "+10 min on your daily limit today" line.
  - Decided: strict mode can't turn habits first off (that's loosening). Habits are saved on their own key, so the main save can't break.
  - FlowCheck "habits first" section (19 checks), all passed. Shots: screenshots/queue/habits-onboarding.png, habits-home.png, habits-home-1done.png.
  - Phone: whether the real shield + "open rilo" flow behaves with the habits lock. The shield is always up on every plan, so Rilo's unlock screen is where the lock is enforced; the shield text says "habits first. open rilo".

- [x] Habits first: doing a habit
  done when: tapping a habit starts a Rilo timer screen (Rilo cheering, big countdown, pause, "i'm done" only enabled when the timer ends, optional "snap a pic" proof). Leaving Rilo doesn't stop the timer (it continues from the start time). Finishing marks it done, gives XP + the bonus minutes, and when all habits are done the apps unlock with a celebration ("apps unlocked. you earned it."). Bonus minutes add to today's limit (limit plan), opens (15 min = 1 open), or nothing during block windows. 60 min/day cap. FlowCheck tests.
  did:
  - Tapping a habit opens its timer screen: Rilo cheering, a big countdown, pause/keep going, and "i'm done", which only turns on when the time is up. The timer counts from when it started, so leaving Rilo doesn't stop it.
  - Finishing gives +15 xp and the bonus (half the habit's minutes, max 60 a day, gone at midnight). The last one shows "apps unlocked. you earned it." and the apps open.
  - The bonus follows the plan, even if you switch plans mid-day: daily limit gets +minutes on today's limit; open limit gets +1 open on each app per 15 min (in halves); block time gets nothing.
  - Decided: "snap a pic" is "add a pic (optional)" from the photo library, saved only on the phone (Documents/habit-photos). A live camera needs a camera-permission line in Info.plist, which only you can add in Xcode.
  - FlowCheck covers: 15:00 left after 5 min, can't finish early, pause keeps time, ready after leaving, +10/+10/+15 bonus, 60 cap, opens bonus, block time unchanged, new day locks again. All passed.
  - Shots: screenshots/queue/habits-timer.png, habits-done-1.png, habits-done.png.

- [phone] Habits first: shield + emergency pass
  done when: tapping a blocked app before habits are done -> shield -> open rilo -> Rilo shows today's habits left ("read my bible, 20 min, then you're in") with a start button, and the emergency pass under it (with mad Rilo). Wording short and clear.
  did: blocked app before habits are done → shield ("habits first. open rilo") → Rilo's unlock screen.
  - Rilo (let down) says "bro. habits first!", then "basketball, 20 min, then you're in." with a "start basketball" button. The emergency pass is under it, and Rilo gets madder with each pass ("again?? do your habits!!!" → "DO YOUR HABITS!!!").
  - Strict mode with the day's pass used: "habits first." + what's left + start, never "locked for the rest of the day".
  - The in-app shield line says the same.
  - FlowCheck checks the mad lines and the "then you're in" line. All passed.
  - Shots: screenshots/queue/habits-checkin.png, habits-checkin-strict.png.
  - Phone: the real shield's text and its "open rilo" tap.

- [x] Habits first: report + switch back
  done when: build passes on habits-first, FlowCheck passes, committed. Then write a "## Habits First report" at the bottom of QUEUE.md (what was built, what needs the phone, how to try it, the HealthKit note), commit it, and run `git checkout` back to the branch you started from (the one with all the work above) so Ethan tests the current app first. Write both branch names in the report.
  did: build passes on habits-first, FlowCheck 424 ok, all passed. Report below. Switched back to queue/1129-2310.

## Report Nov 30

Branch: queue/1129-2310 (on top of queue/1129-2029). Nothing pushed. Build passes, FlowCheck: 401 checks, all passed.

**How the limit works now (one line):** your number is ONE daily limit for your blocked apps all together (like 3h across Instagram + TikTok + YouTube). Time left = that number minus the real time you spent in those apps today, and at 0 they all lock till midnight (emergency pass only).

**What got done**
1. Blocked-apps limit everywhere. The "count your whole phone" card is gone. Every screen says "1h 12m left today · your apps together" (app cards, session bar, Live Activity, toasts, unlock screens). Home's TOTAL SCREEN TIME card shows your whole phone just as info ("6h 54m today"), with "your blocked apps: 1h 12m left of 3h" under it. I renamed the plan card from "total screen time" to "daily limit", so it doesn't sound like the whole phone.
2. Onboarding asks "how much time on your blocked apps?", "all of them together, per day. rilo suggests 2h 30m." Rilo's pick is half your estimate, rounded to 30 min, at least 30 min. That exact number is the one the plan runs.
3. New "life math" page after the estimate. The formula, using the middle of your pick (1.5 / 3 / 5 / 7 / 9 hours):
   - days a year = hours x 365 / 24, rounded (7h = 106 days)
   - waking hours = hours / 16 (7h = 44%)
   - The 365-dot year fills in exactly that many days. It fits on iPhone SE.
4. Wording pass: about 140 lines made shorter and clearer (full list under that task). The biggest ones:
   - The notifications page says why: "so i can bring you back here when an app's locked." (Rilo doesn't send "time's almost up" alerts, so I didn't promise that.)
   - Every lock says "locked till 7:00am".
   - The daily limit says "your apps' time is up", never the whole phone.
   - Creator mode no longer says "web demo".
5. Click-through: 17 fixes (list under that task). The big ones:
   - Strict mode could be loosened instantly by turning bedtime/school off.
   - The Plan tab trash icon deleted real Calendar events in one tap. It asks first now.
   - In strict mode, borrowing ½ an open gave you nothing.
   - The breathing screen and plan page didn't fit on SE.
   - Bedtime Rilo now says "go to sleep", not "go outside".
6. Also fixed: after 10pm, block time stopped saying "locks at 1:00am" for a bedtime after midnight. A test that failed only on Mondays and Wednesdays is fixed too.

**Needs your iPhone ([phone])**
- The monitor counting your blocked apps in 5-minute steps, and the lock at your number with Rilo closed.
- Home's TOTAL SCREEN TIME card on the real phone ("6h 54m today" + the blocked apps line).
- Whether a block-time unlock started at 9:55pm gets locked again at a 10:00pm bedtime.

**Blocked:** nothing. Small decisions I left for you are listed under the click-through task ("left for Ethan").

**Test these 3 first**
1. Set the daily limit to 1h. Use Instagram 10 min and TikTok 10 min. Every app should say about "40m left today · your apps together", and Home's line should say "your blocked apps: 40m left of 1h". Your whole phone's time on the TOTAL SCREEN TIME card doesn't matter.
2. Use the apps until the 1h is gone (or set it lower). All blocked apps should lock, even with Rilo closed. Only the emergency pass works.
3. Reset onboarding: pick "6-8h". The life math page should say "7 hours a day, 106 days a year, 44%". The next page should suggest 3h 30m, and the plan card should say "3h 30m a day · your blocked apps, all together."

## Habits First report

Branches: **habits-first** has this feature. **queue/1129-2310** has everything else from tonight, without Habits First. I switched back to queue/1129-2310 so you test the current app first. Nothing pushed. Build passes, FlowCheck 424 checks, all passed.

**What it is:** your blocked apps start locked every day until today's habits are done. After that, your normal plan runs (daily limit, open limit or block time).

**What got built**
- **Setup.** An optional onboarding step right after the plan: "want to earn your apps each day?" Add 1-3 habits (name + 10/20/30/45/60 min) or tap Rilo's ideas, or skip with "not now". In settings, You > your plan has a "habits first" switch plus add/edit habits. Strict mode won't let you switch it off.
- **Home.** Big habit cards, "1 of 2 done", and a line showing today's bonus.
- **Doing one.** Tap a habit to get the timer: Rilo cheering, a big countdown, and pause. "i'm done" only works when the time is up. The timer keeps going if you leave Rilo. You can add an optional photo, which stays on the phone. Each habit gives +15 xp. The last one shows "apps unlocked. you earned it."
- **Bonus minutes.** Half of each habit's time (20 min habit = 10 min bonus), max 60 a day, gone at midnight.
  - Daily limit: the bonus adds to today's limit.
  - Open limit: every 15 min of bonus = +1 open on each app.
  - Block time: no change.
- **Locked app before habits.** Rilo says "bro. habits first!", then "read my bible, 20 min, then you're in." with a start button. The emergency pass is under it (Rilo gets madder each time).

**How to try it (simulator / your phone)**
1. On branch habits-first, go to You > your plan > switch on "habits first", then add "read my bible" 20 min and "basketball" 20 min.
2. Home shows both cards with "0 of 2 done". Tap a blocked app: it's locked with the habits list.
3. Start a habit, leave Rilo, come back: the timer kept going. When it ends, tap "i'm done".
4. Demo flags for screenshots: `-habits`, `-habitsdone 1`, `-habitrunning`, `-screen habittimer` / `-screen habitsonboard`.

**Needs your iPhone**
- The real shield showing "habits first. open rilo".
- The real lock flow.
- That the bonus moves the real daily-limit lock.

**HealthKit note**
Not added; it needs the HealthKit capability, which only you can add in Xcode. The spot for it is `finishHabit` / `habitReady` in Rilo/Models/AppState+Habits.swift. A workout habit could count as ready when HealthKit reports enough active minutes, instead of the timer.

**Camera note**
"snap a pic" uses the photo library (no permission needed). A live camera needs a camera permission line in Info.plist, which you'd add by hand in Xcode.

**Decisions I made**
- Open-limit bonus goes on each app.
- Strict mode can't switch habits first off.
- Habits are saved separately from the main save.
- A 25-minute habit rounds to the nearest choice (20).

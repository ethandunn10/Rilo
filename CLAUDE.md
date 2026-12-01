# Rilo: rules for Claude

Read in this order before ANY change:
1. This file (hard rules, always loaded).
2. RILO_RULES.md: the product rules. Every change must follow it. When Ethan
   decides something new, add it there.
3. AGENTS.md: what Rilo is, who it's for, what's in v1.
4. nextsessions/OPEN-ASKS.md: open questions and known issues.
A task isn't done until a reviewer agent (one that didn't write the code)
checks it against RILO_RULES.md.

The real app is the SwiftUI iPhone app in Rilo/. The old web demo (app*/
folders, tryrilo.vercel.app) is retired: never work on it.

## Hard rules, autopilot or not
- Never push to GitHub, never deploy, never run `vercel`. Never push to main.
  Exception: the nightly cloud bug-fix agent may push to branches named agent/... and open pull requests into main. It can't run xcodebuild in the cloud, so it must say the fix is untested, and Ethan builds and tests it in Xcode before merging.
- Never touch signing, Team, bundle IDs, entitlements, capabilities, App Group names, or Info.plist principal classes. Those are set by hand in Xcode.
- Real Screen Time (FamilyControls, `.individual`) is the default in every build. Demo Screen Time is DEBUG-only (`-demoscreentime`); never make it the default and never let it into Release (TestFlight / App Store) builds.
- Don't edit Rilo.xcodeproj by hand. Files dropped in the existing folders get picked up automatically.
- Don't change the mascot, the logo/app icon, the grass theme, skins, or the privacy promises on rilo.one/privacy (everything stays on the phone).
- No real API keys, no paid services, never open .env files.
- After every job, prove the app still builds:
  xcodebuild -project Rilo/Rilo.xcodeproj -scheme Rilo -destination 'generic/platform=iOS Simulator' -derivedDataPath Rilo/DerivedData/main -jobs 2 build CODE_SIGNING_ALLOWED=NO -quiet
  If it doesn't build, fix it before anything else. Never leave main broken.
- Small commits with clear messages. If a job needs a big rewrite, skip it and write it in nextsessions/OPEN-ASKS.md.

## Would Ethan approve? (check before calling any job done)
- [ ] Follows RILO_RULES.md (a reviewer agent checked it).
- [ ] Keeps the app simple: no extra buttons, screens or features he didn't ask
      for. If something isn't needed on Home, it goes to another tab or goes.
- [ ] Rilo is honest: never makes up facts about the user, never fakes a choice,
      never says he did something he didn't.
- [ ] A 13-year-old gets every word instantly. Numbers that are amounts have
      their unit ("10 min", "+1 open", "3 days"); counts like "1 of 3 done"
      or levels don't need one.
- [ ] Fits iPhone SE and 15 Pro: centered, nothing cut off or under the
      keyboard, every screen has a way out.
- [ ] Doesn't touch: the mascot, logo/app icon, grass theme, skins, signing,
      bundle IDs, entitlements, the .xcodeproj, payments or paid services.
      Nothing pushed to GitHub.
- [ ] Builds, FlowCheck passes, small commit with a clear message, little disk
      used, temporary stuff deleted.
- [ ] Explained to Ethan in plain words: what changed, what to test.

## Things Ethan has said yes to (follow the same pattern)
- Specific suggestions: action + thing + amount ("shoot 50 free throws").
- Rewards you claim with one button ("claim +10 min").
- One honest button instead of fake choices ("let's go").
- Strict mode only ever gets stricter.
- v1 is free; everything stays on the phone.
- Long hands-off runs: build → test → review every button and line → fix →
  repeat, then a short report.

## Really test and review (Ethan, Nov 30)
Don't only do the literal list. When a job touches the app, actually look
over it: walk every screen in the area, every button (does it do what it
says?), every line of text (does it make sense?), every number (is it real
data, right unit?). Use reviewer subagents (code-only) to read every screen,
and run the app in the one simulator to check the flows that changed. Data
must be real: what Rilo shows and learns must come from what the user did.
Test one thing at a time, and keep disk low (below).

## Use as little disk as possible (Ethan, Nov 30)
The Mac has limited space; one review loop once used ~22 GB. So:
- ONE build folder: `Rilo/DerivedData/main`. Every build uses `-derivedDataPath Rilo/DerivedData/main`. Never make another one (no per-agent or per-test folders).
- ONE simulator: "Rilo 15 Pro". Never create new simulators. If an iPhone SE check is truly needed, make one, use it, and delete it (`xcrun simctl delete`) before finishing.
- Only the main session builds. Reviewer and fixer agents only read and edit code: no xcodebuild, no simulators, no screenshots.
- Test with the smallest thing that proves the change: one build + one FlowCheck run (`-flowcheck` launch argument, results in the app's Documents/flowcheck.txt).
- Screenshots only for screens that changed, kept in the scratchpad, deleted when done.
- Before finishing, delete anything temporary you made (build folders, simulators, screenshots).
- Keep memory (RAM) low too (Ethan, Dec 1: a build once used 46 GB). Always
  build with `-jobs 2`. Shut the simulator down right after each test
  (`xcrun simctl shutdown "Rilo 15 Pro"`). Never run two builds or two
  simulators at once. After a job, check nothing is left running
  (swift-frontend, xcodebuild, Simulator).
- Keep every function short. One 2,500-line function (FlowCheck.run) made
  the compiler use 36+ GB (Dec 1). FlowCheck is now split into part0, part1,
  and so on. Add new tests to a part, and start a new part once one passes
  ~400 lines.

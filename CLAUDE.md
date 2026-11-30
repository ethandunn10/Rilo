Before ANY change to Rilo, read RILO_RULES.md. Every change must follow it. A task isn't done until a reviewer agent checks it against RILO_RULES.md. When Ethan decides something new, add it to RILO_RULES.md.

# Rilo: rules for Claude (read AGENTS.md too)

The real app is the SwiftUI iPhone app in Rilo/. The web demo (app*/ folders) is old; don't work on it unless a job says so.

Hard rules, autopilot or not:
- Never push to GitHub, never deploy, never run `vercel`. Never push to main.
  Exception: the nightly cloud bug-fix agent may push to branches named agent/... and open pull requests into main. It can't run xcodebuild in the cloud, so it must say the fix is untested, and Ethan builds and tests it in Xcode before merging.
- Never touch signing, Team, bundle IDs, entitlements, capabilities, App Group names, or Info.plist principal classes. Those are set by hand in Xcode.
- Real Screen Time (FamilyControls, `.individual`) is the default in every build. Demo Screen Time is DEBUG-only (demo panel toggle or `-demoscreentime`); never make it the default and never let it into Release (TestFlight / App Store) builds.
- Don't edit Rilo.xcodeproj by hand. Files dropped in the existing folders get picked up automatically.
- Don't change the mascot, the logo/app icon, the grass theme, skins, or the privacy promises on rilo.one/privacy (everything stays on the phone).
- No real API keys, no paid services, never open .env files.
- After every job, prove the app still builds:
  xcodebuild -project Rilo/Rilo.xcodeproj -scheme Rilo -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO -quiet
  If it doesn't build, fix it before anything else. Never leave main broken.
- Small commits with clear messages. If a job needs a big rewrite, skip it and write it in nextsessions/OPEN-ASKS.md.

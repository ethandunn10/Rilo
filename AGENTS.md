# Rilo: project guide

Background only. The product rules (plans, habits, passes, words, layout) are
in RILO_RULES.md, and that file wins if anything here disagrees.

## What Rilo is
Rilo is a screen-time buddy iPhone app for ages 13+. Pitch: "Your screen-time
buddy. Rilo doesn't just block your apps, he helps you figure out what to do
instead and makes you a plan."

The mascot is Rilo: a round white bao-shaped panda with black ears and eye
patches, a pinch on top, arms, and a green headband that says RILO. Never
change him, the logo/app icon, the grass theme, moods, skins or levels.

The product is the native SwiftUI app in Rilo/. It uses real Screen Time
(FamilyControls), Apple Calendar and Reminders (EventKit), and Apple's
on-device model for chat when the phone has it (scripted replies when it
doesn't). Everything stays on the phone: no accounts, no server, no API keys.
The old web demo (tryrilo.vercel.app, app*/ folders) is retired.

## v1 (free)
- v1 is free: no payments, no paywall (`FeatureFlags.PAYMENTS = false`).
  Rilo Pro comes in a later update; anyone who used the free v1 keeps
  everything free. Planned price, not final: $4.99/month or $39.99/year,
  7-day trial.
- In v1: the 3 plans (blocked-apps limit, opens, block time), habits ("earn
  your scrolling"), the unlock flow (reason, breathing, emergency pass),
  strict mode, the Plan tab synced with Apple Calendar + "tell rilo what to
  change", chat and the nightly check-in, "do this instead" suggestions,
  what rilo knows, the Meet Rilo tour, XP, levels and skins, the widget and
  the Live Activity timer.
- Not in v1: payments, buddy mode (needs a server, `FeatureFlags.BUDDIES =
  false`), Creator Mode, weekly step-downs (`FeatureFlags.STEP_DOWN = false`),
  Apple Health habits (shown as "coming soon"; needs the HealthKit capability
  added in Xcode), Supabase sign-in/sync (after launch).

## Onboarding order
welcome → name → Screen Time permission → notifications → pick apps → screen
time estimate → what it adds up to → goal → calendar → about you (tiles,
follow-ups, why) → your plan → habits → (limits) → "(name), ready to get your
time back?" → Rilo's run-up → home → the Meet Rilo tour (once).
Every step has a back button.

## Home (keep it simple)
Rilo big with his mood (tap him, he reacts), today's habits (when on), the
plan's own card (each plan shows only its own thing), one "do this instead"
card, and the apps. Everything else lives in other tabs. Flat, light cards
with subtle borders, no heavy shadows.

## Working with Ethan
- He isn't super technical: explain things simply, short.
- Check if something exists before building it. Don't rebuild what's there.
- SIMPLE beats more. When in doubt, cut it or move it off the home screen.
- Don't change things he didn't ask about. One feature or screen at a time.
- If a change needs a big rewrite, stop and write it in
  nextsessions/OPEN-ASKS.md instead.

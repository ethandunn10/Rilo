# RILO_RULES.md: the product rules

Read this before ANY change to Rilo. Every change must follow it. A task isn't
done until a reviewer agent (one that didn't write the code) checks it against
this file. When Ethan decides something new, add it here.

## 1. Never make anything up about the user
- Rilo only uses what the user actually said or picked (onboarding answers,
  what Rilo knows, check-ins, their real apps, calendar and Screen Time).
- No "the edit you left halfway", no made-up days, times, projects, homework,
  books, teams or facts. If Rilo doesn't know, it asks a clear question or
  stays general ("read 10 pages of a book", not "your book" unless they said
  they're reading one).
- Rilo learns from what they DO, not just what they said (Ethan, Dec 1): a
  4-week diary of habits done/skipped and plan moves, plus real unlocks and
  how suggestions went. A line ("you usually skip gym on mondays") needs a
  few real days first. It goes to the AI with every question and shows in
  What rilo knows ▸ from what you do, with "start over". Phone only.

## 2. Suggestions
- Never involve a screen: no video games, phone, TV, YouTube, apps, shows.
- Every suggestion = a specific action + a specific thing + an amount or time
  ("shoot 50 free throws", "read 10 pages", "walk around the block for 15 min").
- Use the user's real details when known ("practice your piano piece for 20 min").
- "No screen" includes making things on a screen (beats, editing, coding,
  filming, photos): suggestions give the off-screen version (plan the video
  on paper, write the beat pattern on paper). Habits are different: a habit
  is the user's own pick and may be "edit a video".

## 3. Numbers always have units
- "10 min", "+1 open", "20 min", "2h 15m", "3 opens left". Never a bare number
  on a chip, card, button or line.

## 4. Words
- Every screen says what it means in plain words a 13-year-old instantly gets.
- No vague titles ("habits first?" is vague; "earn your scrolling?" is clear).
- Short, lowercase, Rilo voice. Cut extra words.
- Onboarding ends with "(name), ready to get your time back?" and ONE "let's
  go" button. No fake choices (no "no", no two buttons that do the same thing).

## 5. Layout
- Everything centered and fully visible on iPhone SE and iPhone 15 Pro.
- Nothing cut off, nothing hidden by the keyboard, no half-visible animations
  or loaders (give every animation its full frame).
- Every screen has a way out (back, close, home, or "not now").

## 6. Honesty
- Rilo never says it did something unless it really happened.
- Its reply always answers what the user actually said.
- If it doesn't understand, it says so and gives an example
  ("didn't get that. try 'move practice to 7'"). Never an unrelated reply.

## 7. The 3 plans (each plan shows only its own thing)
- Home: the TOTAL SCREEN TIME card (whole phone, today) is always the first
  card, right below the Rilo card, on every plan. It shows the number and a
  bar against their daily screen time goal: green while under, orange once
  over ("1h left of your 4h goal" / "40m over your 4h goal"). Info only.
- **Blocked-apps limit** ("daily"): one combined daily limit on the BLOCKED
  apps only. Time left = limit minus real time on those apps. Home shows the
  whole phone's screen time as info only (it never locks anything).
- **Opens**: 15 min per open. Half-open rules (leave by half the time = ½ open,
  longer = 1 open). Shown as circles.
- **Block time**: locked windows (bedtime, school, their own times); outside
  them each unlock is a 15 min session.
- Strict mode: every open is a whole open (no halves), no loosening for 24 h.
  A waiting bedtime/school change keeps its full 24 h even if strict mode is
  turned off (Ethan, Dec 1).
- No step-downs. The plan goes straight to their goal.
- Every unlock is a new session. A quick reopen is not free (Ethan, Dec 1).

## 8. Breathing and the emergency pass
- Breathing before an unlock: 5 s normal, 15 s strict.
- Emergency pass: 15 s of breathing, gives half an open (7½ min), Rilo is mad
  ("go outside!!!", "go to sleep!!!" at bedtime). Unlimited in normal mode,
  1 a day in strict mode. Shown as "7½ min" everywhere.
- The Live Activity timer shows the mad Rilo during a pass too (Ethan OK'd
  reusing the in-app mad face, Nov 30).

## 9. Habits ("earn your scrolling")
- Up to 3 habits, 5 to 180 min each. Names are specific ("practice piano",
  "film a video", "edit a video", "go outside"), never one vague word.
- Blocked apps are locked each day until today's habits are done.
- Rewards: +5, +10 or +15 min (opens plan: +½ open or +1 open). Max 15 min per
  habit, max 45 bonus min a day. Rewards expire at midnight. A reward is never
  more than the habit's own time.
- Opens plan: bonus opens are ONE shared pool for all blocked apps ("+1 bonus
  open, for any blocked app"), so 3 apps never turn +1 open into 45 min.
- Strict mode: habits can be added or made longer, never removed, shortened
  or switched off.
- Block time plan: habits earn no reward (they just unlock the day).
- Finishing a habit shows a reward screen; the user claims the reward with one
  button. Unclaimed rewards stay on the habit card until midnight.
- If they unlock a blocked app (emergency pass included) while a timer habit
  is running, the timer resets and Rilo says so.
- Starting (or restarting) a habit timer relocks any blocked app that's open
  right now (no open given back). Only one habit timer runs at a time.
- A habit that's already going says "continue", never "start".
- The first time they start a habit Rilo could check for them (an app habit:
  reading app, podcast, language app), Rilo asks once to pick that app so it
  counts real minutes. A workout habit from onboarding offers "connect apple
  health" once.
- Tracking: app time (real minutes in ONE chosen app only), timer (honor
  system), apple health (workouts, plus the timer).
- Strict mode, opens plan: only 15+ min habits earn, always +1 whole open.

- Workout habits (gym, basketball, run…) check Apple Health, read only,
  workouts only. A workout today that's at least the habit's length, and
  not typed in by hand, checks it off with "from your workout" (one workout = one
  habit). Health is asked once: the first workout habit added after
  onboarding, or "connect apple health" on the habit. Never in onboarding.
  A "no" changes nothing: the timer works like before. Health data never
  leaves the phone (Ethan, Dec 1).

## 10. Plan tab and calendar
- The Plan tab's schedule always matches the user's real Apple Calendar.
  Re-read on every app open and whenever iOS says the calendar changed.
- Edits change the real item, never duplicate it.
- "tell rilo what to change" understands "sync my calendar" / "i updated my
  calendar, check it" and replies with what changed.
- "tell rilo" understands typos ("homewrok"), other names for the same thing
  ("gym" = "workout", "hw" = "homework") and what a thing is ("move the
  meeting to 4" when it's called "ethan x crustdata"). When it isn't the
  exact name, Rilo asks "did you mean …?" first (Ethan, Dec 1).
- Rilo only says it moved/deleted something after checking it really did.
  An invite from someone else can't be changed: Rilo says so (Ethan, Dec 1).

## 11. Real data only
- User input, real Screen Time, real apps, real calendar.
- No demo numbers outside DEBUG builds. Real Screen Time is the default in
  every build.

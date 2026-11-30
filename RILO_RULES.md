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

## 2. Suggestions
- Never involve a screen: no video games, phone, TV, YouTube, apps, shows.
- Every suggestion = a specific action + a specific thing + an amount or time
  ("shoot 50 free throws", "read 10 pages", "walk around the block for 15 min").
- Use the user's real details when known ("practice your piano piece for 20 min").

## 3. Numbers always have units
- "10 min", "+1 open", "20 min", "2h 15m", "3 opens left". Never a bare number
  on a chip, card, button or line.

## 4. Words
- Every screen says what it means in plain words a 13-year-old instantly gets.
- No vague titles ("habits first?" is vague; "earn your scrolling?" is clear).
- Short, lowercase, Rilo voice. Cut extra words.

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
- **Blocked-apps limit** ("daily"): one combined daily limit on the BLOCKED
  apps only. Time left = limit minus real time on those apps. Home shows the
  whole phone's screen time as info only (it never locks anything).
- **Opens**: 15 min per open. Half-open rules (leave by half the time = ½ open,
  longer = 1 open). Shown as circles.
- **Block time**: locked windows (bedtime, school, their own times); outside
  them each unlock is a 15 min session.
- No step-downs. The plan goes straight to their goal.

## 8. Breathing and the emergency pass
- Breathing before an unlock: 5 s normal, 15 s strict.
- Emergency pass: 15 s of breathing, gives half an open (7.5 min), Rilo is mad
  ("go outside!!!"). Unlimited in normal mode, 1 a day in strict mode.

## 9. Habits ("earn your scrolling")
- Up to 3 habits. Names are specific ("practice piano", "film a video",
  "edit a video", "go outside"), never one vague word.
- Blocked apps are locked each day until today's habits are done.
- Rewards: +5, +10 or +15 min (opens plan: +½ open or +1 open). Max 15 min per
  habit, max 45 bonus min a day. Rewards expire at midnight.
- Block time plan: habits earn no reward (they just unlock the day).
- Finishing a habit shows a reward screen; the user claims the reward with one
  button. Unclaimed rewards stay on the habit card until midnight.
- If they unlock a blocked app (emergency pass included) while a timer habit
  is running, the timer resets and Rilo says so.
- Tracking: app time (real minutes in the chosen app only), timer (honor
  system), apple health (coming soon).

## 10. Plan tab and calendar
- The Plan tab's schedule always matches the user's real Apple Calendar.
  Re-read on every app open and whenever iOS says the calendar changed.
- Edits change the real item, never duplicate it.
- "tell rilo what to change" understands "sync my calendar" / "i updated my
  calendar, check it" and replies with what changed.

## 11. Real data only
- User input, real Screen Time, real apps, real calendar.
- No demo numbers outside DEBUG builds. Real Screen Time is the default in
  every build.

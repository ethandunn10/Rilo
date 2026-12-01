# Open asks for Ethan

Updated Nov 30 after the review loop (commits 363f82d, 0c6cfa1, 288da3c).
Fixed items were removed from this list.

## Your decision needed
- **Reopening within 2 min (opens plan).** Today every unlock is a new session,
  so closing an app by accident and opening it again spends another ½ open.
  The old rule said a reopen within 2 min continues the same session for free.
  Keep it as is, or bring the 2-min rule back?

## Needs you in Xcode (Claude isn't allowed to touch these)
- **Calendar permission text.** Rilo can move/edit calendar events when asked,
  but the iOS prompt may still say "...and never changes your events." Rilo
  target ▸ Info ▸ "Privacy - Calendars Full Access Usage Description":
  "Rilo reads your calendar on your phone to plan your day around your events.
  It only changes an event when you ask it to."
- **Apple Health habits.** Add the HealthKit capability so workout/steps habits
  can count real minutes (today they use the timer, shown as "coming soon").

## Approved, not built yet
- **Mad Rilo on the Live Activity** during an emergency pass: reuse the in-app
  mad face as a widget image (Ethan OK'd Nov 30).

## Known issues (too big for a quick fix, or phone-only to check)
- Week bars + streak after days Rilo wasn't opened: bars are the last entries,
  not real dates, so a skipped day shifts the weekday letters.
- "days under your limit" stops at 30 (history keeps 30 days). Needs a
  lifetime counter.
- The monitor's midnight reset doesn't apply a borrow IOU due that day, so the
  shield/widget show ½ open too many until Rilo is opened (strict mode only).
- Strict mode: bedtime/school/focus switches turn off instantly instead of
  waiting 24 h.
- Chat mic drops tapped chips.
- SkyView decorations (butterflies) can drift over text on small phones.
- Phone-only checks: real shield unlock + "not now", app-time habit counting
  in the chosen app, Live Activity + widget, calendar sync with a real calendar.

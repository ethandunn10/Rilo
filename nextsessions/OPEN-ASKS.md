# Open asks for Ethan

## Calendar permission text (Xcode, 1 minute) — Nov 29
Rilo can now move a calendar event when you tell it to ("move study group to 9").
The iOS calendar prompt still says "...and never changes your events." That text
lives in the Xcode project (Rilo target ▸ Info ▸ "Privacy - Calendars Full Access
Usage Description"), which I'm not allowed to edit by hand. Please change it to:

  Rilo reads your calendar on your phone to plan your day around practices, tests
  and plans. It only changes an event when you ask it to.

(The Reminders text in Rilo/Config/Info.plist is already updated.)

## From the Nov 29 evening audit (too big for a small fix, or needs your call)
- Week bars + streak after days Rilo wasn't opened: bars are the last entries, not real dates, so a skipped day shifts the weekday letters. Needs the week built from dates with gaps.
- "days under your goal" stops at 30 (history keeps 30 days). Needs a lifetime counter in the saved stats.
- Midnight reset in the DeviceActivity monitor can clear a bedtime lock that started on top of a daily-limit/no-opens lock (shield says "tap to unlock" after 00:00 during bedtime). Phone-only; risky to change blind.
- Widget mood/line uses Rilo's own minutes on the locked apps; Home's card uses iOS's real total. They can disagree. Pick one source.
- Strict mode: bedtime/school/focus switches (You tab + plan card edit) turn off instantly instead of waiting 24h; raising the goal in strict shows the new number while the plan stays. Needs strict "pending" for these.
- Block time Home card still shows "X of Yh on your apps today" (a minutes number on a plan with no pool). Decide: hide it on block time, or show the goal.
- What Rilo Knows: goals past the 3rd and "when I scroll most" are saved and used but not shown, so they can't be deleted. Needs two new rows.
- Chat mic drops tapped chips; multi-pick follow-ups in About You have no "skip".
- Opens plan with a 1h goal and 5 apps: 1-open minimum = 75m, which You shows as "15m more than your goal".

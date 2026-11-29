# Open asks for Ethan

## Calendar permission text (Xcode, 1 minute) — Nov 29
Rilo can now move a calendar event when you tell it to ("move study group to 9").
The iOS calendar prompt still says "...and never changes your events." That text
lives in the Xcode project (Rilo target ▸ Info ▸ "Privacy - Calendars Full Access
Usage Description"), which I'm not allowed to edit by hand. Please change it to:

  Rilo reads your calendar on your phone to plan your day around practices, tests
  and plans. It only changes an event when you ask it to.

(The Reminders text in Rilo/Config/Info.plist is already updated.)

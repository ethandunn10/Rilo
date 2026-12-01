# Rilo: App Store listing (draft)

Everything below is ready to paste into App Store Connect once you have the paid account. Character limits are Apple's. Anything in [brackets] is for you to fill in.

# v1 is free (decided Nov 10, 2026)

- **v1 launches FREE, with no payments at all.** No subscriptions, no in-app purchases, no paywall. Every user (TestFlight testers too) gets every feature.
- In the app it's one switch: `FeatureFlags.PAYMENTS = false` (`Rilo/Rilo/Models/FeatureFlags.swift`). The paywall and StoreKit code are still in the project, switched off.
- **Rilo Pro comes later**, in an update. When it does: flip `PAYMENTS` to true, set up the subscriptions in App Store Connect, and put the Rilo Pro section, the price ($4.99/month or $39.99/year, 7-day free trial, not final) and the auto-renew wording back into the description and the privacy policy below.
- **Promise to early users: anyone who used Rilo before Pro launched keeps everything free when Pro launches.** Pro has to be built so that it never locks anything for them (for example: remember on the phone that they joined during the free v1, and treat them as Pro).
- App Store Connect for v1: Price = Free, no in-app purchases attached to the version.
- **Buddy mode is out of v1** (`FeatureFlags.BUDDIES = false`): it needs a server, and v1 has none. It's removed from the description and the privacy policy below. Put it back when buddies are real.

## Name (max 30)
**Rilo: Screen Time Buddy** (23)

## Subtitle (max 30)
**Swap scrolling for real plans** (29)

Other options: "Less scrolling, more doing" (26) · "Your screen time coach" (22)

## Promotional text (max 170, can change any time without a review)
Rilo doesn't just block your apps. He helps you figure out what to do instead, and makes you a plan for it. Meet your new screen-time buddy.

## Description (max 4000)
Meet Rilo, a round little panda in a green headband who helps you scroll less and do more of what you actually care about.

Most screen-time apps just lock you out. Rilo locks the apps that eat your day, makes you earn your scrolling with real habits, and helps you figure out what to do instead.

HOW IT WORKS
• Pick the apps that eat your day. Rilo shows you what they really cost: days a year, not minutes.
• Tell Rilo what you'd rather spend that time on: sports, the gym, reading, music, friends, school.
• Pick your plan and your habits. Rilo blocks those apps with Apple's Screen Time.

PICK YOUR PLAN
• Daily limit: one daily time limit shared by all your blocked apps.
• Opens: each open is 15 minutes. Leave within half the time and it only costs half an open.
• Block time: apps are locked at bedtime, during school and at times you pick. Outside those, each unlock is 15 minutes.
• Every unlock starts with a few seconds of breathing.

EARN YOUR SCROLLING
• Set up to 3 habits, like "shoot 50 free throws" or "read 20 pages". Your blocked apps stay locked each day until they're done.
• Finishing a habit earns bonus time, up to 45 extra minutes a day.
• Reading, podcast and language habits can count your real minutes in the app you pick. Workout habits can check Apple Health for a real workout (optional, read only).

EMERGENCY PASS
• Really need your phone? 15 seconds of breathing gets you 7½ minutes. Rilo won't be happy about it.

A BUDDY, NOT A BOSS
• Talk or type to Rilo. On iPhones with Apple Intelligence he answers with Apple's on-device AI. On other iPhones he uses his built-in replies.
• Nightly check-in: tell Rilo how the day went and he helps plan tomorrow.
• Plan tab: your day, from your calendar and reminders. Just tell Rilo "move practice to 7".
• Rilo learns from what you do, like which habits you finish and when you scroll most, so his help fits your real life.
• Rilo's mood follows your day. Earn XP, level up, and unlock 23 Rilos and 5 themes.

FOR WHEN YOU MEAN IT
• Strict mode: every open counts as a whole open, one emergency pass a day, longer breathing, and a 24-hour wait before anything gets looser. Getting stricter is always instant.
• Creator Mode: Instagram time just for posting or research, kept separate from your daily limit.

PRIVATE BY DESIGN
Everything Rilo knows stays on your phone. No accounts, no ads, no tracking. The mic is only on while you hold the talk button, and your words are turned into text on your phone. Calendar, reminders and Apple Health are optional, and Rilo only changes your calendar or reminders when you ask.

FREE, EVERYTHING INCLUDED
Rilo is free. Every feature is unlocked for everyone. New Rilos and themes unlock as you level up.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: [link to the privacy policy below, once it's hosted]

## Keywords (max 100, commas, no spaces after commas)
`screen time,app blocker,limit apps,focus,doomscroll,phone habit,study,teen,panda,digital wellbeing` (98)

## A line for parents (use it on the website / in the description if you like)
Rilo is built for ages 13 and up. He's a coach the teen sets up for themselves: no accounts, no ads, no chatting with strangers, and nothing leaves the phone. It isn't a parental control app; it helps teens build their own habits.

## Category
Primary: **Health & Fitness** (or Productivity). Secondary: **Productivity** (or Lifestyle).

## Age rating answers (App Store Connect ▸ App Information ▸ Age Rating)
Answer "None" / "No" to everything:
- Violence (cartoon, realistic, prolonged, graphic): **None**
- Sexual content or nudity, profanity or crude humor, horror/fear themes: **None**
- Alcohol, tobacco, drugs; simulated gambling; contests: **None**
- Medical or treatment information: **None**
- Unrestricted web access: **No**
- User-generated content / messaging with other people: **No.** There's no way to message other people (buddy mode isn't in v1). Rilo does have a chat with Rilo himself: on iPhones with Apple Intelligence it's Apple's on-device AI, otherwise built-in scripted replies. Nothing is sent off the phone, and the AI is told never to give medical, diet or mental-health advice, with a fixed safety reply (988) for crisis words. If App Store Connect asks about AI chatbots or AI-generated content, answer **Yes** and describe it this way.
- Gambling with real money / loot boxes: **No**
- Parental controls: **No**
- Age assurance: **No**

That questionnaire gives a low rating (likely 4+). Because Rilo is meant for **13+**, choose **13+** with the option to set a higher age rating than calculated, so the store page says 13+. If you ever add real chat between buddies, come back here and change the user-generated content answer.

## App Privacy ("nutrition label")
Choose **Data Not Collected**. Rilo collects nothing: no accounts, no analytics, no ads, no purchases, nothing sent to a server.

---

# Privacy policy (draft)

*Last updated: [date]*

Rilo is a screen-time buddy app. This policy explains what Rilo stores and what it doesn't. The short version: **everything stays on your phone.**

**What Rilo stores, and where**
Rilo saves what you tell it so it can coach you: your first name, the apps you picked, your limits and plan, your daily goal, your XP, level, streak, chosen Rilo and theme, your settings (bedtime, school hours, check-in time, strict mode, Creator Mode), your nightly check-in answers and the tasks Rilo pulls from them, and today's opens and minutes. All of it is saved **only on your phone**, inside the app. Rilo has no accounts and no servers, and it doesn't send this information anywhere. Deleting the app, or tapping "start over" in the You tab, deletes it.

**Rilo's thinking and memory**
On phones with Apple Intelligence, Rilo uses Apple's on-device intelligence to reply to you, plan your day and read your nightly check-in, and he remembers the useful things you tell him (like your hobbies, goals and what's coming up). This all happens and stays on your phone; nothing is sent to Apple, to Rilo or to anyone else. You can see and delete what he remembers any time in You ▸ what rilo knows.

**Screen Time**
When Rilo blocks or limits apps, it uses Apple's Screen Time tools. Apple designed these so that Rilo doesn't see which apps you use or your browsing; it only gets anonymous tokens to put a shield on the apps you picked. That data stays on your phone.

**Microphone and speech**
Talking to Rilo is optional. The microphone is only on **while you hold the talk button**. What you say is turned into text **on your phone** using Apple's speech recognition. Rilo doesn't record or keep audio, and doesn't send it anywhere. You can always type instead, and you can turn the mic off any time in Settings.

**Notifications**
Rilo's reminders (like the nightly check-in) are scheduled on your phone. No notification server is involved.

**Purchases**
Rilo has no purchases. It's free.

**Children**
Rilo is meant for people aged 13 and up. It doesn't knowingly collect personal information from anyone, of any age, because nothing leaves the phone.

**No tracking, no ads**
Rilo doesn't track you across apps or websites, doesn't show ads, and doesn't use analytics services.

**Changes**
If this policy changes, the new version will be posted here with a new date.

**Contact**
Questions? Email [your support email].

# Friday on your iPhone

**Early.** It opens on a real iPhone 13 with iOS 27; most of it was only tried in Apple's iPhone simulator so far. There is no download: you build it on your own Mac.

## What it does

| | How | AI |
|---|---|---|
| Reminders, events, timers, alarms | "Remind me to call home at 6 pm". It checks that the thing is really there, and you can undo it | none |
| "What's on my calendar tomorrow?" | It reads your calendar out | none |
| Messages, WhatsApp, Telegram, Mail | "Text Mum I'm late", or "WhatsApp Mum saying hi". It writes the message. **You press send**. Wrong app? Say "on WhatsApp" | none |
| Other apps | "Open WhatsApp", "open my WhatsApp chat with Mum" | none |
| Calls, maps, websites, your own shortcuts | It opens the right place | none |
| Questions | "Why is the sky blue?" | Apple's own, on the iPhone. Or your key, or your Mac |
| A photo | "What does this letter want from me?" | Apple's AI only gets the words in the photo. Your key or your Mac gets the photo |
| **Things in other Mac apps** | "On my Mac, make a note: buy milk" | your Mac's |

**It can't press buttons in other iPhone apps.** Apple gives apps no permission for that, so you press send yourself. On iOS 27, a Mac with Apple's developer tools can press things on an iPhone in Developer Mode. Friday doesn't use that yet.

## Ways to start it

- Tap the star, or type
- The widget, on the Home Screen or the Lock Screen
- The button for Control Center, which also fits the Action button
- Siri: "Talk to Friday", or "Ask Friday"

- **"Hey Friday"**: turn it on in **Settings > Voice**. It works while Friday is open. A second switch keeps it listening in other apps and while the iPhone is locked. A breath after its name is fine. **Friday on your Mac hears it too:** if both are near, both answer, so turn it off on one of them
- **From another app or the Home Screen,** Friday can't open an app by itself: iOS allows that only to the app on the screen. So it shows a note, "Tap to go on in WhatsApp", without names or words. One tap and it goes on. iOS asks you once to allow notes; without them, open Friday within 5 minutes and it goes on too
- **A star on the Lock Screen** while it listens there. It says whether Friday can hear you, is thinking or is done, and never shows your words or an answer. iOS asks you once to allow it. On an iPhone with a Dynamic Island it is there too, over other apps; an iPhone without one can only show it on the Lock Screen. iOS takes it away after some hours; opening Friday brings it back
- **The pill from the Mac,** inside the app: thinking, working, done, with a stop button

With the second switch the orange dot stays on, and it uses more battery. If you swipe Friday away or restart the iPhone, open Friday once: Apple lets no closed app use the microphone. While the iPhone is locked, it doesn't read your calendar, write or call anybody, or start anything on your Mac.

On a real iPhone 13, "Hey Friday" works while Friday is open. With Friday not in front it kept running and heard all three calls in a test on 30 December 2026, but "only my voice" turned two of them away; the third set a timer. That check is looser now, and not tried again yet. Now and then it lets another voice in, or turns you away: Settings > Voice says when. If you swipe Friday away, the iPhone stops it, and nothing can wake it until you open it again.

## Voices

In **Settings > Voice > Friday's voice** you can download three more lifelike voices: Supertonic (220 MB, Hindi too), Phonon (175 MB) and Kokoro (750 MB, needs a newer iPhone). In the background, and until such a voice is ready, Apple's voice speaks. These have not been tried on a real iPhone yet.

## Your Claude app, without the Mac

Only in the branch `claude-subscription`. Friday has no login of its own. It hands your question to a shortcut, the Claude app on your iPhone answers with your own plan, and the shortcut brings the answer back.

You make the shortcut once. **Settings > Who answers** shows it too:

1. In Shortcuts, tap **+**.
2. Search for Claude, and add **Ask Claude**. Tap its arrow and turn off **Show When Run**.
3. Tap **Message**. In the row above the keyboard, swipe left and tap **Shortcut Input**.
4. Search for **Stop and Output** and add it. Tap **Result**, so that it shows a blue **Ask Claude**, once.
5. Tap the name on top, then **Rename**: `Friday Claude`.
6. Back in Friday, tap **Try it**. If Shortcuts asks whether text may be shared, tap **Always Allow**.

- Shortcuts comes up for a moment with each question. So Friday must be open: from another app or while locked, it asks you to open it first.
- It counts toward [your plan's limits](https://support.claude.com/en/articles/10263469-use-claude-app-intents-shortcuts-and-widgets-on-ios), and that app picks the model.
- Of a photo, only the words go along.

It answered on a real iPhone 13 on 30 December 2026. If the Claude app asks for a new sign-in, sign in there first.

**The ChatGPT app can't do this.** Its "Ask ChatGPT" only opens the app: it has no place for a question and gives no answer back (version 1.2026.342, iOS 27.3). For your ChatGPT plan, connect your Mac and pick it there.

## Put it on your iPhone

You need Xcode (free, from the App Store) and an iPhone with iOS 18 or later. Timers, alarms and Apple's AI need iOS 26, and that AI needs an iPhone with Apple Intelligence.

1. In Xcode, open **Settings > Apple Accounts** and sign in. A free account is enough.
2. Write your team in `iPhone/Team.xcconfig`, one line: `DEVELOPMENT_TEAM = XXXXXXXXXX`. If somebody else already uses the name `dev.friday.phone`, add a second line with your own: `FRIDAY_ID = your.name.friday`.
3. Connect the iPhone with a cable, unlock it, and tap **Trust**.
4. On the iPhone, turn on **Settings > Privacy & Security > Developer Mode**. It restarts.
5. Run this:

```bash
./phone install
```

6. The first time, the iPhone doesn't know you yet: **Settings > General > VPN & Device Management**, tap your name, then **Trust**.

**With a free account it works for 7 days.** Then run step 5 again. Nothing you set is lost. A paid Apple account makes that a year.

## Connect your Mac

1. In Friday on your Mac, open **iPhone** and turn it on.
2. In Friday on your iPhone, open **Settings > Your Mac** and scan the code.

- Both must be on the same Wi-Fi, or close to each other. The Mac must be awake, with Friday open.
- The code holds a secret that only these two have. The line between them is encrypted with it, and no server is in between.
- Before a message is sent, or anything risky, the question comes to your iPhone and to the Mac. No answer means no.
- A locked Mac presses nothing. It only answers questions.

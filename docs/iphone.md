# Friday on your iPhone

**Early, and only tried in Apple's iPhone simulator so far.** There is no download: you build it on your own Mac.

## What it does

| | How | AI |
|---|---|---|
| Reminders, events, timers, alarms | "Remind me to call home at 6 pm". It checks that the thing is really there, and you can undo it | none |
| "What's on my calendar tomorrow?" | It reads your calendar out | none |
| Messages, WhatsApp, Telegram, Mail | It writes the message. **You press send** | none |
| Calls, maps, websites, your own shortcuts | It opens the right place | none |
| Questions | "Why is the sky blue?" | Apple's own, on the iPhone. Or your key, or your Mac |
| A photo | "What does this letter want from me?" | Apple's AI only gets the words in the photo. Your key or your Mac gets the photo |
| **Things in other Mac apps** | "On my Mac, make a note: buy milk" | your Mac's |

**It can't press buttons in other iPhone apps.** Apple allows no app to do that. This is why you press send yourself.

## Ways to start it

- Tap the star, or type
- The widget, on the Home Screen or the Lock Screen
- The button for Control Center, which also fits the Action button
- Siri: "Talk to Friday", or "Ask Friday"

It can't always listen for "Hey Friday". Apple doesn't let apps start the microphone while they are closed.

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

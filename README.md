# Friday

A voice assistant for the Mac. You say what you want, and Friday does it in your apps.

**Status: early, and still being tested.** There is an app with a window, a menu bar star and a star bar. In tests so far, each real app was tried only a few times: Calculator, Notes, WhatsApp (sending only to yourself), Clock, Reminders, TextEdit, Calendar and Stickies worked. Other apps may or may not.

Not tried for real yet: talking to it through a microphone, going on without its name, opening websites and quick keys by voice, starting a Claude Code session, sending to another person, and the OpenAI, Google, OpenRouter, ElevenLabs and Hugging Face keys. The live connection to OpenAI or Google, and live talk, were only tested against a made-up service: no real key and no microphone.

## How it should work

1. You say what you want.
2. If Friday has done it before, it repeats the saved steps, with no AI.
3. If it's new, an AI model writes the whole plan once. A question that needs no app is simply answered.
4. Friday carries out the plan on your Mac and checks every step.
5. It asks you before it sends, deletes or pays for anything.

The design, the test results behind it and the build order are in [docs/PLAN.md](docs/PLAN.md).

## Trying it

    ./practice

This lists some situations in the pretend chat app. Pick one to watch Friday handle it.

    ./practice-window

This opens a real window with made-up chats, for you to click in. Its Send button sends nothing.

    ./friday

This builds and opens the app. Its setup asks for the Accessibility permission, and offers a download of about 1 GB for hearing and speaking on the Mac.

    ./friday do "tell Maya I'll be late"

The second takes your own words in the Terminal, and needs your own Claude API key first (`./friday brain key`, kept in the Mac's Keychain): Claude writes the plan, and Friday runs it and asks before it sends. It can also do sums in Calculator (`./friday do "what is 48 times 12"`) and make new notes in Notes (`./friday do "make a note: buy milk"`), type a draft in WhatsApp without sending it (`./friday do "tell Maya on WhatsApp I'll be late"`), or send a WhatsApp message to yourself after you say yes (`./friday do "whatsapp myself: buy milk"`). It can also try other apps. Terminals, password managers, System Settings and a few more are always off limits. To stop it, press Esc twice or move the mouse.

Once a request has worked, Friday saves its steps with blanks for the name and the message, and can repeat it for anyone without AI. The names and messages themselves aren't saved. `./friday tasks` shows what is saved, and `./friday forget 1` deletes one.

## Running the tests

    ./test

It needs a Mac with Apple's Command Line Tools. The full Xcode app isn't needed.

## Credit

Hearing and speaking use [FluidAudio](https://github.com/FluidInference/FluidAudio) (Apache 2.0), Parakeet (CC BY 4.0, NVIDIA; Redux and Ultra by Moondream) and Kokoro (Apache 2.0). If you download them in Friday, also Phonon (Apache 2.0, Gradium) and Supertonic 3 (OpenRAIL-M, Supertone; its licence forbids some uses).

Some of these ideas come from studying [Freefall](https://github.com/walidboulanouar/freefall) (MIT license). There is no Freefall app code here. Some of its test examples are used to test Friday's safety rules; they are in [Tests/FridayCoreTests/FreefallCases](Tests/FridayCoreTests/FreefallCases), with Freefall's license.

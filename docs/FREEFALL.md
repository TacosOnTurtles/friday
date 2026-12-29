# What to take from Freefall

A study of the Freefall copy at `~/work/freefall` on 29 December 2026: about 48,000 lines of Python and 32,000 of Swift. It was read, not run. Nothing has been copied into Friday.

**In one line:** take its Mac controls, its test cases and your own voice and star bar work. Write the brain fresh.

## Why the brain is written fresh

| | Freefall | Friday |
|---|---|---|
| Asks an AI | on every turn, plus a safety check per press and a "done?" check | once per new task |
| Sends | a picture and up to 150 names, each time | your words and the names, once |
| Knows a step worked | pixels changed, or an AI says so | plain code checks what the step promised |
| Safety | allowed unless something looks risky | refused unless the permit lists it |
| Programs | two: Python and Swift | one, if it is all Swift |

About 5,000 lines of Freefall exist only to join its two programs.

## Take: copy it, and keep the MIT notice

| Piece | Lines | What it is for | Step |
|---|---:|---|---|
| Practice app (`FixtureApp`) | 308 | a harmless window with Send, Archive and a password field | 3 |
| Reading the screen by name (`AX.swift`) | 325 | the Mac's Accessibility tree | 3 |
| Keyboard layouts (`KeyboardLayout`, `Keys`) | 279 | the right keys on every keyboard | 3 |
| Waking Chrome and Electron apps (part of `SecureFieldMask`) | 170 | they hide their buttons until asked | 3 |
| Esc twice stops, and you can take over (`Safety.swift`, `InputTap`) | 430 | stopping it at any moment | 3 |
| Build and signing scripts | 225 | rebuilding without losing the Mac's permissions | 3 |
| Microphone, playback, keys in the Keychain | 860 | voice, and storing the AI key | 4 and 8 |

## Take as test cases: move the lists, write the code fresh

| Piece | Size | Step |
|---|---:|---|
| Risky screens and harmless look-alikes (`recall_set.py`) | 344 (276 risky) | 2 |
| Everyday lines that must not ask (`gate_replay_cases.py`) | 127 | 2 |
| Words for send, delete, pay and password, in many languages | about 500 lines | 2 |
| Apps never to touch: terminals, code editors, password prompts | lists | 2 |

This is the most valuable part. The cases come from real mistakes that would be hard to think of again.

## Yours already

Git shows you wrote all of these, so they are yours to reuse. They lean on Freefall code around them, so each needs some rework.

| Piece | Lines | Step |
|---|---:|---|
| Star bar | 254 | 8 |
| Hands-free | 218 | 8 |
| Hearing "Friday" (Python, so the rules and tests move, not the code) | 530 | 8 |
| "Only my voice" (Python, same) | 351 | after 8 |

## Write fresh, using the idea

- **Saved steps** (`routines.py`): role and name, no positions, and it stops unless exactly one thing matches. Friday adds waiting and a check at the end. In Freefall the Mac app never switched this on.
- **The part that presses and types** (`Executor.swift`): the good rules are mixed with pixel and mode code.
- **Talking to the AI:** one plain request, my estimate is 150 to 200 lines.

## Leave out

The turn-by-turn loop, the AI risk score, live cloud voice, the 17-file list of AI vendors, the orange cursor and drawings, Windows and Linux, terminal rules (Friday never touches terminals), and everything that joins Python to Swift. Live voice and other AI companies come back later as choices with your own key (step 9), written fresh.

## Not in Freefall at all: Friday must build it

1. Finding a named thing that has scrolled away, by scrolling or searching.
2. Noticing that two things match, everywhere, and asking which.
3. Proving the open chat belongs to the right person.
4. A check on every step.

These four are Friday's real difference, and steps 1 and 2 build them first.

## Lessons worth keeping

1. **"No answer" does not mean "failed".** The press may have worked. Never repeat a send blindly.
2. **Keys can land in the wrong app.** Check which app is in front just before typing.
3. **The screen can be old news.** Compare when it was read with when the press happened.
4. **If one step fails, drop the rest.** They assumed it worked.
5. **AI risk scores drift.** The same Delete button scored 0.93, 0.70, then 0.36, and a report was deleted.
6. **"Continue" can mean "pay"** when the text above it says you will be charged.
7. **A Tab inside typed text jumps to the next field**, which may be the password.
8. **Too many questions is also a failure.** 26 of 83 everyday lines once asked for no reason.
9. **The first click on a sleeping app may only wake it.**
10. **Rebuilding an app can silently lose its permissions**, unless it is always signed the same way.

## One licence to watch

Freefall turns text into sounds for the Kokoro voice with espeak-ng, which is GPL. Shipping that inside Friday would bring the GPL's conditions with it. FluidAudio (Apache 2.0) says it runs Kokoro from Swift without it. That has not been tried yet.

## What was not checked

- Freefall was not run for this study, and no speed was measured.
- Parts of its biggest files were skimmed: the loop, the Windows safety rules, the session code and the live voice.
- Line counts are rounded where only part of a file is meant.

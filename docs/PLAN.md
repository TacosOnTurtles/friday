# Plan

**The idea in one line:** plan once, run on the Mac, remember it.

## The parts

| Part | Its job |
|---|---|
| Memory | Finds a saved plan for a task done before, so no AI is needed |
| Planner | Asks an AI model once for the whole plan. It sends your words and the names of the buttons, not a picture of the screen |
| Permit | A list of what this one task may touch: the app, the person, the actions. Code enforces it, not the AI |
| Runner | Finds each thing by its name, not its position, and presses or types |
| Checker | Plain code that proves each step worked, such as "the open chat is Maya's" |
| Helper | Only when the runner is stuck: an AI model looks at a picture of the screen, under the same permit |

## Build order

**Mac first.** Each step works and has tests before the next one starts.

| Step | What gets built | Done when |
|---|---|---|
| 1. Runner and checker | A pretend chat window inside the tests. No AI, no real app | A written plan opens the right chat, also when it moved or needs a search, types a message, and proves each step. It stops and says why if two chats match or a check fails |
| 2. Permit | The list of what a task may touch, and asking before send, delete or pay | Anything not on the list is refused. Freefall's risky screens all ask, and its everyday lines don't |
| 3. Real hands, safe place | The same runner on a practice app we own, through the Mac's Accessibility. Then a look, without touching, at your real apps | Step 1's plans pass in the practice app. We know how fast real apps can be read, and whether their buttons have names |
| 4. Planner | One AI call writes the whole plan | It writes working plans for the practice app from plain requests |
| 5. Memory | A task done before runs with no AI | A repeat works after the chat has moved off the screen, and we have timed it |
| 6. First real apps | One that can do no harm, then a chat app with drafts only, then sending, which always asks | The same task works 10 times out of 10 in each app |
| 7. Helper | When the runner is stuck, an AI looks at a picture, under the same permit | It gets past a button with no name, and can do nothing the permit forbids |
| 8. Voice and star bar | "Hey Friday", the Kokoro voice, and the small bar | You can say a task, hear the answer, and stop it at any moment |
| 9. Your own keys | More choices for the brain, the voice and live talk | Every key can be added, tested and removed, and Friday still works with none of them |

**The star bar's demo comes early,** right after Notes in step 6, so that its look can be judged while there is time to change it. The rest of step 8 stays where it is.

Nothing real is pressed before step 2 is done. Step 3 only looks at real apps.

**Why step 3 moved up.** The tests so far used button names written by hand. If real apps don't name their buttons, the planner has nothing to work with. It is better to learn that before building the planner.

**After the Mac: iPhone.** Friday should also work on iPhone. The plan reader, checker, permit and memory are kept free of Mac-only code so an iPhone version can reuse them.

The small steps are in [CHECKLIST.md](CHECKLIST.md). What was learned from Freefall is in [FREEFALL.md](FREEFALL.md).

## The plan language (second draft)

    open "App"
    press KIND "name"
    maybe press KIND "name"
    type field "name" "text"
    key "Return"
    ask "question"
    done "summary"

Checks:

    see KIND "name"
    see KIND "name" = "value"
    gone KIND "name"

"See" needs the same whole name, whatever its capitals and accents, so "Maya's mum" never passes for "Maya". "Gone" is careful the other way: anything that might still be it counts as still there, and it must be gone for two looks in a row.

What the study of Freefall changed:

- **Every step that changes something is followed by its check.** The runner waits for the check to come true, up to a time limit. There is no "wait 2 seconds".
- **Scrolling and searching are the runner's job.** The plan names the chat, and the runner looks on screen, then searches, then scrolls. Search comes first because it covers the whole list quickly, and shows a second match that is out of sight.
- **Friday types only in a place the plan has checked.** If a chat is open and the plan didn't check its title, it stops. It also stops if the box already has something in it.
- **The plan has no "confirm" step.** Friday asks by itself before every send, delete, payment and sign-in. The question is made from the screen, because an AI writes the plan.
- **One yes is for one press.** If the screen changes while you decide, the yes no longer counts.
- **Two matches always stop.** The runner asks which one, and never picks.
- **The parts that change are blanks**, such as the person and the message, so a saved plan works for someone else.
- **The whole plan is read and checked before the first step runs.** It must end with `done`, so a plan that was cut off never starts.
- **The only keys are Return and Escape** for now. Any other key is refused.
- **Typed text may not contain a Tab or a new line.** Either one can jump to another field or send early.

## What was measured

Small tests in December 2026, on made-up screens with pretend clicks. They show the idea is worth building. They do not show that it works in real apps.

| Test | Result |
|---|---|
| Asking the AI on every turn (3 turns) | 9.5 s |
| Asking the AI once for the whole plan | 2.3 to 2.5 s |
| Plan written without button names | failed every time |
| Plan written with button names | right 10 of 10, on two kinds of screen |
| Two people with the same name | stopped to ask, 10 of 10 |
| Checks run by plain code | 35 of 36 right, under 1 ms each |
| The Mac's built-in AI doing the checks | 9 of 12 right, about 0.3 s each |

- The one wrong answer from the plain-code checks was the safe kind: "I can't prove this is done".
- The built-in AI's three wrong answers all said "yes" when the truth was "no". That is why it is not used as the checker.
- The button names were written by hand for these tests.
- Saved plans have not been timed.

## Already decided

- Friday is built from scratch, not from a stripped-down Freefall. About 3,000 of Freefall's 80,000 lines would have been worth keeping.
- It is all Swift: one program, and an iPhone version can reuse it.
- The Mac version comes first. iPhone comes after it.
- The name is Friday. "Hey Friday" and "hello Friday" both wake it.
- Nothing stays on the screen when it is idle.
- The look is a small glowing star bar. No hologram and no big orb.
- Any new thing on the screen is proposed first, before it is built.
- The voice is Kokoro, which runs on the Mac.
- Each job (brain, voice, live talk) is a part that can be swapped. People can use their own keys for more choices. Friday never ships with a key of ours inside, because anyone could take it out and spend our money.
- Live talk only listens and speaks. It never presses anything by itself.
- Changed on 30 December 2026: a live model may also suggest the next step in an app nobody prepared. Claude takes over when it fails. It is timed as soon as somebody has a key. The permit, the checker and the question before sending stay.

## Still open

- **Freefall's parts:** our own code is the default. The checklist marks where a small piece of Freefall could save time, and each one is asked about when we get there. The first is its safety test cases, in step 2.
- **Kokoro without Python:** FluidAudio says it can, but nobody has tried it here. Try it before step 8.
- **License:** none yet, so nobody else may reuse this code. Choose one before the repository goes public.
- **Public name:** other companies use "Friday" for AI and software. Fine for now; check again before a company or paid product uses it.

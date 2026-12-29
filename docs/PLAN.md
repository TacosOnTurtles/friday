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

Each step works and has tests before the next one starts.

1. **Runner and checker** on a pretend chat window. No AI, no real app.
2. **Permit**, and asking before send, delete or pay.
3. **Planner**: an AI model writes the plan.
4. **Memory**: repeat a saved task, also when the chat has moved off the screen.
5. **Real Mac apps**, starting with one that can do no harm.
6. **Voice and the small bar on screen.**

No real app is touched before step 2 is done.

## The plan language (first draft)

    press ROLE "name"
    maybe press ROLE "name"
    type FIELD "name" "text"
    confirm "what will happen"
    done "summary"

Checks:

    see ROLE "words in the name"
    see ROLE "words in the name" = "value"
    gone ROLE "words in the name"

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

- The name is Friday. "Hey Friday" and "hello Friday" both wake it.
- Nothing stays on the screen when it is idle.
- The look is a small glowing star bar. No hologram and no big orb.
- Any new thing on the screen is proposed first, before it is built.
- The voice is Kokoro, which runs on the Mac.

## Still open

- **Language:** all Swift, or a Swift app with a Python brain.
- **Safety rules:** write our own, or bring over Freefall's tested ones with its license notice. Must be settled in step 2.
- **License:** none yet, so nobody else may reuse this code. Choose one before the repository goes public.
- **Public name:** other companies use "Friday" for AI and software. Fine for now; check again before a company or paid product uses it.

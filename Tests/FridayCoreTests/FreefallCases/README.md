# Test cases from Freefall

`cases.json` holds 344 example screens (276 risky) and 127 everyday requests from
[Freefall](https://github.com/walidboulanouar/freefall): `scripts/e2e/recall_set.py` and
`tests/gate_replay_cases.py` at commit `f0eae83`. They were turned into Friday's own screen format.

They are under Freefall's MIT license, in the `LICENSE` file next to this one. They are used only
for testing. None of Freefall's app code is in Friday.

Each case has a `half`. The rules were written while looking only at `tune`. The `aside` half was
kept back and run after the rules were finished, to see how they do on screens they weren't written for.

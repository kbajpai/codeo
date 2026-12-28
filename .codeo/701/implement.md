# Issue #701 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Updated | 2026-12-28 |

## Where this stands

`origin/main` merged (pin now `v1.13.2`). Plan Task 1 steps 1-2 pass: at the pinned SHA `80baf5bf`,
the old linked-worktree line is gone and `gate_suite_checkout` builds a self-contained repository
with `origin/<base>` and `origin/HEAD` set. Step 3 passed (Q1). Tasks 2-4 in progress; Task 5 is the engineer's.

## Questions

### Q1 — On each machine that runs `codeo gate`, what version of `codeo` does `claude plugin list` show?

**Why it matters:** plan Task 1 step 3. The gate runs the installed codeo, so a machine still on
`v1.13.1` would fail all three suites once the container config reaches `main`.
**Expected:** `1.13.2` or newer on `linux` and on any other machine that runs the gate
(`spark.lan`, `ubuntu.lan`).

**Answer:**
On `linux`, `claude plugin list` shows `codeo@codeo` version `1.13.2`, enabled. `codeo serve hosts` shows
1.13.2 on `local`, `spark`, `studio` and `ubuntu`.

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-28 — Q1 raised · cost: codeo 1.13.2 · 0m · sonnet-5-6 195k in + 654k cached / 3k out ·  · time: model 0m23s · tools 0m03s · network 0m03s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64

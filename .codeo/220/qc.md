# Issue #220 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 stopped at step 2 on an overlap `overlap.sh 220` reported with #198 (Q1). Nothing was built, run or reviewed yet. Once Q1 is answered, `/codeo:qc` runs the whole pass from step 0.

## Questions

### Q1 — Overlap with #198: `tests/close-skill.test.sh` and `exclusive:skill:close`

**Why it matters:** `overlap.sh 220` printed three pairs not yet raised in this issue's dossiers: #198 `exclusive:skill:close`, #198 `glob:tests/close-skill.test.sh`, #198 `tests/close-skill.test.sh`. #198 (branch `feat/198-stop-run-files-intake-drafts`, assignee kbajpai, step `init (working)`, waits on `/codeo:plan`) plans to change `skills/close/SKILL.md` and `tests/close-skill.test.sh`. This branch changed six lines of `tests/close-skill.test.sh` (the `| grep -q` rewrites, among them the CI failure at line 522) and holds the `skill:close` lease since 2026-11-28T23:37:51Z. #198's footprint already reads `sequenced:  locked — skill:close behind #220 (Q6); after #220 — both change tests/close-skill.test.sh (Q7)`, and its branch has changed nothing yet (`changed: none`).

**Options:** proceed and coordinate · sequence after #198 · re-scope (drop this branch's `tests/close-skill.test.sh` changes) · for `exclusive:`, the lock, which this issue already holds.

*Recommendation:* the lock: `locked — skill:close behind #220` from this side too. This issue holds the lease, #198 has already chosen to wait for it, and `/codeo:close` releases it at the merge. Re-scoping would put back the race this issue exists to remove.

**Answer:**
The lock: `locked — skill:close behind #220` (engineer, in the conversation: "Go with your pick", 2026-11-29; recorded here by the skill).

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (2 commit(s))`, `sync-main: also changed on main: tests/devcontainer.test.sh`, `sync-main: also changed on main: tests/install.test.sh` (#227 as `cd4a786`, #193 as `15eca8b`). Both files are in this branch's footprint and are re-checked in the pass.
- `git merge-base HEAD origin/main` → `cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a`; the round records it once it is written.
- `scope.sh origin/main HEAD` → `suite.shell=true` (no `deploy=` line: no environment is configured).
- `overlay.sh qc invariants-extra` exit 3, `overlay.sh qc wiki-rules` exit 3, no invariants file; `overlap.sh --outside 220` printed nothing (exit 0).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-11-29 — round 1 stopped at step 2: Q1 raised (overlap with #198) · cost: 0m · opus-5-5 276k in + 324k cached / 841 out

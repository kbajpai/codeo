# Issue #324 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 |
| Branch | `feat/324-run-agy-s-reviews-plan` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `feat/324-run-agy-s-reviews-plan` cut off `main` at `f95d3213ce1a2b31ca32afcd2438b5202e2e1b51`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 — Run agy's reviews in plan mode, remove the plan artifacts it leaves behind, and record what agy can read and write |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/324-run-agy-s-reviews-plan` off `main` at `f95d321` |
| Board | Ready → In progress |

**Problem.** `scripts/review.sh` runs agy with no mode flag. A 2026-12-08 spike (agy 1.5.26) showed `--mode auto` and `--sandbox --mode auto` both let agy write outside its working directory, while `--mode plan` refused every write. Plan mode leaves a plan file per run under `~/.gemini/antigravity-cli/brain/<uuid>/`, and plan mode does not confine reads. So: run every review in plan mode, leave no such artifacts behind after a run ends however it ends, and record what agy can and cannot do in that mode.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `review.sh run` invokes agy with plan mode, covered by a test against the stub.
- [ ] After a run, no plan artifact created by that run remains under `~/.gemini/antigravity-cli/brain/`; artifacts of other sessions are untouched.
- [ ] `docs/review-engine.md` states what plan mode does and does not prevent, citing the observed behaviour.
- [ ] A recorded real-agy canary run shows no write in the scratch directory, outside it, or to a file the prompt asks it to overwrite.
- [ ] `tests/readme.test.sh`, `tests/inventory.test.sh` and the skill lint still pass.

**Out of scope.** A real read-only boundary for agy (separate issue, #325); any new role for agy.

**Open at intake.** None.

## Log

- 2026-12-08 — initialized: branch feat/324-run-agy-s-reviews-plan off main at f95d3213ce1a2b31ca32afcd2438b5202e2e1b51 · cost: unavailable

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
- 2026-12-08 — acceptance criteria corrected to the live issue body; the intake copy `issue.md` holds an older draft of them

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 — Run agy's reviews in plan mode, remove the plan artifacts it leaves behind, and record what agy can read and write |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/324-run-agy-s-reviews-plan` off `main` at `f95d321` |
| Board | Ready → In progress |

**Problem.** `scripts/review.sh` runs agy with no mode flag. A 2026-12-08 spike (agy 1.5.26) showed `--mode auto` and `--sandbox --mode auto` both let agy write outside its working directory, while `--mode plan` refused every write. Plan mode leaves a plan file per run under `~/.gemini/antigravity-cli/brain/<uuid>/`, and plan mode does not confine reads. So: run every review in plan mode, leave no such artifacts behind after a run ends however it ends, and record what agy can and cannot do in that mode.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A test against the stub shows `review.sh run` passes agy the plan mode.
- [ ] `review.sh manifest` output and `docs/review-engine.md` name the mode.
- [ ] A test with an isolated `HOME` shows the run's own `brain/<uuid>/` directory is gone after a successful, a failed and a timed-out run, and that a pre-existing directory is still there.
- [ ] The canary procedure and a recorded real-agy result are in the fixtures. In the recorded run nothing is written to the scratch directory, the repository or any path outside them, other than agy's own state under `~/.gemini`.
- [ ] `docs/review-engine.md` states what plan mode does and does not prevent, citing the recorded behaviour.
- [ ] The existing test suite, including `tests/readme.test.sh` and `tests/inventory.test.sh`, still passes.

**Out of scope.** A real read-only boundary for agy (separate issue, #325); any new role for agy.

**Open at intake.** None.

## Log

- 2026-12-08 — initialized: branch feat/324-run-agy-s-reviews-plan off main at f95d3213ce1a2b31ca32afcd2438b5202e2e1b51 · cost: unavailable

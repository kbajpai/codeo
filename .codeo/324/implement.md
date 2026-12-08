# Issue #324 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 |
| Branch | `feat/324-run-agy-s-reviews-plan` |
| Updated | 2026-12-08 |

## Where this stands

All five tasks of `docs/plans/2026-12-08-agy-plan-mode-324.md` are built and reviewed; the build passes. Nothing is open. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-08 — the whole suite (`bash tests/run.sh`) was run once at Task 5 as a check, not as a grade: every file passes except `codeo-pool.test.sh` and `home-launch.test.sh` (`sleep process(es) left behind`). Both fail identically on the pre-change commit `83710ba`: the VS Code server's watcher loops run `sleep 1` in this container and those tests count them. Environmental; not caused by #324 and not fixed here. Later work: a follow-up issue so those two tests ignore sleeps they did not start.

## Outcome

**Built** (commits `9ac62ae`..`7f29f2d`, 7 commits, none pushed before this round's hand-off):
- `scripts/review.sh`: every `run` passes agy `--mode plan`; the manifest ends with `review:   agy mode: plan` (stdout for `manifest`, stderr for `run`); the helper lists agy's `brain/` directory just before the call and, from the EXIT cleanup after the child is ended, removes the run's own directory (the id agy's answer names when it is a new uuid-shaped directory, else every new uuid-named directory) and nothing else under `~/.gemini`.
- `tests/review.test.sh` and `tests/fixtures/agy/stub-agy.sh`: isolated `HOME`, nine new cases (mode, manifest line, success / failure / helper timeout / print timeout, a concurrent directory kept, no-answer fallback, a hostile id, no brain directory or no `HOME`).
- `tests/fixtures/agy/canary.sh` (not run by the suite), `canary-result.txt` (real agy 1.5.26: six prompts, nothing written under the roots, reads not confined, a plan file per run), README section, `tests/agy-fixtures.test.sh` checks.
- `docs/review-engine.md` (flow, scratch directory, manifest, Privacy, Limits), `tests/review-docs.test.sh` `plan_mode` checks, `changelog.d/324.md`.

**Documentation pages changed:** `docs/review-engine.md`, `tests/fixtures/agy/README.md`. No page outside the plan's list.

**Build:** the configured suite `shell` has `build` = `true`; it exits 0. `shellcheck -S warning` is clean on the changed shell files.

**Deviations from the plan, and why:**
- The brain listing is kept in a separate `mktemp` file, not `$scratch/brain.before`: `$scratch` is agy's working directory and existing tests assert it holds only `input/` and `repo/`.
- The stub gained `AGY_STUB_CONV_ID` (a chosen `conversation_id`, needed for the hostile-id case).
- The first canary run recorded VS Code's own lock file under `~/.vscode-server` as a change outside agy's state. The engineer chose to exclude `~/.vscode-server` from the canary's `$HOME` root; the result names the exclusion and the README says what it leaves unchecked. The canary was re-recorded after a fix round (uuid-only deletion, cleanup on every ending).
- Wording fix wave after the whole-branch review: "refused every write" became "wrote nothing under the canary's roots", the SIGKILL caveat covers the brain directory, and the spike-only facts are marked as not recorded in the fixtures.

**Reviews:** per-task spec and quality reviews clean (Task 3 after one fix round); whole-branch review: no Critical or Important findings. Deferred minors: an unguarded `mktemp` for the listing file, a fallback that can remove a concurrent session's directory when a run ends without an answer, `excluded-roots:` not pinned by the fixtures test.

**Deployed revision:** none; no shared environment is configured.

## Log

- 2026-12-08 — implemented: Tasks 1-5 of docs/plans/2026-12-08-agy-plan-mode-324.md, one canary fix round · cost: codeo 1.1.0 · 32m · sonnet-5-5 549k in + 13.7M cached / 79k out

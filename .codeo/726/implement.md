# Issue #726 — implement

| | |
|---|---|
| Issue | #726 |
| Branch | feat/726-release-live-progress |
| Plan | docs/plans/2026-12-29-726-release-live-progress.md |

## Where this stands

All three tasks of the approved plan are implemented, synced with `origin/main` (`64093ecc`), and committed; build checks pass. Ready for `/codeo:qc`.

## Questions

_None._

## Notes

_None._

## Outcome

2026-12-29

- **Task 1 (TDD tests):** Added Cases 29–32 in `tests/release-runner.test.sh` (TTY step start/elapsed/finish + `--dry-run` live test counts, off-TTY `--dry-run` live test counts and step lines without ANSI/CR, live gate streaming progress verified while still running, and `CODEO_PROGRESS=0` silence on both `--dry-run` and live gate) and added `CODEO_PROGRESS=1` contract check in `tests/release-skill.test.sh`.
- **Task 2 (`scripts/release.sh` & `skills/release/SKILL.md`):** Added `rel_progress_enabled`, `rel_step_start`, `rel_step_done`, `rel_step_fail` (`announce=1` so non-TTY runs emit plain start/finish lines while `CODEO_PROGRESS=0` stays silent), `rel_step_handoff`, `rel_substep_status`, `rel_parse_test_progress`, and `rel_dry_test_watch_start` / `rel_dry_test_watch_stop` (cleaned up on `EXIT`/`INT`/`TERM`). Enabled `CODEO_TEST_PROGRESS=1` during `--dry-run` test runs with live TTY count/elapsed spinner and live off-TTY streaming, preserved live gate progress streaming while suppressing stderr progress under `CODEO_PROGRESS=0` (still printing logs on failure), and kept spinners alive through Step 2 verification and Step 8 merge. Updated `skills/release/SKILL.md` step 4 to pass `CODEO_PROGRESS=1` and keep live step progress visible while running.
- **Task 3 (docs & changelog):** Updated `docs/release-checklist.md` and added `changelog.d/726.md`.
- **Build result:** `bash scripts/containers.sh --check` (all 21 managed files ok), `bash tools/shellcheck.sh` (clean), and `bash tests/run.sh '^release-skill' '^release-runner' '^gnu-free.test' '^inventory' '^links' '^pipefail-safe' '^system-path' '^env-docs' '^script-progress'` all exited `0` (`all cases passed`).
- **Base sync:** Merged `origin/main` (`64093ecc`, 1 commit from `#725`) cleanly.
- **Deviations:** None.

## Log

- 2026-12-29 — implemented Tasks 1–3 of #726 plan and confirmed build · cost: codeo 1.13.2 · 25m · gemini-4-neon-high 426k in + 15.5M cached / 97k out · gemini-helium-tiered-xhigh 147k in + 1.5M cached / 42k out · time: model 7m10s · tools 7m50s · network 1m23s · engineer 0m24s · idle 7m55s · wall 24m42s · on unrecorded

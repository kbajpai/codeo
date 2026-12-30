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

### Round 2

2026-12-29
(send-back from qc.md round 1)

- **F1 (background test/gate cleanup on INT/TERM):** Tracked active background test/gate subshell PID in `_rel_child_pid` and added `_codeo_kill_tree TERM "$_rel_child_pid"` cleanup in `rel_cleanup` (`75f26692`).
- **F2 (TTY live spinner & elapsed time for gate/pin-gate):** Added `rel_parse_gate_progress`, `rel_gate_watch_start`, and `rel_run_gate_cmd` so TTY gate and pin-gate runs show a live animated spinner with 1s-ticking elapsed time and latest gate status while capturing clean plain logs for `--- Gate Results ---` (off-TTY continues streaming live via `tee`; `CODEO_PROGRESS=0` stays silent and prints logs only on failure) (`75f26692`).
- **F3 (bash 3.2 watcher sleep child cleanup):** Switched `rel_dry_test_watch_stop` to `_codeo_kill_tree KILL "$_rel_watch_pid"` so child `sleep` processes are killed before the watcher (`75f26692`).
- **F4 (test coverage):** Strengthened `tests/release-runner.test.sh` Cases 29 (every step `✓` finish, spinner frames, cursor restore, live `(0s)`/`(1s)` elapsed, plus TTY live gate), 30 (mid-run live streaming assertion for `--dry-run` tests), and 32 (TTY `CODEO_PROGRESS=0` silence with stdout preserved) (`75f26692`).
- **Build result:** `bash tools/shellcheck.sh` and `bash tests/run.sh '^release-runner'` exited `0` (`all cases passed`).

## Log

- 2026-12-29 — implemented Tasks 1–3 of #726 plan and confirmed build · cost: codeo 1.13.2 · 25m · gemini-4-neon-high 426k in + 15.5M cached / 97k out · gemini-helium-tiered-xhigh 147k in + 1.5M cached / 42k out · time: model 7m10s · tools 7m50s · network 1m23s · engineer 0m24s · idle 7m55s · wall 24m42s · on unrecorded
- 2026-12-29 — Round 2 resolved QC Round 1 F1–F4 and confirmed build · cost: codeo 1.13.2 · 32m · gemini-4-neon-high 472k in + 20M cached / 117k out · gemini-helium-tiered-xhigh 281k in + 2.9M cached / 76k out · time: model 8m50s · tools 8m59s · network 1m28s · engineer 0m24s · idle 12m13s · wall 31m54s · on unrecorded

# Issue #726 — qc

| | |
|---|---|
| Issue | #726 |
| Branch | feat/726-release-live-progress |
| Plan | docs/plans/2026-12-29-726-release-live-progress.md |

## Where this stands

Round 1 returned 2 blocking findings and 2 non-blocking findings; sending back to `/codeo:implement`.

## Questions

_None._

## Notes

_None._

## Outcome

### Round 1 — 2026-12-29

Graded base: 64093ecc294ff4c6ba261c25572561d3f3393f84

#### Findings

- **F1 (blocking, `/codeo:implement`)** — On TTY `--dry-run`, `scripts/release.sh` runs `tests/run.sh` in the background (`&`) without tracking its PID for `rel_cleanup`, so `SIGINT`/`SIGTERM` leaves `tests/run.sh` and its workers orphaned.
- **F2 (blocking, `/codeo:implement`)** — On TTY live gate and `run_pin_gate`, piping `gate.sh` through `2>&1 | tee "$gate_log" >&2` disables TTY mode (`-t 2` false) inside `gate.sh`, dropping live spinner and live elapsed timer for Step 5 and Step 8 gate runs (violating AC #1 and overstating `docs/release-checklist.md`).
- **F3 (non-blocking, `/codeo:implement`)** — `rel_dry_test_watch_stop` sends `SIGKILL` to the watcher subshell without killing its child `sleep` process first on bash < 4.
- **F4 (non-blocking, `/codeo:implement`)** — `tests/release-runner.test.sh` Cases 29, 30, and 32 did not cover TTY live gate spinner/elapsed, mid-run `--dry-run` streaming assertion, or TTY `CODEO_PROGRESS=0`.

**Verdict: not clear — send back to `/codeo:implement`.**

## Log

- 2026-12-29 — Round 1 QC found 2 blocking and 2 non-blocking findings; sent back to /codeo:implement · cost: unavailable · time: unavailable

# Issue #578 — implement

## Changes

- `tests/run.sh`:
  - Add opt-in `CODEO_TEST_PROGRESS=1` per-file progress output (`[done/total] <name> ok|FAIL (<secs>s)`) synchronized via `flock` + `.done/<name>` markers (with `mkdir` lock fallback when `flock` is absent).
  - Unset `CODEO_TEST_PROGRESS` immediately after reading so test files remain hermetic; leave default output byte-for-byte unchanged when unset/0.
- `tests/mac-check.sh`:
  - Pass `CODEO_TEST_PROGRESS=1` to `tests/run.sh` so the Mac log carries identical progress lines without changing the SSH protocol.
- `scripts/gate.sh`:
  - Pass `CODEO_TEST_PROGRESS=1` to `tests/run.sh` in `run_gates`.
  - Upgrade the progress watcher (`gate_prog_spin_start` / `gate_prog_start` / `gate_prog_notice` / `gate_parse_progress`) with a pure-bash 1s tick (`read -r -t 1`):
    - TTY (`-t 2`, `CODEO_PROGRESS != 0`): show live test counts, failed count, last file, Mac state/counts, and formatted elapsed time (`48s` / `1m 48s`), honoring `NO_COLOR`; emit lasting notices on the first Linux failure, first Mac failure, and when Mac finishes while Linux tests are still running.
    - Non-TTY (`CODEO_PROGRESS != 0`): emit plain heartbeat lines every `CODEO_GATE_HEARTBEAT` seconds (default 30) with zero ANSI escapes and zero carriage returns, plus plain early-failure notices; idle `watch` prints none.
    - `CODEO_PROGRESS=0`: suppress all progress and heartbeat output while still updating `gate.run` atomically.
  - Add atomic `gate_run_write` (`mv -f` from a temp file) recording `phase=` in `gate.run`, and display `phase: <phase>` in `codeo gate status` while keeping backwards compatibility with older `gate.run` files lacking `phase`.
  - Add `gate_status_phase` to update `pending` `codeo/gate` descriptions on major phase transitions (never per test file, capped at 140 chars, warning-only on failure, never after `success`, skipped on `--dry-run`).
- `docs/gate.md`, `tests/run.test.sh`, `tests/gate.test.sh`, `changelog.d/578.md`: updated docs, tests, and changelog fragment.

## Verification

- `bash tests/run.test.sh`: `all cases passed` (exit 0)
- `bash tests/env-docs.test.sh`: `all cases passed` (exit 0)
- `bash tests/gate-mac.test.sh`: `all cases passed` (exit 0)
- `GATE_ONLY=live_progress|heartbeat|older_run_sh|active_phase|pending_phase|status|pending bash tests/gate.test.sh`: `all cases passed` (exit 0)
- `bash scripts/containers.sh --check`: all ok (exit 0)
- `bash tools/shellcheck.sh`: exit 0

## Outcome

implement: complete

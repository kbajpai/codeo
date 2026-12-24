# Issue #578 — plan

## Approach

1. **Opt-in test progress (`tests/run.sh`, `tests/mac-check.sh`):**
   - Recognize `CODEO_TEST_PROGRESS=1` in `tests/run.sh`, immediately `unset CODEO_TEST_PROGRESS` after reading so test files never observe it, and emit atomic `[done/total] <name> ok|FAIL (<secs>s)` lines as each file completes using a portable `mkdir` lock.
   - Leave default output untouched when `CODEO_TEST_PROGRESS` is unset/0.
   - Pass `CODEO_TEST_PROGRESS=1` from `tests/mac-check.sh` so the Mac log carries identical progress lines over the unchanged SSH protocol.
   - Older `tests/run.sh` trees ignore `CODEO_TEST_PROGRESS=1` and still pass.
2. **Live progress, early notices, and non-TTY heartbeats (`scripts/gate.sh`):**
   - Pass `CODEO_TEST_PROGRESS=1` into `tests/run.sh` in `run_gates`.
   - Parse `[done/total] <name> ok|FAIL (<secs>s)` lines from `tests.log` and `mac.log` in the background progress watcher.
   - On a TTY (`-t 2`, `CODEO_PROGRESS != 0`): render live counts, failed count, last file, Mac state/counts, and formatted elapsed time (`48s` / `1m 48s`); print lasting notices on the first Linux failure, first Mac failure, and when Mac finishes while Linux is still running. Respect `NO_COLOR`.
   - Without a terminal (`CODEO_PROGRESS != 0`): print plain heartbeat lines every `${CODEO_GATE_HEARTBEAT:-30}` seconds with phase, counts, and elapsed time (zero ANSI escapes, zero carriage returns; never during idle `watch`), plus plain early-failure and Mac-finished notices.
   - With `CODEO_PROGRESS=0`: print no progress or heartbeat lines while still updating `gate.run` atomically.
3. **Atomic `gate.run` phase and `codeo gate status`:**
   - Atomically replace `gate.run` (`mv -f` from a temp file) with `pid`, `pr`, `started`, and `phase` on every major phase transition and live test-count update.
   - Display `phase: <phase>` in `codeo gate status` when present while preserving compatibility with older `gate.run` files lacking `phase`.
4. **Phase-specific `pending` `codeo/gate` commit statuses:**
   - Update `pending` description at each major phase (`running qc-verdict`, `running containers`, `running shellcheck`, `running tests` / `running tests + mac (<host>)`, `waiting on mac (<host>)`, `running agy review`) capped at 140 chars, warning-only on failure, never after `success`, and skipped on `--dry-run`.
5. **Docs & tests:**
   - Document `CODEO_TEST_PROGRESS`, `CODEO_GATE_HEARTBEAT`, live progress, `gate status` phase, and `pending` phase descriptions in `docs/gate.md` (and `templates/containers/.devcontainer/codeo.1` if appropriate, synced via `scripts/containers.sh`).
   - Add tests in `tests/run.test.sh` and `tests/gate.test.sh`, plus `changelog.d/578.md`.

## Outcome

plan: approved

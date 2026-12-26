# Issue #627 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/627 |
| Branch | `fix/627-three-tests-fail-when-suite` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-flaky-overlapping-tests-627.md` with zero deviations:

### Confirmed Root Causes

1. **`tests/gate.test.sh` (`t_term_kills_the_gates_grandchildren`) & sibling `tests/gate-mac.test.sh` (`t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac`):**
   - `tests/gate.test.sh:560,563,569` ran `pgrep -f 'sleep 61.457'` against the whole host process table; reproduced with a background `sleep 61.457` beside `bash tests/gate.test.sh` (`FAIL: t_term_kills_the_gates_grandchildren — grandchild gone: want [no] got [yes]`).
   - Full-suite scan of `tests/` also revealed `tests/gate-mac.test.sh:304` running `pgrep -f 'codeo-gate\.XXXXXX'` against the whole host process table; reproduced with a background `codeo-gate.XXXXXX` process beside `bash tests/gate-mac.test.sh` (`FAIL: t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac — no mac-check left: want [] got [<pid>]`).
2. **`tests/agy-boundary-real.test.sh`:**
   - Each run creates its own `XDG_STATE_HOME=$root/state` while creating real `codeo-agy-*` OS users in the shared host `/etc/passwd` (`comment="codeo-agy-boundary uid=<me>"`). When two runs overlap past `gate()`, Run B's `boundary_up` -> `boundary_reap` (`lib/agy-boundary.sh:314-322,417`) finds Run A's live user without a `.state` file in Run B's `$XDG_STATE_HOME` and deletes it out from under Run A (`reaped: codeo-agy-<A>`), and host-wide `getent passwd` / `reap` assertions collide. Reproduced with `tests/fixtures/agy-boundary-shims.sh` + `scripts/agy-boundary.sh` (Run B printed `reaped: codeo-agy-91d6d967`, Run A saw `A-USER-DELETED:codeo-agy-91d6d967`). (`lib/agy-boundary.sh` concurrent-DB cleanup is `#617` and out of scope.)
3. **`tests/cmd-mode.test.sh` (`build_adds_the_devcontainer_metadata_label`):**
   - `templates/containers/.devcontainer/codeo-container.sh:1121` (`add_metadata`) piped `printf 'FROM @CODENAME@-dev:%s\n' "$name" | docker build ... -` under `set -euo pipefail`. Because `tests/cmd-mode.test.sh`'s stub `docker` did not drain stdin on `build ... -`, CPU contention caused the stub to exit 0 before `printf` wrote, giving `printf` `SIGPIPE` (`rc=141`), which made `if !` print the forbidden `note: no devcontainer.metadata` line. Reproduced directly under 1-CPU 8-worker contention (5/8 workers hit `rc=141` within 118 iterations). `ensure_record` (`codeo-container.sh:1967`) used the same `printf ... | docker exec -i` pattern.

### Changes

- `tests/gate.test.sh`: added Bash 3.2/BSD-portable `pid_is_sleep()` (`ps -o stat=,args= -p "$gpid"`), recorded the grandchild PID atomically to `$scratch/gc.pid`, replaced all three `pgrep -f 'sleep 61.457'` checks with PID-scoped checks, and raised poll ceilings to 30 s.
- `tests/fixtures/gate-lib.sh` & `tests/gate-mac.test.sh`: recorded each launched remote shell PID into `$stubs/ssh-remote.pids`, made `is_alive()` portable via `ps -o stat= -p "$1"`, recorded `mac-check.sh` PID atomically to `$scratch/mac-pid`, and replaced `pgrep -f 'codeo-gate\.XXXXXX'` with `wait_gone` checks against this run's recorded PIDs only.
- `tests/agy-boundary-real.test.sh`: split `preflight()` (platform, `sudo -n`, `useradd`/`userdel`/`runuser`/`flock`) from the pre-existing `codeo-agy-*` `gate()` check; acquired an exclusive `flock` on fd 6 against a stable per-user lock file (`~/.local/state/codeo/codeo-agy-boundary-real-test-<uid>.lock`, resolved from `/etc/passwd`, fallback `/tmp`) held across `gate()` through `EXIT` cleanup; closed fd 6 (`6>&-`) in every case subshell and `cleanup`'s `reap` so no child or orphaned body inherits the lock; raised sleeper-start poll ceilings in `case_nothing_left_interrupt` and `case_sigkill_then_reap` from 10 s to 60 s.
- `templates/containers/.devcontainer/codeo-container.sh`, `.devcontainer/codeo-container.sh`, `templates/containers.manifest`, & `tests/cmd-mode.test.sh`: replaced `printf ... | docker ...` with Bash 3.2-portable here-strings (`<<<`) in `add_metadata` and `ensure_record`, stamped and rendered via `scripts/containers.sh --stamp && --force && --check`, and drained stdin in `tests/cmd-mode.test.sh`'s `docker` stub on `build ... -`.
- Added `changelog.d/627.md`.

### Verification

- `bash scripts/containers.sh --check` — pass (all managed files `ok`)
- `bash tools/shellcheck.sh` — pass
- Targeted repro checks (with `sleep 61.457`, `codeo-gate.XXXXXX`, `cmd-mode` + `host-launch` + `containers` + `agy-boundary`) — all pass
- `t_term_kills_the_gates_grandchildren` — 20/20 consecutive runs passed beside a concurrent `sleep 61.457`
- `tests/gate.test.sh` — 20/20 overlapping full runs (5 concurrent workers × 4 consecutive runs) passed
- `tests/gate-mac.test.sh` — 20/20 consecutive runs passed with a concurrent overlapping `gate-mac.test.sh` looping beside it
- `tests/cmd-mode.test.sh` — 20/20 consecutive runs passed under `taskset -c 0-3` with a concurrent overlapping `cmd-mode.test.sh` looping beside it (plus 2,400/2,400 direct 1-CPU 8-worker here-string stress runs)
- `tests/agy-boundary-real.test.sh` — 20/20 consecutive host runs passed with concurrent overlap (host lacks passwordless `sudo -n`), plus 20/20 overlapping shimmed `flock` serialization pairs passed with 0 cross-reaps
- Process-matcher audit (`grep -rnE 'pgrep|pkill|pidof|killall' tests/`) — 0 un-scoped matchers remaining

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-flaky-overlapping-tests-627.md (all 20x overlapping stress suites, containers --check, and shellcheck green) · cost: unavailable · time: unavailable

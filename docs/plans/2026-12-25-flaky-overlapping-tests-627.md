# Implementation Plan: Fix Three Flaky / Overlapping Tests (`#627`)

## Problem & Confirmed Root Causes

Every suspected cause was traced in code and reproduced before planning:

1. **`tests/gate.test.sh` (`t_term_kills_the_gates_grandchildren`) and `tests/gate-mac.test.sh` (`t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac`) — un-scoped `pgrep -f` matches other runs' processes.**
   - **Confirmed (`tests/gate.test.sh:560,563,569`):** `t_term_kills_the_gates_grandchildren` checks `pgrep -f 'sleep 61.457'` against the whole host process table. Reproducing with a background `sleep 61.457` beside `bash tests/gate.test.sh` fails immediately with `FAIL: t_term_kills_the_gates_grandchildren — grandchild gone: want [no] got [yes]`.
   - **Confirmed sibling (`tests/gate-mac.test.sh:304`):** Auditing every `pgrep`, `pkill`, `ps`, `pidof`, and `killall` across `tests/` found a second un-scoped `pgrep -f` in `t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac`: `pgrep -f 'codeo-gate\.XXXXXX'`, which matches `mac_remote_cmd` (`sh -c ... codeo-gate.XXXXXX ...`) of any overlapping `gate-mac.test.sh` run. Reproducing with a background `codeo-gate.XXXXXX` process beside `bash tests/gate-mac.test.sh` fails immediately with `FAIL: t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac — no mac-check left: want [] got [<pid>]`.
   - All other `ps`/`pgrep`/`pkill` calls in `tests/` were audited and confirmed scoped (to a per-case `$tmp`, a recorded PID, own PID/PGID, or a throwaway UID, or inside fake-command stubs).

2. **`tests/agy-boundary-real.test.sh` — overlapping runs reap each other's live throwaway OS users and race on host-wide `/etc/passwd` checks.**
   - **Confirmed:** Each run sets `HOME=$root/home` and `XDG_STATE_HOME=$root/state` under a unique `mktemp -d`, while creating real OS users (`codeo-agy-<8 hex>`) in the shared `/etc/passwd` with GECOS comment `codeo-agy-boundary uid=<invoker_uid>`. When two runs overlap (both pass `gate()` before a user exists or in the brief gap between cases), Run B's `boundary_up` runs `boundary_reap` (`lib/agy-boundary.sh:314-322,417`), scans `getent passwd` for `codeo-agy-boundary uid=<me>`, sees no `.state`/`.tmp` file in Run B's `$XDG_STATE_HOME/codeo/agy-boundary`, and immediately tears down Run A's live user (`reaped: codeo-agy-<A>`). Reproduced with `tests/fixtures/agy-boundary-shims.sh` + `scripts/agy-boundary.sh` (Run B printed `reaped: codeo-agy-91d6d967`, Run A observed `A-USER-DELETED:codeo-agy-91d6d967`), matching the exact `session returned 3: reaped: codeo-agy-…` failure observed in `#571/plan.md`. Furthermore, `case_scratch_under_a_private_parent` asserts zero host `codeo-agy-*` users (`getent passwd | grep -c '^codeo-agy-'`) and `case_sigkill_then_reap` asserts exact `"reaped: $user"` output. (The concurrent-DB cleanup in `lib/agy-boundary.sh` is tracked in `#617` and explicitly out of scope.)
   - Additionally, `case_nothing_left_interrupt` and `case_sigkill_then_reap` poll only 10 s for background `boundary_up` (which runs a full-filesystem `find` walk) plus sleeper startup; under heavy disk/CPU load that window can time out.

3. **`tests/cmd-mode.test.sh` (`build_adds_the_devcontainer_metadata_label`) — `SIGPIPE` (`rc=141`) race in `printf ... | docker build -` under `set -o pipefail`.**
   - **Confirmed:** `templates/containers/.devcontainer/codeo-container.sh:1121` (`add_metadata`, rendered to `.devcontainer/codeo-container.sh`) pipes `printf 'FROM @CODENAME@-dev:%s\n' "$name" | docker build -t "@CODENAME@-dev:$name" --label "devcontainer.metadata=$json" - >/dev/null 2>&1` under `set -euo pipefail`. The stub `docker` in `tests/cmd-mode.test.sh` does not drain stdin on `build -t ... -` and exits 0 immediately. Under CPU contention, the stub frequently exits before the left-hand `printf` subshell writes, so `printf` receives `SIGPIPE` (exit 141); `pipefail` causes `if !` to treat the label build as failed and emit `codeo-container: note: no devcontainer.metadata: the label build failed; ...`, failing `build_adds_the_devcontainer_metadata_label` (which is the only fresh-build case asserting that stderr lacks `note: no devcontainer.metadata`). Reproduced directly under 1-CPU 8-worker contention (5/8 workers hit `rc=141` within 118 iterations; matches CI failure recorded in `.codeo/done/402/qc.md:409`). The identical `printf '%s\n' "$record" | docker exec -i ...` pattern also appears in `ensure_record` (`codeo-container.sh:1967`).

## Changes

1. **PID-scoped grandchild checks in `tests/gate.test.sh`:**
   - In `t_term_kills_the_gates_grandchildren`, have the grandchild `bash -c` atomically record its own PID (`echo $$ >$pidfile.tmp && mv $pidfile.tmp $pidfile`) before `exec sleep 61.457`.
   - Replace all three `pgrep -f 'sleep 61.457'` calls with a Bash 3.2/BSD-portable PID check (`ps -o stat=,args= -p "$gpid"`) verifying only that specific `$gpid` is alive (non-zombie) and running `sleep 61.457` before `TERM`, and gone after `TERM`. Raise the readiness poll ceiling to 30 s to tolerate heavy load without slowing fast runs.

2. **PID-scoped remote-job checks in `tests/gate-mac.test.sh` and `tests/fixtures/gate-lib.sh`:**
   - In `tests/fixtures/gate-lib.sh`'s `ssh` stub, record each launched remote shell's PID (`$!`) into `"$here/ssh-remote.pids"` (inside this run's `$stubs` directory).
   - In `tests/gate-mac.test.sh`:
     - Make `is_alive` portable (`ps -o stat= -p "$1"`, checking non-empty and not `Z*`).
     - In `t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac`, record the `mac-check.sh` PID atomically to `$scratch/mac-pid` and replace `pgrep -f 'codeo-gate\.XXXXXX'` with `wait_gone` checks against every PID recorded in `$stubs/ssh-remote.pids` and (if created) `$scratch/mac-pid`.

3. **Per-host serialization of `tests/agy-boundary-real.test.sh` (test isolation, leaving `lib/agy-boundary.sh` untouched):**
   - Split `gate()` into `preflight()` (Linux, `sudo -n true`, `useradd`/`userdel`/`runuser`/`flock` check) and the pre-existing `codeo-agy-*` check.
   - After `preflight()` passes and before checking for pre-existing `codeo-agy-*` users, acquire an exclusive `flock` on fd 6 against a stable per-invoker lock file resolved from the user's real `/etc/passwd` home (`~/.local/state/codeo/codeo-agy-boundary-real-test-<uid>.lock`, falling back to `/tmp`).
   - Close fd 6 (`6>&-`) on each case subshell and on `cleanup`'s `"$cli" reap` so no child or orphaned body inherits the lock; the top-level test script holds fd 6 until `EXIT` finishes `cleanup`.
   - Raise the sleeper-start poll ceiling in `case_nothing_left_interrupt` and `case_sigkill_then_reap` from 10 s to 60 s.

4. **Eliminate the `SIGPIPE` pipe race in `codeo-container.sh` and drain stdin in `tests/cmd-mode.test.sh`:**
   - In `templates/containers/.devcontainer/codeo-container.sh`, replace `printf ... | docker ...` with a Bash 3.2-portable here-string (`<<<`) in `add_metadata` (`<<<"FROM @CODENAME@-dev:$name"`) and `ensure_record` (`<<<"$record"`), removing the pipeline and any `SIGPIPE` under `pipefail`.
   - Re-stamp and render with `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (updating `.devcontainer/codeo-container.sh` and `templates/containers.manifest`).
   - In `tests/cmd-mode.test.sh`, have the `docker` stub drain stdin on `build ... -` (`IFS= read -r -d "" _ || true`) so the stub matches real `docker build -`.

5. **Changelog (`changelog.d/627.md`):**
   - Add a `Fixed` fragment summarizing the three reliability fixes and the sibling `gate-mac.test.sh` fix.

## Verification

- Run each of `tests/gate.test.sh`, `tests/gate-mac.test.sh`, `tests/agy-boundary-real.test.sh`, and `tests/cmd-mode.test.sh` 20 consecutive times with concurrent overlapping load / a second suite run beside them.
- Verify `tests/agy-boundary-real.test.sh` lock serialization under overlap with shims (in addition to host runs) since this machine requires interactive sudo for `sudo -n`.
- Verify zero un-scoped `pgrep`/`pkill`/`ps` matchers across `tests/`.
- Run `bash tools/shellcheck.sh` and `bash scripts/containers.sh --check`.

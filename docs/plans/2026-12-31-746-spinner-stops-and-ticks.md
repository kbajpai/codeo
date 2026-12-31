# Plan: Fix remaining spinner stops and guarded tick waits (#746)

## Goal

Eliminate the remaining `SIGTERM` + `wait` spinner-stop hang patterns and unguarded `read -r -t <tick> <> <(:)` busy-loop sites across `install.sh`, `codeo`, `codeo-pool.sh`, `codeo-container.sh`, `scripts/gate.sh`, and `scripts/release.sh`, and widen the `lib/ui.sh` comment beyond Bash 5.2.

## Design

1. **Unconditional `SIGKILL` spinner stops with child reaping (matching `#733` `lib/ui.sh`):**
   - Update `inst_spin_stop` (`install.sh`), `prog_spin_stop` (`templates/containers/.devcontainer/codeo` and `.devcontainer/codeo`), `pool_spin_stop` (`templates/containers/.devcontainer/codeo-pool.sh` and `.devcontainer/codeo-pool.sh`), and `cap_spin_stop` (`templates/containers/.devcontainer/codeo-container.sh` and `.devcontainer/codeo-container.sh`) to freeze the spinner subshell (`kill -STOP`), kill any direct children (`pgrep -P`), send `kill -KILL`, and reap with `wait`.
   - Update `gate_prog_spin_stop` (`scripts/gate.sh`) similarly so if `gate_prog_spin_start` falls back to `sleep` (on macOS/BSD where `<> <(:)` is refused), no `sleep` child survives the stop, and widen its Bash 5.2 comment.
   - Update `rel_dry_test_watch_stop` (`scripts/release.sh`) to freeze (`kill -STOP`) before `_codeo_kill_tree KILL` so a killed `sleep` child cannot emit a job-control `Killed` line on the TTY.
2. **Guarded `read -r -t` ticks with `sleep` fallback (`2>/dev/null <> <(:)`):**
   - In `inst_spin_start` (`install.sh`), `prog_spin_start` (`codeo`), `pool_spin_start` (`codeo-pool.sh`), `cap_spin_start` (`codeo-container.sh`), `gate_prog_spin_start` (`scripts/gate.sh`), `rel_dry_test_watch_start` (`scripts/release.sh`), and `rel_gate_watch_start` (`scripts/release.sh`), run `read -r -t "$tick" _ 2>/dev/null <> <(:) || rr=$?` on Bash 4+ and fall back to `command -v sleep >/dev/null 2>&1 || exit 0; sleep "$tick" & sp=$!; wait "$sp" || exit 0; sp=""` whenever `((rr <= 128))`.
   - In `gate_kill_group` (`scripts/gate.sh`), check `rr=0; read -r -t 0.1 _ 2>/dev/null <> <(:) || rr=$?` and when `((rr <= 128))`, wait with `sleep 0.1 2>/dev/null || sleep 1 2>/dev/null || break` when `sleep` is available (else `break`).
   - Putting `2>/dev/null` before `<> <(:)` ensures bash's open failure stays silent on macOS/BSD.
3. **`lib/ui.sh` comment:**
   - Broaden line 93's comment from `Bash 5.2` to `Bash (seen on 4.4, 5.2 and 5.3)`.
4. **Template stamp & sync:**
   - Run `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` so `templates/containers.manifest` and `.devcontainer/{codeo,codeo-pool.sh,codeo-container.sh}` stay in exact sync.
5. **Tests & changelog:**
   - Add `tests/spinner-stops.test.sh` (and add `^spinner-stops` to `tests/mac-check.sh`) covering:
     - All four spinner stops under dropped `SIGTERM` (both `read-tick` and `sleep-tick` modes, verifying return, zero surviving spinner/child processes, erased line, no `Killed` notice, and bare-`PATH` return).
     - All six listed tick sites under refused `<> <(:)` (silent stderr, `rr` in `1..128`, non-busy-looping frame rate / wait duration).
     - `lib/ui.sh` comment check.
   - Add `changelog.d/746.md`.

## Tasks

1. Update `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `scripts/release.sh`, and `templates/containers/.devcontainer/{codeo,codeo-pool.sh,codeo-container.sh}`.
2. Stamp and sync container templates (`scripts/containers.sh --stamp && scripts/containers.sh --force`).
3. Add `tests/spinner-stops.test.sh`, add `^spinner-stops` to `tests/mac-check.sh`, and add `changelog.d/746.md`.
4. Verify with `tests/spinner-stops.test.sh`, `scripts/containers.sh --check`, `tools/shellcheck.sh`, and `/codeo:qc`.

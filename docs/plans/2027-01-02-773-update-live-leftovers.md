# Fix `tests/update-live.sh` Restore Busy Worker & #759 Leftovers (#773)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix the busy-worker restore bug (F16) and all remaining #759 QC leftovers (F13, F15, F17–F24) in `tests/update-live.sh` and `tests/update-live.test.sh`.

**Architecture:** Track which workers may still be running a step back (`maybe_busy` + `current_step_worker`, excluding workers whose step back printed `<name>: failed: could not connect` for F24), bound `settle` strictly within `drain_limit` by passing remaining budget to `worker_ssh` (F20), skip unsettled workers during both normal and trap restores by updating only settled workers via `--host <name>` (F16), verify post-restore state with `--check` and worker `codeo:` notes so failed host plugin updates are never reported as `restored` (F13), emit `XDG_DATA_HOME` and `CODEO_HOME` in `restore_command` (F15), rename the post-restore version phase label to `after restore` (F17), preserve `errexit` state in `run` and tolerate log write errors in `say` (F18), report unsettled workers in `conclude` on every exit (F19), pass `--` to `tee` for `--out` paths starting with `-` (F22), document SIGTERM behaviour in the header (F20), and update `tests/update-live.test.sh` (F21, F23, plus TDD tests for all behaviour changes).

**Tech Stack:** Plain Bash (4.3+ with BSD/macOS tools), `tools/shellcheck.sh`, `tests/update-live.test.sh`.

**Global Constraints:**
- Plain bash only; no Python in committed files.
- Bash 4.3+ and BSD/macOS tool portability (no GNU-only flags, no hardcoded system `PATH` entries).
- `set -euo pipefail` safety (no producer piped into early-exiting reader).
- No documentation page under `docs/` moves (only `tests/update-live.sh`'s header and `changelog.d/773.md`).

### File Structure
- `tests/update-live.sh` — fix F16, F13, F15, F17–F20, F22, F24 and update header comment
- `tests/update-live.test.sh` — fix F21, F23, update existing tests for F13/F16/F17, and add regression tests for all fixed behaviours
- `changelog.d/773.md` — changelog fragment

---

### Task 1: Fix `tests/update-live.sh` (F16, F13, F15, F17–F20, F22, F24)

- [ ] **Step 1:** Update `tests/update-live.sh`:
  - Update header comment (F20: note SIGTERM sent to script alone waits for current `codeo` call; clarify busy/unprobeable workers are excluded from restore while other workers are restored via `--host`).
  - `say`: guard log append with `2>/dev/null || true` after startup writability check so `/dev/full` during restore never aborts `restore`, `remove_scratch`, or `summary` (F18).
  - `run`: save/restore `errexit` (`had_e`), capture output to `$scratch/last.out`, and invoke `tee -a -- "$log" "$scratch/last.out"` (F18, F22, F13, F24).
  - `worker_ssh`: accept optional 6th argument `limit_override` (default `$read_limit`) so `settle` never exceeds `drain_limit` (F20).
  - `settle`: accept the subset of workers that may still be running (`maybe_busy` + `current_step_worker`), skip immediately when empty, enforce `drain_limit` inside the worker loop before each probe, and pass `min(remaining, read_limit)` to `worker_ssh` (F20, F24).
  - `restore_command`: preserve `CODEO_HOME` even when `CODEO_SERVE_HOME` or `--pool` is set, and preserve `XDG_DATA_HOME` when it determines `serve_home` (F15).
  - `restore`: exclude `$unsettled` workers from updates (call `run update` when `unsettled` is empty, else `run update --host "$name"` per settled worker only); detect worker `codeo:` notes in restore output and run post-restore `--check` (pool-wide or `--host` per settled worker) when update exits 0 so failed host plugin updates are never reported as `restored` (F16, F13); pass `"after restore"` to `worker_versions` (F17); set `unsettled_reported=1` when reporting `not restored:$left`.
  - Main flow & `conclude`: track `maybe_busy` (skipping workers whose step back printed `^<name>: failed: could not connect$`, F24) and `current_step_worker`; when `unsettled` is non-empty on the normal path, update only settled workers via `--host` instead of pool-wide `update` (F16); report any unreported `unsettled` workers in `conclude` on every exit path including interrupts after plain update (F19).
- [ ] **Step 2 (Proof of done):** Run `bash -n tests/update-live.sh && bash tools/shellcheck.sh tests/update-live.sh` and verify exit 0.

### Task 2: Update & add regression tests in `tests/update-live.test.sh` (F21, F23, and all behaviour fixes)

- [ ] **Step 1:** Update `tests/update-live.test.sh`:
  - Fix stale `pool_live` comment above `pool_setup` (F23).
  - Guard `t_probe_finds_a_running_step_back_and_not_itself` to skip cleanly when `pgrep` is absent (F21).
  - Update existing restore tests (`t_interrupted_run_restores`, `t_broken_stdout_pipe_still_restores`, `t_pool_home_is_removed_after_the_restore`, `t_restore_reads_every_version_again`, `t_worker_still_busy_or_unprobeable_is_not_restored`) for F13 post-restore `--check`, F16 settled-only `--host` restore, and F17 `"after restore"` phase label.
  - Add new test cases covering:
    - Busy/unprobeable worker receives NO `codeo update` while other workers are restored via `--host` and logged with restore command (F16).
    - Failed host plugin update during restore (both via `codeo: note:` stderr and `--check` exit 100) is NOT reported as `restored` (F13).
    - `restore_command` preserves `XDG_DATA_HOME`, and `CODEO_HOME` alongside `CODEO_SERVE_HOME` and `--pool` (F15).
    - Restore continues to verdict, summary, and scratch removal when log write fails (`/dev/full`) (F18).
    - Interrupt after successful settled-worker update still logs `not restored` for unsettled worker (F19).
    - `settle` honours `drain_limit` with hanging workers instead of overrunning per worker (F20).
    - First signal sent to process group (`-$pid`) restores cleanly (F21).
    - `--out -dash.log` writes output to both log and stdout (F22).
    - Step back failing with `<worker>: failed: could not connect` skips `settle` wait and `not restored` (F24).
- [ ] **Step 2 (Proof of done):** Run `bash tests/run.sh '^update-live' gnu-free.test pipefail-safe system-path` and `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`, confirming exit 0 and `all cases passed`. Commit Tasks 1–2.

### Task 3: Add changelog fragment

- [ ] **Step 1:** Create `changelog.d/773.md`.
- [ ] **Step 2 (Proof of done):** Run `bash tools/changelog.sh cat >/dev/null` and `bash tests/run.sh '^update-live'`, confirming exit 0. Commit Task 3.

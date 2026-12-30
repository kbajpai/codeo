# Preserve Default `SIGINT` in TTY `release.sh` Gate/Dry-Run and Scrub `ANTIGRAVITY_*` in `tests/run.sh` (#729)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` to execute this plan task-by-task.

**Goal:** Run TTY `--dry-run` tests and gate commands in the foreground of `scripts/release.sh` (with the progress watcher running in the background) so child processes inherit default `SIGINT`/`SIGQUIT`, and scrub `ANTIGRAVITY_*` environment variables in `tests/run.sh`.

**Architecture:**
- **`scripts/release.sh`:** Start `rel_gate_watch_start` / `rel_dry_test_watch_start` BEFORE running `(cd ... && "$@") >"$log" 2>&1 || rc=$?` in the foreground, then call `rel_dry_test_watch_stop`. Remove `_rel_child_pid` (no longer needed because the child is foreground and receives terminal `SIGINT` directly).
- **`tests/run.sh`:** Add `ANTIGRAVITY_*` to the environment scrub `case` block alongside `CODEO_*`.
- **Tests:** Add a TTY `SIGINT` check to `tests/release-runner.test.sh` (a stub `--dry-run` test that sends `kill -INT $$` and asserts exit `130` / signal termination, proving `SIGINT` is not `SIG_IGN`) and an `ANTIGRAVITY_*` scrub test in `tests/run.test.sh`.

## File Structure

- `scripts/release.sh`
- `tests/run.sh`
- `tests/release-runner.test.sh`
- `tests/run.test.sh`
- `changelog.d/729.md`

## Tasks

- [ ] **Task 1: Run TTY gate/dry-run commands in the foreground in `scripts/release.sh` and add TTY `SIGINT` regression test (TDD)**
  - Add a TTY `--dry-run` test in `tests/release-runner.test.sh` verifying that a child test script sending `kill -INT $$` to itself is interrupted (non-zero, not ignored).
  - Update `rel_run_gate_cmd` and Step 5 `--dry-run` TTY path in `scripts/release.sh` to start the watcher first and run the command in the foreground.
  - **Proof of done:** `bash tests/release-runner.test.sh` and `bash tools/shellcheck.sh` exit `0`.

- [ ] **Task 2: Scrub `ANTIGRAVITY_*` in `tests/run.sh` and add regression test + changelog (TDD)**
  - Add `ANTIGRAVITY_*` scrubbing check in `tests/run.test.sh`.
  - Add `ANTIGRAVITY_*` to the scrub loop in `tests/run.sh` and write `changelog.d/729.md`.
  - **Proof of done:** `bash tests/run.sh '^run.test' '^pool-scheduling' '^gnu-free.test' '^pipefail-safe' '^env-docs'` exits `0`.

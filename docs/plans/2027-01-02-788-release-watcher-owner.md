# Subshell Ownership Guard for Release Progress Watcher (#788)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ensure only the shell that started `scripts/release.sh`'s progress watcher can stop or replace it, so calling `rel_dry_test_watch_stop` from a subshell leaves the parent's watcher running while the parent still stops its watcher and restores the cursor on normal exit and on interrupt, staying Bash 3.2 and BSD safe.

**Architecture:** Mirror `#760`'s `${BASH_SUBSHELL:-0}` ownership pattern from `lib/ui.sh` (`_ui_spin_owner`) and `scripts/gate.sh` (`gate_prog_spin_owner`) in `scripts/release.sh`:
1. Declare `_rel_watch_owner=""` beside `_rel_watch_pid=""`.
2. In `rel_dry_test_watch_stop`, when `_rel_watch_pid` is non-empty, return `0` immediately unless `${BASH_SUBSHELL:-0} == ${_rel_watch_owner:-0}`; when stopping in the owning shell, clear `_rel_watch_owner=""` alongside `_rel_watch_pid=""`.
3. In both `rel_dry_test_watch_start` and `rel_gate_watch_start`, return `0` immediately if `_rel_watch_pid` is non-empty and `${BASH_SUBSHELL:-0} != ${_rel_watch_owner:-0}` (so a subshell cannot overwrite or compete with the parent's active watcher), and record `_rel_watch_owner=${BASH_SUBSHELL:-0}` immediately after `_rel_watch_pid=$!`.
4. Cursor restoration continues to delegate to `lib/ui.sh`'s `ui_cursor_hide` / `ui_cursor_show`, which already track `_ui_cursor_owner=${BASH_SUBSHELL:-0}`.
5. Add PTY regression tests in `tests/spinner-stops.test.sh` covering subshell `rel_dry_test_watch_stop` / start calls, parent cleanup on normal exit (`EXIT` trap -> `rel_cleanup`), and parent cleanup on `SIGINT` (`INT` trap -> `rel_cleanup; exit 130`), verifying both watcher termination and cursor restoration (`\033[?25h`) for both `rel_dry_test_watch_start` and `rel_gate_watch_start`.

**Tech Stack:** Plain Bash (3.2+ and BSD-safe), `lib/ui.sh`, `tools/shellcheck.sh`, `tests/spinner-stops.test.sh`.

**Global Constraints:**
- Plain bash only; no Python in committed files.
- Bash 3.2 and macOS/BSD portable (`${BASH_SUBSHELL:-0}`, no `$BASHPID`, no GNU-only flags).
- `set -euo pipefail` safe (`tests/pipefail-safe.test.sh`).
- No hardcoded system directories in test `PATH` (`tests/system-path.test.sh`).
- No page under `docs/` moves; record the change in `changelog.d/788.md`.

### File Structure
- `scripts/release.sh` — declare `_rel_watch_owner=""`, guard `rel_dry_test_watch_stop`, `rel_dry_test_watch_start`, and `rel_gate_watch_start` on `${BASH_SUBSHELL:-0}` ownership.
- `tests/spinner-stops.test.sh` — initialize `_rel_watch_owner=""` in `prepare_libs`, add `rel-dry` and `rel-gate` to `t_subshell_does_not_kill_parent_spinner`, and add `t_release_watch_owner_exit_and_interrupt` exercising subshell stop calls plus parent watcher stop and cursor restoration on both normal exit and `SIGINT` interrupt.
- `changelog.d/788.md` — changelog fragment.

---

### Task 1: Guard `scripts/release.sh` progress watcher with `_rel_watch_owner`

- [ ] **Step 1:** Declare `_rel_watch_owner=""` beside `_rel_watch_pid=""` in `scripts/release.sh`.
- [ ] **Step 2:** In `rel_dry_test_watch_stop`, check `[[ "${BASH_SUBSHELL:-0}" == "${_rel_watch_owner:-0}" ]] || return 0` when `_rel_watch_pid` is non-empty, and clear `_rel_watch_owner=""` when stopping.
- [ ] **Step 3:** In `rel_dry_test_watch_start` and `rel_gate_watch_start`, return `0` when `_rel_watch_pid` is non-empty and `${BASH_SUBSHELL:-0} != ${_rel_watch_owner:-0}`, and set `_rel_watch_owner=${BASH_SUBSHELL:-0}` right after `_rel_watch_pid=$!`.
- [ ] **Step 4 (Proof of done):** Run `bash tools/shellcheck.sh` and `bash -n scripts/release.sh` and confirm exit 0.

### Task 2: Add PTY regression tests for subshell stop, normal exit, and interrupt

- [ ] **Step 1:** Update `prepare_libs()` in `tests/spinner-stops.test.sh` to initialize `_rel_watch_owner=""` in `$scratch/libs/release.sh` and build `$scratch/libs/release-traps.sh` extracting `rel_dry_test_watch_stop`, `rel_cleanup`, the verbatim `EXIT`/`INT`/`TERM` traps, and both watcher start functions from `scripts/release.sh`.
- [ ] **Step 2:** Add `rel-dry` and `rel-gate` entries to `t_subshell_does_not_kill_parent_spinner`.
- [ ] **Step 3:** Add `t_release_watch_owner_exit_and_interrupt` verifying for both `rel_dry_test_watch_start` and `rel_gate_watch_start` that:
  1. Calling `rel_dry_test_watch_stop` (and start) from a subshell, command substitution, and nested subshell leaves the parent's watcher alive and does not restore the cursor early.
  2. On normal exit (`EXIT` trap -> `rel_cleanup`), the parent stops and reaps the watcher and restores the cursor (`\033[?25h`) with zero `Killed` output.
  3. On `SIGINT` (`INT` trap -> `rel_cleanup; exit 130`), the parent exits `130`, stops and reaps the watcher, and restores the cursor (`\033[?25h`) with zero `Killed` output.
- [ ] **Step 4 (Proof of done):** Run `bash tools/shellcheck.sh` and `bash tests/run.sh release spinner-stops gnu-free pipefail-safe system-path script-help` and confirm exit 0.

### Task 3: Add changelog fragment

- [ ] **Step 1:** Create `changelog.d/788.md`.
- [ ] **Step 2 (Proof of done):** Run `bash tools/changelog.sh cat >/dev/null` and `bash tests/run.sh changelog` and confirm exit 0.

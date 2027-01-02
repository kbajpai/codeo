# Subshell Ownership Guard for Spinner Helpers (#760)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prevent subshells and command substitutions from stopping, signalling, or replacing a parent shell's active spinner across all six spinner helpers, eliminating `Killed` job-control output on stderr (including `codeo go` steps `[2/7] branch` and `[6/7] verify`) while preserving Bash 3.2 / macOS portability and `#733`/`#746` immediate-stop behaviour in the owning shell.

**Architecture:** Track the owning subshell nesting depth (`${BASH_SUBSHELL:-0}`, available since Bash 3.0) in a companion `*_spin_owner` (and `*_cursor_owner`) variable beside each spinner PID variable across all six helpers (`templates/containers/.devcontainer/codeo`, `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-container.sh`). When a spinner is active (`*_spin_pid` non-empty) and `${BASH_SUBSHELL:-0} != ${*_spin_owner:-0}`, both `*_spin_stop` and `*_spin_start` return `0` immediately without signalling the parent spinner, altering cursor state, or spawning a competing spinner. `*_cursor_show` likewise only restores the cursor in the shell depth that hid it (`${BASH_SUBSHELL:-0} == ${*_cursor_owner:-0}`). Sync container templates via `scripts/containers.sh` and add PTY regression tests in `tests/spinner-stops.test.sh`.

**Tech Stack:** Plain Bash (3.2+ for `lib/ui.sh`, `install.sh`, `codeo-pool.sh`, `codeo-container.sh`; 4.3+ for `codeo`, `gate.sh`), `scripts/containers.sh`, `tools/shellcheck.sh`, `tests/spinner-stops.test.sh`.

**Global Constraints:**
- Plain bash only; no Python in committed files.
- Strict Bash 3.2 portability in `lib/ui.sh`, `install.sh`, `codeo-pool.sh`, and `codeo-container.sh` (use `$BASH_SUBSHELL`, never `$BASHPID`).
- `set -euo pipefail` safety (no producer piped into early-exiting reader).
- After editing templates under `templates/containers/`, run `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, and `bash scripts/containers.sh --check`.
- No documentation page under `docs/` moves (internal UI/spinner bugfix; `changelog.d/760.md` is added).

### File Structure
- `templates/containers/.devcontainer/codeo` — add `prog_spin_owner` / `prog_cursor_owner` guards to `prog_spin_start`, `prog_spin_stop`, `prog_cursor_hide`/`show`
- `templates/containers/.devcontainer/codeo-pool.sh` — add `pool_spin_owner` / `pool_cursor_owner` guards to `pool_spin_start`, `pool_spin_stop`, `pool_cursor_hide`/`show`
- `templates/containers/.devcontainer/codeo-container.sh` — add `cap_spin_owner` / `cap_cursor_owner` guards to `cap_spin_start`, `cap_spin_stop`, `cap_cursor_hide`/`show`
- `templates/containers.manifest` — updated by `scripts/containers.sh --stamp`
- `.devcontainer/codeo`, `.devcontainer/codeo-pool.sh`, `.devcontainer/codeo-container.sh` — synced by `scripts/containers.sh --force`
- `lib/ui.sh` — add `_ui_spin_owner` / `_ui_cursor_owner` guards to `ui_spin_start`, `ui_spin_stop`, `ui_cursor_hide`/`show`
- `install.sh` — add `inst_spin_owner` / `inst_cursor_owner` guards to `inst_spin_start`, `inst_spin_stop`, `inst_cursor_hide`/`show`
- `scripts/gate.sh` — add `gate_prog_spin_owner` guard to `gate_prog_spin_start` and `gate_prog_spin_stop`
- `tests/spinner-stops.test.sh` — update `prepare_libs` and add PTY subshell-ownership regression tests for all six spinner helpers plus a `codeo go` `prog_step_start` + `out=$(prog_transient_start ...; prog_transient_clear)` + `prog_step_done` test
- `changelog.d/760.md` — changelog fragment

---

### Task 1: Guard all six spinner helpers with `$BASH_SUBSHELL` ownership

- [ ] **Step 1:** Update `templates/containers/.devcontainer/codeo`, `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, and `templates/containers/.devcontainer/codeo-container.sh` to record `*_spin_owner=${BASH_SUBSHELL:-0}` on start (and `*_cursor_owner=${BASH_SUBSHELL:-0}` on cursor hide), return `0` immediately from `*_spin_stop` and `*_spin_start` when a spinner is active at a different `BASH_SUBSHELL` depth, and guard `*_cursor_show` on `${BASH_SUBSHELL:-0} == ${*_cursor_owner:-0}`.
- [ ] **Step 2:** Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- [ ] **Step 3 (Proof of done):** Run `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` and `bash -n .devcontainer/codeo-pool.sh .devcontainer/codeo-container.sh lib/ui.sh install.sh` and confirm exit 0.

### Task 2: Add subshell-ownership regression tests in `tests/spinner-stops.test.sh`

- [ ] **Step 1:** Update `prepare_libs()` in `tests/spinner-stops.test.sh` to initialize the new `*_spin_owner` and `*_cursor_owner` variables, and add tests verifying:
  1. For all six helpers (`prog`, `ui`, `inst`, `gate_prog`, `pool`, `cap`), calling `*_spin_stop` and `*_spin_start` from a command substitution `out=$(...)` and a subshell `(...)` while a parent spinner is active leaves the parent's spinner PID alive (`kill -0`), emits zero `Killed` job-control output on the PTY, and allows the parent shell to stop and reap its spinner cleanly afterward.
  2. Reproducing the `codeo go` sequence (`prog_step_start "[2/7] branch" ...` → `out=$(prog_transient_start ...; prog_transient_clear; echo ok)` → `prog_step_done`) on a PTY settles cleanly with `✓ [2/7] branch`, zero `Killed` output, and no leftover spinner process.
  3. A subshell with no active parent spinner can still start and stop its own spinner cleanly.
- [ ] **Step 2 (Proof of done):** Run `bash tests/run.sh spinner-stops ui.test serve-portable cmd-mode gnu-free.test pipefail-safe system-path` and confirm exit 0 (`all cases passed`). Commit Tasks 1–2.

### Task 3: Add changelog fragment

- [ ] **Step 1:** Create `changelog.d/760.md`.
- [ ] **Step 2 (Proof of done):** Run `bash tools/changelog.sh cat >/dev/null` and `bash scripts/containers.sh --check`, confirming exit 0. Commit Task 3.

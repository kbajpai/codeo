# Fix `upd_cleanup` Exit Cleanup & Status Preservation (#772)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ensure `upd_cleanup` in `codeo update` attempts every removal even when an earlier removal fails, keeps failure messages visible on stderr, and preserves the run's exit status (0 on success, 130 on SIGINT, 143 on SIGTERM, or any other non-zero exit code).

**Architecture:** Save `local status=$?` at the top of `upd_cleanup` in `templates/containers/.devcontainer/codeo`, guard `prog_spin_stop` and both `rm` commands with `|| true` so `set -e` never aborts the `EXIT` trap early, and finish with `return "$status"`. Sync managed container templates and add TDD regression tests in `tests/codeo-command-update-3.test.sh` plus a `changelog.d/772.md` fragment.

**Tech Stack:** Plain Bash (4.3+ with BSD/macOS tools), `scripts/containers.sh`, `tools/shellcheck.sh`, `tests/codeo-command-update-3.test.sh`.

**Global Constraints:**
- Plain bash only; no Python in committed files.
- Bash 4.3+ and BSD/macOS tool portability (no GNU-only flags, no hardcoded system `PATH` entries).
- `set -euo pipefail` safety (no producer piped into early-exiting reader).
- Update `templates/containers/.devcontainer/codeo`, then run `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, and `bash scripts/containers.sh --check`.
- No documentation page under `docs/` moves (internal `EXIT` trap bugfix; `changelog.d/772.md` is added).

### File Structure
- `templates/containers/.devcontainer/codeo` — fix `upd_cleanup`
- `templates/containers.manifest` — updated by `scripts/containers.sh --stamp`
- `.devcontainer/codeo` — synced by `scripts/containers.sh --force`
- `tests/codeo-command-update-3.test.sh` — add regression test covering failing first removal, second removal still running, stderr error output, and preserved exit codes (0, 130, 143, 100/non-zero)
- `changelog.d/772.md` — changelog fragment

---

### Task 1: Guard `upd_cleanup` removals and preserve exit status (TDD)

- [ ] **Step 1 (RED):** Add `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` to `tests/codeo-command-update-3.test.sh` (and register it in `cases=( ... )`), testing:
  1. Direct `upd_cleanup` execution under `set -euo pipefail` as `EXIT` trap with `upd_tmp` and `upd_new` set and a stub `rm` that fails on the first removal (`upd_tmp`), across four exit paths: `exit 0` (must exit 0), `SIGINT` via `trap 'exit 130' INT` (must exit 130), `SIGTERM` via `trap 'exit 143' TERM` (must exit 143), and `exit 7` (must exit 7); verify in every case that the second removal (`upd_new`) still runs (file removed) and the failed removal's error appears on stderr.
  2. Real `codeo update` and `codeo update --check` runs with stubbed `rm` failing on `upd_tmp` removal: verify a successful `codeo update` exits `0` with stderr error visible, and `codeo update --check` with changes available exits `100` (not `1`) with stderr error visible.
  Run `bash tests/run.sh codeo-command-update-3` and confirm the new case fails on current `upd_cleanup`.
- [ ] **Step 2 (GREEN):** Update `upd_cleanup` in `templates/containers/.devcontainer/codeo`:
  ```bash
  upd_cleanup() {
      local status=$?
      [[ -z "$upd_err_fd" ]] || exec 2>&"$upd_err_fd" || true
      prog_spin_stop || true
      [[ -z "$upd_tmp" ]] || rm -rf "$upd_tmp" || true
      [[ -z "$upd_new" ]] || rm -f "$upd_new" || true
      return "$status"
  }
  ```
- [ ] **Step 3:** Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- [ ] **Step 4 (Proof of done):** Run `bash tests/run.sh codeo-command-update-3 codeo-command-cases` and `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` and confirm both exit 0 with `all cases passed`. Commit changes for Task 1.

### Task 2: Add changelog fragment and portability checks

- [ ] **Step 1:** Create `changelog.d/772.md` documenting the `upd_cleanup` fix.
- [ ] **Step 2 (Proof of done):** Run `bash tools/changelog.sh cat >/dev/null`, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`, and `bash tests/run.sh codeo-command-update-3 codeo-command-cases gnu-free pipefail-safe system-path`; confirm all exit 0. Commit Task 2.

> **REQUIRED SUB-SKILL:** Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task.

# Issue #763 — Fix Single-Engine `agy` Install Orphaned Spinner Leak

## Goal

Ensure single-engine `install.sh --plugin-only --engine agy` runs on an interactive TTY never leak an orphaned spinner or `sleep` background process on success or failure, never emit `Killed` job-control output, render `agy plugin install` output cleanly without spinner interleaving, and restore the terminal cursor on exit.

## Architecture

```mermaid
flowchart TD
    A["install_plugins (main shell, owns inst_spin_pid)"] --> B["ensure_agy_superpowers / ensure_agy_codeo"]
    B --> C["clone_and_install_agy* (regular function in main shell)"]
    C --> D["agy_clone_tmp=$(mktemp -d)"]
    C --> E["run_step: owns spinner -> inst_spin_stop -> print output -> inst_spin_start"]
    C --> F["normal return: rm -rf tmp; agy_clone_tmp=''"]
    C -->|die / INT / TERM| G["cli_cleanup: inst_spin_stop + rm -rf agy_clone_tmp"]
    A -->|dual-engine subshell| H["subshell EXIT trap: rm -rf agy_clone_tmp + write status"]
```

1. **Remove subshell wrapping from `clone_and_install_agy_superpowers` and `clone_and_install_agy`:** Convert both functions in `install.sh` from subshells `( ... )` to regular functions `{ ... }` using `local` variables, tracking their active temporary directory in a global `agy_clone_tmp` cleaned up both on normal return and in `cli_cleanup` (plus the dual-engine `agy` subshell's `EXIT` trap in `install_plugins`). This keeps single-engine `agy` installs in the spinner-owning shell so `run_step` and `say` pause, print cleanly without overlap, and resume the parent's spinner—and `inst_step_done` / `die` / `cli_cleanup` always reap it and restore the cursor.
2. **Guard `say` and `run_step` with spinner subshell ownership:** In `say()` and `run_step()`, only stop/resume the spinner when `[[ -n "$inst_spin_pid" && "${BASH_SUBSHELL:-0}" == "${inst_spin_owner:-0}" ]]` (matching `inst_spin_stop` and `inst_spin_start` from `#760`), guaranteeing that calling `say`, `run_step`, or `inst_spin_start` inside any subshell while a parent spinner is active never spawns an orphaned spinner.
3. **PTY regression tests:** Extend `tests/spinner-stops.test.sh` with end-to-end PTY tests running `install.sh --plugin-only --engine agy` (installing `codeo`, `superpowers`, and both; plus a failure path) verifying zero lingering spinner/sleep processes, zero `Killed` output, clean non-interleaved `agy plugin install` output, cursor restore (`\033[?25h`), and temp-dir cleanup, plus a subshell test calling `run_step`, `say`, and `inst_spin_start` while a parent spinner is active.

## Tech Stack

- Plain Bash 3.2+ (`install.sh` checked by `tests/mac-check.sh` and `tools/shellcheck.sh`)
- Existing PTY test harness (`tests/spinner-stops.test.sh` using `make_pty_run` from `tests/portable-helpers.sh`)

## Global Constraints

- Plain bash only; no Python in committed files.
- `install.sh` must remain Bash 3.2 / macOS-portable (`tests/mac-check.sh` and `tests/gnu-free.test.sh`).
- `set -euo pipefail` safe (no `SIGPIPE` pipelines).
- Preserve dual-engine subshell isolation added in `#626`.
- No documentation pages under `docs/` change (internal spinner lifecycle fix).

## File Structure

- `install.sh` — track `agy_clone_tmp`, clean it in `cli_cleanup` and the dual-engine `agy` subshell trap, convert `clone_and_install_agy_superpowers` and `clone_and_install_agy` to `{ ... }`, guard `say` and `run_step` with `${BASH_SUBSHELL:-0} == ${inst_spin_owner:-0}`.
- `tests/spinner-stops.test.sh` — add PTY regression tests for single-engine `agy` installs (success & failure) and subshell `run_step`/`say`/`inst_spin_start`.
- `changelog.d/763.md` — single-line changelog entry.

## Tasks

- [ ] **Task 1 — Fix `install.sh` `agy` clone functions and `say`/`run_step` ownership guards**
  - Add `agy_clone_tmp=""` alongside `cli_stage_dir=""` and clean it with `[[ -z ${agy_clone_tmp:-} ]] || rm -rf "$agy_clone_tmp"` in `cli_cleanup` and in the dual-engine `agy` subshell's `EXIT` trap inside `install_plugins`.
  - Convert `clone_and_install_agy_superpowers()` and `clone_and_install_agy()` from `( ... )` to `{ ... }` with `local` variables, setting `agy_clone_tmp=$tmp` right after `mktemp -d` and cleaning `rm -rf "$tmp"; agy_clone_tmp=""` before returning.
  - Guard `say()` and `run_step()` to only stop/resume the spinner when `[[ -n "$inst_spin_pid" && "${BASH_SUBSHELL:-0}" == "${inst_spin_owner:-0}" ]]`.
  - Proof of done: `bash tools/shellcheck.sh install.sh && bash tests/install.test.sh` exits 0.

- [ ] **Task 2 — Add PTY regression tests and changelog entry**
  - Add tests in `tests/spinner-stops.test.sh`:
    1. `t_install_subshell_say_run_step_no_orphan`: start parent `inst_spin_start` on a PTY, invoke `say`, `run_step`, and `inst_spin_start` inside a subshell, confirm parent spinner stays alive, no new spinner PID escapes the subshell, and `inst_spin_stop` leaves zero spinner/sleep children and zero `Killed` lines.
    2. `t_install_agy_single_engine_tty_lifecycle`: run real `install.sh --plugin-only --engine agy` on a PTY with stub `git` + stub `agy` (emitting multi-line output on `agy plugin install`) across (a) installing `superpowers` + `codeo`, (b) installing `codeo` only (with `superpowers` pre-seeded), (c) installing `superpowers` only (with `codeo` pre-seeded), and (d) failing `agy plugin install`; verify exit status, zero lingering child/spinner/sleep processes, zero `Killed` output, clean `agy plugin install` output without spinner text on the same line, cursor restore (`\033[?25h`), and no leaked `codeo-agy*` temp dir.
  - Write `changelog.d/763.md`.
  - Proof of done: `bash tests/spinner-stops.test.sh && bash tests/install.test.sh && bash tests/gnu-free.test.sh && bash tests/pipefail-safe.test.sh && bash tests/system-path.test.sh && bash tests/changelog.test.sh && bash tools/shellcheck.sh` all exit 0.

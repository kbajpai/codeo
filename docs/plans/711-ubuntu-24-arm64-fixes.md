# Plan: Fix Ubuntu 24.04 aarch64 (bash 5.2 / jq 1.7 / GNU coreutils) failures (#711)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

## Goal

Make `scripts/clock.sh`, `scripts/intake.sh`, `scripts/gate.sh`, and the test suite pass cleanly on Ubuntu 24.04 aarch64 (`spark`: bash 5.2.21, jq 1.7, GNU coreutils 9.4, `en_US.utf8`) as well as in the dev/home container (bash 5.3, jq 1.8, uutils), without skipping or weakening any test case.

## Architecture

Root-cause investigation on `spark.lan` proved four distinct environment-specific defects:

1. **jq 1.7 operator precedence in `scripts/clock.sh`:** Line 396 writes `($t | map(...)) + ($t | map(...)) + ($t | map(...)) as $rows | ... | @tsv`. In jq 1.7, `+` has higher precedence than `as $rows | ...`, parsing it as `array + string` and exiting 5. Parenthesizing the full concatenation `((...) + (...) + (...)) as $rows` makes it valid in both jq 1.7 and jq 1.8.
2. **Bash 5.2 bare `return` inside `EXIT` trap in `scripts/intake.sh`:** In Bash 5.2 (fixed in 5.3), a bare `return` (with no argument) inside a function called from an `EXIT` trap returns the shell's exiting status (`143` for TERM / `130` for INT) rather than `0`. `abort_take()` (invoked from `EXIT` trap on INT/TERM during `activate`) calls `parent=$(tip "$lease_path") || break`; `tip()` uses bare `return`, returning `143`/`130` and breaking out of the removal loop before deleting the lease. Changing bare `return` to `return 0` in `scripts/intake.sh` fixes it across all Bash versions.
3. **Bash 5.2 `initialize_subshell()` dropped-SIGTERM deadlock in `scripts/gate.sh`:** `gate.sh` installs `trap 'exit 143' TERM`, then spawns `gate_prog_spin_start`'s `while :;` background subshell. On fast phases, `gate_prog_spin_stop` sends a single `SIGTERM` (`kill "$gate_prog_spin_pid"`) and blocks in `wait`. In Bash 5.2, a `SIGTERM` arriving before `initialize_subshell()` finishes resetting inherited traps is caught by `trap_handler` and cleared when traps reset, leaving the spinner looping forever and deadlocking `gate-suites.test.sh` (and other `gate*.test.sh` suites) under load. Terminating the spinner with `kill -KILL` (which cannot be caught or dropped) and cleaning up `"$gate_run_file.tmp.${gate_run_pid:-$$}.$gate_prog_spin_pid"` after `wait` (and `"$gate_run_file".tmp.*` in `gate_cleanup`) eliminates the deadlock with zero stderr noise and zero polling delay.
4. **Locale-dependent `ls` sorting in `tests/wiki.test.sh` and `tests/agy-boundary.test.sh`:** GNU coreutils 9.4 `ls` sorts case-insensitively and ignores leading `.` under `en_US.UTF-8`, whereas the tests assert ASCII byte order. Prefixing multi-entry `ls` assertions with `LC_ALL=C` makes them deterministic across locales and coreutils implementations.

## Tech Stack

- Bash 5.2 / 5.3, jq 1.7 / 1.8, GNU coreutils / uutils

## Global Constraints

- Do not skip or weaken any test case.
- Keep all tests passing on both Ubuntu 24.04 aarch64 (`spark`) and the home/dev container.
- Documentation: these are internal portability bugfixes with no user-facing config/CLI changes; no pages under `docs/` move.

## File Structure

- `scripts/clock.sh` — parenthesize `$rows` array concatenation before `as $rows`
- `scripts/intake.sh` — replace bare `return` with `return 0` in `tip()` and line 1044
- `scripts/gate.sh` — use `kill -KILL` in `gate_prog_spin_stop()` and clean up spinner temp files
- `tests/wiki.test.sh` — use `LC_ALL=C ls` for sorted directory assertions
- `tests/agy-boundary.test.sh` — use `LC_ALL=C ls -A` for sorted directory assertion
- `changelog.d/711.md` — single-bullet changelog fragment

## Tasks

- [ ] **Task 1: Fix jq 1.7 precedence in `scripts/clock.sh`**
  - Wrap the three concatenated arrays on line 396 in parentheses before `as $rows`.
  - Proof of done: `bash tests/clock.test.sh` passes on both `spark` (jq 1.7) and local container (jq 1.8).

- [ ] **Task 2: Fix Bash 5.2 bare `return` in `scripts/intake.sh`**
  - Change bare `return` to `return 0` in `tip()` (lines 325–327, 331) and line 1044.
  - Proof of done: `bash tests/intake-lease.test.sh` and `bash tests/gnu-free-intake-lease.test.sh` pass on `spark` (bash 5.2) and locally.

- [ ] **Task 3: Fix Bash 5.2 spinner `SIGTERM` drop deadlock in `scripts/gate.sh`**
  - In `gate_prog_spin_stop()`, capture the pid, send `kill -KILL`, `wait`, and remove `"$gate_run_file.tmp.${gate_run_pid:-$$}.$spin_pid"` when `$gate_run_file` is set; in `gate_cleanup()`, also remove `"$gate_run_file".tmp.*`.
  - Proof of done: 16x parallel `tests/gate-solo.test.sh` and `tests/gate-suites.test.sh` and `tests/gate.test.sh` complete cleanly with zero hangs on `spark`, and `bash tests/gate.test.sh` / `tests/gate-suites.test.sh` pass locally.

- [ ] **Task 4: Fix locale-dependent `ls` assertions in `tests/wiki.test.sh` and `tests/agy-boundary.test.sh` and add `changelog.d/711.md`**
  - Prefix multi-entry `ls` assertions in `tests/wiki.test.sh` and `tests/agy-boundary.test.sh` with `LC_ALL=C`.
  - Add single-bullet `changelog.d/711.md`.
  - Proof of done: `bash tests/wiki.test.sh`, `bash tests/agy-boundary.test.sh`, `bash tools/shellcheck.sh`, and full `bash tests/run.sh` pass on `spark` and locally.

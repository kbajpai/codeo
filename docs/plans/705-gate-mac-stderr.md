# Plan: Fix Mac worker discarding stderr after closing suite lock (#705)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

## Goal

Ensure `scripts/gate-mac.sh` preserves standard error across all Mac suites and emits `gate-mac: suite <name> FAIL (exit <rc>)` when a suite fails, without altering exit codes or touching `scripts/gate-linux.sh`.

## Architecture

Every `exec 8>&- 2> /dev/null || true` in `scripts/gate-mac.sh` uses bare `exec` with `2> /dev/null`, which permanently redirects the shell's FD 2 to `/dev/null` for the rest of the script. In bash 4.3+ (which `gate-mac.sh` already requires and runs inside `exec bash -c ...`), `exec 8>&-` succeeds silently even when FD 8 is already closed. Removing `2> /dev/null` from all seven occurrences (`exec 8>&- || true`) closes FD 8 without ever touching FD 2.

## Tech Stack

- POSIX sh / bash 4.3+ (`scripts/gate-mac.sh`)
- Bash test harness (`tests/gate-mac.test.sh`)

## Global Constraints

- Do not modify `scripts/gate-linux.sh` or change exit-code mapping (`3`, `124`, `137`, `255` -> `1`).
- Documentation: this bugfix restores documented diagnostic output and moves no page under `docs/`.
- Keep `shellcheck` clean (`bash tools/shellcheck.sh`).

## File Structure

- `scripts/gate-mac.sh` — replace all `exec 8>&- 2> /dev/null || true` with `exec 8>&- || true`
- `tests/gate-mac.test.sh` — add tests covering (1) single failing Mac suite emitting `gate-mac: suite <name> FAIL (exit <rc>)`, and (2) two Mac suites where the first passes and the second writes to stderr and fails, verifying both the second suite's stderr text and its `gate-mac: suite <name> FAIL` line, plus exit codes unchanged
- `changelog.d/705.md` — single-bullet changelog entry

## Tasks

- [ ] **Task 1 (TDD red): Add failing regression test(s) in `tests/gate-mac.test.sh`**
  - Add a test running `scripts/gate-mac.sh` standalone with:
    1. A single failing suite (e.g. exiting 2 and writing to stderr): assert exit code `2`, suite stderr preserved, and `gate-mac: suite <name> FAIL (exit 2)` present on stderr.
    2. Two suites where suite 1 passes and suite 2 writes a unique sentinel to stderr and exits 1 (and a case exiting 3 mapped to 1): assert exit code `1`, suite 2's stderr sentinel present, and `gate-mac: suite <name> FAIL (exit ...)` present on stderr.
  - Proof of done (red): `bash tests/gate-mac.test.sh` fails on the new test against unmodified `scripts/gate-mac.sh`.

- [ ] **Task 2 (TDD green): Fix `exec 8>&-` in `scripts/gate-mac.sh` and add `changelog.d/705.md`**
  - Replace all occurrences of `exec 8>&- 2> /dev/null || true` in `scripts/gate-mac.sh` with `exec 8>&- || true`.
  - Add single-bullet `changelog.d/705.md`.
  - Proof of done (green): `bash tests/gate-mac.test.sh`, `bash tools/shellcheck.sh`, and `bash tests/mac-check.sh` pass.

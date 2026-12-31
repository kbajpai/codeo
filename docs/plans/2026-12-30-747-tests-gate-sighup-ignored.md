# Plan: Handle ignored `SIGHUP` in `tests/gate.test.sh` (#747)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `t_hangup_after_success_overwrites_it` in `tests/gate.test.sh` succeed (or report an explicit skip when `SIGHUP` cannot be reset) when `tests/gate.test.sh` starts with `SIGHUP` ignored, while continuing to run and assert exit 129 directly under the default `SIGHUP` disposition.

**Architecture:**
1. Add a pure-bash `sighup_is_ignored` probe in `tests/gate.test.sh`: spawns a child `bash -c 'trap "exit 42" HUP; kill -HUP $$ 2>/dev/null; exit 0'`. Under the default `SIGHUP` disposition the trap runs and exits `42`; when `SIGHUP` was ignored on entry (POSIX non-interactive shells cannot re-trap an ignored signal), the probe exits `0`.
2. In `signal_while_blocked`, when `$3 == HUP` and `sighup_is_ignored` returns 0:
   - First try `env --default-signal=HUP` (verified with the same exit-42 probe) to exec `bash "$plugin_root/scripts/gate.sh" run 7` with `PATH="$gate_path"` and default `SIGHUP`.
   - Else if `perl` is on `PATH` and verified with the same exit-42 probe, exec `perl -e '$SIG{HUP} = "DEFAULT"; $ENV{PATH} = shift; exec @ARGV' "$gate_path" bash "$plugin_root/scripts/gate.sh" run 7`.
   - Else remove `$fifo`, print `SKIP: $case_desc — SIGHUP is ignored on entry and cannot be restored to default disposition`, set `wrc=skip`, and return 0; `t_hangup_after_success_overwrites_it` returns cleanly when `wrc == skip`.
3. Under the default `SIGHUP` disposition, `signal_while_blocked` runs the unchanged `exec bash "$plugin_root/scripts/gate.sh" run 7` path and still asserts exit 129 and `"pending success error "`.
4. Add a focused regression case `t_hangup_under_ignored_sighup_passes` in `tests/gate.test.sh` exercising `(trap '' HUP; GATE_ONLY=t_hangup_after_success bash "$plugin_root/tests/gate.test.sh")`.

**Tech Stack:** Plain Bash (no Python required), optional `env --default-signal=HUP` / `perl` reset with clean skip fallback, `shellcheck`.

**Spec:** GitHub issue #747 and `.codeo/747/plan.md`.

## Global Constraints

- Do not change how `scripts/gate.sh` handles signals.
- Committed test code stays plain bash and never requires Python (`CONTRIBUTING.md`).
- Safe under `set -euo pipefail`, Bash 3.2+ portable, and passes `tools/shellcheck.sh`.
- No documentation page under `docs/` moves; add `changelog.d/747.md`.
- No invariants document and no shared environment are configured.

## File Structure

- `tests/gate.test.sh`: add `sighup_is_ignored`, update `signal_while_blocked` and `t_hangup_after_success_overwrites_it`, add regression case `t_hangup_under_ignored_sighup_passes`
- `changelog.d/747.md`: changelog fragment

## Tasks

### Task 1: Handle ignored `SIGHUP` in `tests/gate.test.sh`

**Files:**
- Modify: `tests/gate.test.sh`

- [ ] **Step 1: Reproduce the failure (TDD red).** Run `(trap '' HUP; GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh)` and confirm `FAIL: t_hangup_after_success_overwrites_it — exit code: want [129] got [4]` (exit 1).
- [ ] **Step 2: Implement `sighup_is_ignored` and `HUP` reset/skip handling.** Update `signal_while_blocked` and `t_hangup_after_success_overwrites_it` in `tests/gate.test.sh`.
- [ ] **Step 3: Add regression case.** Add `t_hangup_under_ignored_sighup_passes` to `tests/gate.test.sh` and its `cases=(...)` array.
- [ ] **Step 4: Proof of done.**
  - `(trap '' HUP; GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh)` exits 0 (`all cases passed`).
  - With default `SIGHUP` disposition (`env --default-signal=HUP env GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh`), `t_hangup_after_success_overwrites_it` runs directly without skipping and exits 0 (`all cases passed`).
  - With `SIGHUP` ignored and neither `env --default-signal=HUP` nor `perl` usable (verified with stub `env` + hidden `perl`), prints `SKIP:` naming why and exits 0.
  - `bash tools/shellcheck.sh tests/gate.test.sh` exits 0.

### Task 2: Add changelog fragment and verify

**Files:**
- Create: `changelog.d/747.md`

- [ ] **Step 1:** Add `changelog.d/747.md` with a single bullet summarizing the fix `(#747)`.
- [ ] **Step 2: Proof of done.** Run `bash tests/gate.test.sh` (full file) and `bash tools/shellcheck.sh tests/gate.test.sh` → exit 0.

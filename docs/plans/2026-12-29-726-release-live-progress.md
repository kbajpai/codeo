# Live Progress for `codeo release` and `/codeo:release` (#726)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

**Goal:** Show live progress for every `codeo release` and `/codeo:release` step — start, live elapsed time, and finish on a terminal; completed/total test file counts during `--dry-run`; live gate progress during live gate runs; and live step lines off a terminal when invoked by `/codeo:release` — while keeping stdout, exit codes, and `CODEO_PROGRESS=0` silence intact.

**Architecture:**
- **`scripts/release.sh`:**
  - Introduce thin step helpers `rel_progress_enabled`, `rel_step_start`, `rel_step_done`, `rel_step_fail` (calling `lib/ui.sh`'s `ui_step_*` with `announce=1`, so TTY gets animated spinner + live elapsed time + `✓`/`✗` finish, non-TTY gets plain start/finish step lines unless `CODEO_PROGRESS=0`, and `CODEO_PROGRESS=0` stays silent), plus `rel_step_handoff` (keeps a lasting start line visible on TTY before handing stderr to a streaming subcommand).
  - Keep spinners alive across non-interactive Step 2 (`check_tag_absent`) and Step 8 (`merge_verified_pin_pr` after `run_pin_gate`).
  - In Step 5 `--dry-run` (default local validation):
    - Run `containers.sh --check` and `tools/shellcheck.sh` with live progress (`ui_spin_start` on TTY / plain step line off-TTY, silent under `CODEO_PROGRESS=0`, output captured to `$gate_log` and printed on failure).
    - Run the test suite (`tests/run.sh` or `CODEO_RELEASE_TEST_CMD`) with `CODEO_TEST_PROGRESS=1`:
      - On TTY (`ui_is_tty`): background watcher `rel_dry_test_watch` parses `[done/total] <name> (ok|FAIL)` lines from `$test_log` and renders live `done/total (<fail> failed) · last: <name> (<elapsed>)` spinner updates plus an immediate lasting warning on first failure (cleaned up in `rel_cleanup`).
      - Off-TTY (`CODEO_PROGRESS != 0`): streams `CODEO_TEST_PROGRESS=1` output live via `tee "$test_log" >&2` so `[done/total]` lines appear as each file finishes.
      - Under `CODEO_PROGRESS=0`: suppresses all progress output to stderr (printing `$gate_log` only on failure so error diagnostics remain intact).
  - In Step 5 live gate and `run_pin_gate` (and `--dry-run` with `CODEO_RELEASE_GATE_CMD`):
    - Under `CODEO_PROGRESS != 0`: emit `rel_step_handoff` so the step start stays visible on TTY, then stream `gate.sh` (or `CODEO_RELEASE_GATE_CMD`) live via `2>&1 | tee "$gate_log" >&2`.
    - Under `CODEO_PROGRESS=0`: suppress stderr streaming (`>"$gate_log" 2>&1` with `CODEO_PROGRESS=0`), printing `$gate_log` only if the gate exits non-zero.
  - Update `usage_text` (`CODEO_PROGRESS` description).
- **`skills/release/SKILL.md`:**
  - Update step 4 to pass `CODEO_PROGRESS=1` when invoking `scripts/release.sh` (`--dry-run` and `--prepare-only`) and instruct the agent to keep stderr visible/streamed so the engineer sees each step while the release is running (without suppressing stderr or waiting silently).
- **Tests & Docs:**
  - Add tests in `tests/release-runner.test.sh` covering: TTY start/live elapsed/finish on every step (via `make_pty_run`), `--dry-run` completed/total test file counts as files finish (both TTY and non-TTY), live gate progress appearing while the gate is still running, non-TTY `/codeo:release`-style step progress without `CODEO_PROGRESS`, and `CODEO_PROGRESS=0` printing zero progress lines on both `--dry-run` and live gate while preserving stdout and failure diagnostics.
  - Add a guard in `tests/release-skill.test.sh` verifying `skills/release/SKILL.md` instructs live step progress (`CODEO_PROGRESS=1`).
  - Document the live progress behavior in `docs/release-checklist.md` and add `changelog.d/726.md`.

**Tech Stack:** Bash (3.2+ / macOS portable, `gnu-free`), `lib/ui.sh`, `tests/portable-helpers.sh` (`make_pty_run`), `shellcheck`.

## Global Constraints

- `scripts/release.sh` is scanned by `tests/gnu-free.test.sh` (no GNU-only flags like `sed -i`, `date -d`, `stat -c`).
- Preserve all existing `tests/release-runner.test.sh`, `tests/release-skill.test.sh`, `tests/script-progress.test.sh`, and `tests/inventory.test.sh` contracts (do not modify `<!-- rule: release-* -->` bullets in `skills/release/SKILL.md`).
- When `CODEO_PROGRESS=0`, emit zero progress lines on passing runs (both TTY and non-TTY), while still printing failure logs (`$gate_log`) when a check fails so diagnostics are never lost.
- Keep stdout and exit codes completely unchanged.

## File Structure

- `scripts/release.sh`
- `skills/release/SKILL.md`
- `tests/release-runner.test.sh`
- `tests/release-skill.test.sh`
- `docs/release-checklist.md`
- `changelog.d/726.md`

## Tasks

- [ ] **Task 1: Add failing progress tests in `tests/release-runner.test.sh` and `tests/release-skill.test.sh` (TDD red)**
  - Add cases in `tests/release-runner.test.sh` covering: TTY step start/elapsed/finish across a release run, `--dry-run` live completed/total test file counts on TTY and non-TTY, live gate progress appearing while the gate is still running (observing stderr before the gate exits), off-TTY step progress as `/codeo:release` runs it, and `CODEO_PROGRESS=0` producing zero progress output on both `--dry-run` and live gate.
  - Add a contract check in `tests/release-skill.test.sh` for `CODEO_PROGRESS=1` live step progress guidance.
  - **Proof of done:** New test cases fail before implementation.

- [ ] **Task 2: Implement live progress in `scripts/release.sh` and `skills/release/SKILL.md`**
  - Add `rel_progress_enabled`, `rel_step_start`, `rel_step_done`, `rel_step_fail`, `rel_step_handoff`, and `rel_dry_test_watch` / `rel_dry_test_watch_stop` (hooked into `rel_cleanup`) in `scripts/release.sh`.
  - Wire Step 2, Step 5 (`--dry-run` and live gate), Step 8, and `run_pin_gate` to show live start, elapsed time, test file counts (`CODEO_TEST_PROGRESS=1`), and gate progress while respecting `CODEO_PROGRESS=0`.
  - Update `skills/release/SKILL.md` step 4 to pass `CODEO_PROGRESS=1` and keep step progress visible to the engineer while running.
  - **Proof of done:** `bash tests/release-runner.test.sh` and `bash tests/release-skill.test.sh` exit `0` and print `all cases passed`.

- [ ] **Task 3: Update docs & changelog and run static/portability checks**
  - Update `docs/release-checklist.md` and add `changelog.d/726.md`.
  - **Proof of done:** `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash tests/gnu-free.test.sh`, `bash tests/inventory.test.sh`, `bash tests/links.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, `bash tests/env-docs.test.sh`, and `bash tests/script-progress.test.sh` all exit `0`.

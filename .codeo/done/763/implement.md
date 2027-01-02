# Issue #763 — implement

| | |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Step | implement |
| Status | complete |

## Where this stands

All tasks in `docs/plans/2027-01-02-763-install-agy-spinner-leak.md`, QC Round 1 F1 fixes, and PR #778 gate-failure fixes are implemented, verified, and pushed; ready for `/codeo:qc` Round 3.

## Questions

None.

## Outcome

### Round 1

- **Plan executed:** `docs/plans/2027-01-02-763-install-agy-spinner-leak.md`
- **Task 1 — `install.sh` fixes:**
  - Added `agy_clone_tmp=""` tracking and `rm -rf "$agy_clone_tmp"` cleanup in `cli_cleanup()` and in the dual-engine `agy` subshell `EXIT` trap inside `install_plugins()`.
  - Converted `clone_and_install_agy_superpowers()` and `clone_and_install_agy()` from subshells `( ... )` to regular functions `{ ... }` with `local` variables and explicit cleanup on normal return.
  - Guarded `say()` and `run_step()` to pause/resume the spinner only when `[[ -n "$inst_spin_pid" && "${BASH_SUBSHELL:-0}" == "${inst_spin_owner:-0}" ]]`.
- **Task 2 — Tests and changelog:**
  - Added `t_install_subshell_say_run_step_no_orphan` and `t_install_agy_single_engine_tty_lifecycle` (covering `both`, `codeo-only`, `sp-only`, `fail-codeo`, and `fail-sp`) in `tests/spinner-stops.test.sh`.
  - Added `changelog.d/763.md`.
- **Verification:** `tools/shellcheck.sh --check-host`, `tools/shellcheck.sh install.sh tests/spinner-stops.test.sh`, `tests/spinner-stops.test.sh`, `tests/install.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, `tests/changelog.test.sh`, and `scripts/containers.sh --check` all passed.

### Round 2
(send-back from qc.md round 1)

- **Addresses QC Round 1 F1:**
  - `tests/spinner-stops.test.sh`: stripped path prefixes from `ps -Ao ... comm=` in `awk` for macOS BSD compatibility; failed explicitly if `ps -o pgid=` is empty; switched cursor-restore checks to `LC_ALL=C grep -qF $'\033[?25h'`; added hermetic `$d/bin/gh` stub; replaced `sed | head -n 1` with `awk`; waited on `kill -0 "$runner"` with survivor cleanup; asserted failure output on `fail-codeo`/`fail-sp`.
  - `install.sh`: added `|| true` after `rm -rf "$agy_clone_tmp"` in the dual-engine `agy` subshell `EXIT` trap and cleared `inst_spin_owner=""` in the dual-engine `claude` subshell for symmetry.
- **Verification:** `tools/shellcheck.sh install.sh tests/spinner-stops.test.sh`, `tests/spinner-stops.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, `tests/changelog.test.sh`, and `scripts/containers.sh --check` all passed.

### Round 3
(send-back from close.md round 2)

- **Addresses `codeo gate` `tests` failure (`spinner-stops.test.sh`):**
  - Updated `t_install_subshell_say_run_step_no_orphan` and `t_install_agy_single_engine_tty_lifecycle` in `tests/spinner-stops.test.sh` to query `ps -Ao pid=,ppid=,pgid=,stat=,comm=` and exclude the full ancestor chain of `$$` (excluding `driver.sh`/`wrapper.sh`, `script -c`'s `/bin/sh` parent `$PPID`, and `script`) while still catching any orphaned spinner `bash` or `sleep` process in the same PGID (including reparented orphans).
  - Note: `codeo-command-go-done-serve.test.sh`'s `t_go_quiet_prompt_shows_the_duplicate_list_first` was an unrelated timing flake in an untouched file.
- **Verification:** `tools/shellcheck.sh tests/spinner-stops.test.sh`, `tests/spinner-stops.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, and `tests/system-path.test.sh` all passed.

## Log

- 2027-01-02 — implement round 3 complete (fixed sh ancestor in PGID survivor check) · cost: codeo 1.15.0 · 25m · gemini-4-neon-high 225k in + 11.8M cached / 57k out · gemini-helium-tiered-xhigh 133k in + 1.7M cached / 45k out ·  · time: model 4m48s · tools 5m35s · network 1m27s · engineer 0m00s · idle 13m07s · wall 24m57s · on unrecorded

- 2027-01-02 — implement round 2 complete (F1 fixed) · cost: codeo 1.15.0 · 12m · gemini-4-neon-high 118k in + 5M cached / 33k out · gemini-helium-tiered-xhigh 119k in + 1.2M cached / 41k out ·  · time: model 2m33s · tools 3m12s · network 0m33s · engineer 0m00s · idle 5m16s · wall 11m34s · on unrecorded

- 2027-01-02 — implement round 1 complete (Tasks 1–2) · cost: codeo 1.15.0 · 6m · gemini-4-neon-high 79k in + 2.6M cached / 21k out ·  · time: model 0m58s · tools 2m23s · network 0m20s · engineer 0m00s · idle 2m04s · wall 5m45s · on unrecorded

# Issue #763 — Implement

| Field | Value |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Step | implement |
| Status | complete |

## Where this stands

All tasks in `docs/plans/2027-01-02-763-install-agy-spinner-leak.md` are implemented, verified, and pushed; ready for `/codeo:qc`.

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

## Log

- 2027-01-02 — implement round 1 complete (Tasks 1–2) · cost: codeo 1.15.0 · 6m · gemini-4-neon-high 79k in + 2.6M cached / 21k out ·  · time: model 0m58s · tools 2m23s · network 0m20s · engineer 0m00s · idle 2m04s · wall 5m45s · on unrecorded

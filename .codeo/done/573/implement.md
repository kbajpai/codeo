# Issue #573 — implement

## Changes

- `templates/containers/.devcontainer/codeo-container.sh` (and synced `.devcontainer/codeo-container.sh` + `templates/containers.manifest`):
  - Add bash-3.2-safe transient terminal progress helpers (`cap_spin_tty`, `cap_spin_start`, `cap_spin_stop`) that activate only when output is being captured (`cap_file` non-empty, i.e. `--verbose`/`CODEO_VERBOSE` off), stderr is a terminal (`-t 2`), and `CODEO_PROGRESS != 0`.
  - Respect `NO_COLOR` (plain fixed-width spinner without ANSI escapes, erased with spaces) and stop/erase cleanly in `cap_spin_stop`, `die`, `cap_exit`, and `EXIT`/`INT`/`TERM` traps.
  - Wrap `docker build`, `docker run`, `git clone`, and `devcontainer-start.sh` with `cap_spin_start` / `cap_spin_stop`.
  - Document `CODEO_PROGRESS` in `codeo-container.sh` help text.
- `tests/host-launch.test.sh`:
  - Add `t_standalone_tty_home_and_issue_show_build_spinner_and_erase`, `t_standalone_non_tty_emits_no_ansi_or_cr`, `t_standalone_tty_progress_off_and_no_color`, and `t_standalone_tty_verbose_streams_without_spinner`.
- `changelog.d/573.md`: changelog fragment.

## Verification

- `bash tests/host-launch.test.sh`: `all cases passed` (exit 0)
- `bash tests/codeo-help.test.sh`: `all cases passed` (exit 0)
- `bash tools/shellcheck.sh`: exit 0
- `bash scripts/containers.sh --check`: all managed files ok (exit 0)
- `bash tests/gnu-free.test.sh`: `all cases passed` (exit 0)
- `bash tests/env-docs.test.sh`: `all cases passed` (exit 0)

## Outcome

implement: complete

# Issue #573 — plan

## Approach

- Add bash-3.2-safe transient terminal progress helpers (`cap_spin_tty`, `cap_spin_start`, `cap_spin_stop`) in `templates/containers/.devcontainer/codeo-container.sh`.
- Activate the spinner only when output is being captured (`cap_file` non-empty, i.e. `--verbose` / `CODEO_VERBOSE` off), stderr is a terminal (`-t 2`), and `CODEO_PROGRESS != 0`. Respect `NO_COLOR`.
- Wrap the captured phases (`docker build`, `docker run`, `git clone`, and `devcontainer-start.sh`) with `cap_spin_start` / `cap_spin_stop`, and ensure `die`, `cap_exit`, and `EXIT`/`INT`/`TERM` traps always stop the spinner and erase its line so success output stays quiet and failures print cleanly.
- Sync managed container files via `scripts/containers.sh --stamp && --force && --check`.
- Add PTY and non-TTY tests in `tests/host-launch.test.sh` verifying live spinner output for standalone `home` and `issue` builds on a terminal, clean erasure, `NO_COLOR`, `CODEO_PROGRESS=0`, unchanged `--verbose`, and zero ANSI escapes or carriage returns when stderr is not a terminal.

## Outcome

plan: approved

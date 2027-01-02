# Issue #785 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/785 |
| Branch | `fix/785-fix-pool-callers-worker-s` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 built and verified. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Added `tests/codeo-command.test.sh` to `plan.md`'s footprint after updating `t_shell_uses_a_tty_and_runs_on_the_holder` to match the unified SSH wrapper command.

## Outcome

### Round 1

2027-01-02

Built as planned across all four tasks:

- **Behind-version hint (`templates/containers/.devcontainer/codeo`)**: Extended `upd_worker_env` with optional `<limit>` and `<read-only>` arguments (returning non-zero on SSH failure) and hardened `upd_conf_read` with `[ ! -r "$h/serve.conf" ]`. Updated `upd_drift_summary` to read each worker's `serve.conf` `path=` read-only under `UPD_PROBE_LIMIT` (20 s) before probing `"$c" --version`, matching `codeo update` and `--check` (`path=` → login `PATH` → install directories) and failing fast on unreachable workers. Updated `upd_remote`'s comment and `codeo update --help`.
- **Pool & serve SSH callers (`templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`)**: Added Bash 3.2-safe `worker_conf_path_snippet`, `parse_worker_env`, and `worker_cmd` in `codeo-pool.sh` (and matching `worker_serve_cmd` in `codeo-serve.sh`) so `remote`, `holds_on`, `cmd_run` (`shell`, `rm`, `open-path`), `cmd_start` (`issue`), `cmd_list` (`list`), `codeo-serve.sh sync` (`register`), and `codeo-serve.sh uninstall` (`deauthorize`) all resolve `codeo` in `path=` → login `PATH` → `$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin` order, keep profile functions/aliases winning for `codeo-pool.sh`, and run resolved files with `path=` and install dirs ahead of login `PATH` for macOS Bash 4.3+ safety.
- **Documentation & templates**: Updated `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo` (`help update`), and `.devcontainer/README.md` to remove the old limitation note; added `changelog.d/785.md`; ran `tools/man-embed.sh`, `scripts/containers.sh --stamp`, `--force`, and `--check`.
- **Tests**: Updated SSH assertions in `tests/codeo-pool.test.sh`, `tests/codeo-command.test.sh`, `tests/serve-multiproject.test.sh`, and `tests/worktree-pool.test.sh`; added real-shell worker tests covering AC1 (`list`, `issue`, `holder`, `shell`, `open-path`, `rm`, `add`, `remove`, plus `serve.conf` `path=` precedence, Bash 4.3+ resolution, and profile function/alias preservation), AC2 (behind hint on worker with `codeo` only in `path=`), AC3 (behind hint with two installs matching pool update), and `codeo-serve.sh` worker calls.

**Build result.** `scripts/containers.sh --check`, `tools/shellcheck.sh`, `/bin/bash -n` across all host scripts, and `scripts/overlap.sh --outside 785` all exit 0 cleanly.

**Deviations from the plan.**
- `tests/codeo-command.test.sh` also needed a one-case assertion update (`t_shell_uses_a_tty_and_runs_on_the_holder`) and was added to `plan.md`'s footprint.

**Not tried.** No live macOS or remote pool worker SSH run; macOS Bash 3.2 compatibility was checked via `/bin/bash -n`, BSD/gnu-free test suites, and a simulated failing login `bash` with a working `bash` in `~/.local/bin`.

## Log

- 2027-01-02 — implemented round 1: unified worker codeo lookup across codeo, codeo-pool.sh, codeo-serve.sh, docs, and tests · cost: codeo 1.16.0 · 14m · subagent · time: model 5m00s · tools 9m00s · network 0m00s · engineer 0m00s · idle 0m00s · wall 14m00s · on linux-x86_64

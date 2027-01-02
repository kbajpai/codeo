# Issue #785 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/785 |
| Branch | `fix/785-fix-pool-callers-worker-s` |
| Updated | 2027-01-02 |

## Where this stands

Round 1: clear. Next: `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

Graded base: 5b5d2b819ee8413cbdfe953999395581780851eb

Graded head: 54544276. `sync-main: the branch already contains origin/main`; `overlap.sh 785` and `overlap.sh --outside 785` printed nothing.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No `deploy=` line.

| Suite | Build | Test command | Result |
|---|---|---|---|
| containers | exit 0 | `bash scripts/containers.sh --check` | exit 0; 22 `containers: ok` lines |
| shellcheck | exit 0 | `bash tools/shellcheck.sh` | exit 0, no output |
| tests | exit 0 | `bash tests/run.sh codeo-command serve pool template-manifest man-embed manpage gnu-free pipefail-safe system-path changelog readme` | exit 0; `all cases passed` |
| mac | exit 0 | `/bin/bash -n` across all host scripts + `gnu-free*`, `serve-portable`, `codeo-command*`, `worktree-pool`, `codeo-pool` | exit 0; `bash -n ok`, `all cases passed` (run on Linux x86_64; real macOS runs in `codeo gate`) |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A worker whose only `codeo` is in an install directory outside its login `PATH` can be used by `codeo list`, `issue`, `shell`, `open` and `rm` from the controller. | met | `worker_cmd` and `parse_worker_env` in `templates/containers/.devcontainer/codeo-pool.sh` (used by `remote`, `holds_on`, `cmd_run`, `cmd_start`, `cmd_list`) and `worker_serve_cmd` in `templates/containers/.devcontainer/codeo-serve.sh`; `t_pool_commands_find_codeo_in_install_dir_outside_login_path` and `t_pool_commands_follow_serve_conf_path_then_login_path_then_install_dirs` in `tests/codeo-pool.test.sh`, and `t_serve_worker_calls_find_codeo_in_install_dir_outside_login_path` in `tests/serve-multiproject.test.sh`. |
| A worker whose only `codeo` is in a `path=` directory is version-checked by the behind hint, with no `could not check` note. | met | `upd_conf_read`, `upd_worker_env` (optional `<limit>` and `<read-only>`), and `upd_drift_summary` in `templates/containers/.devcontainer/codeo`; `t_behind_hint_checks_worker_with_codeo_only_in_serve_conf_path` in `tests/codeo-command-update-3.test.sh`. |
| On a worker with two installs, the behind hint reports the version of the `codeo` that a pool update updates. | met | Shared `upd_worker_env` + `upd_remote` lookup order (`path=` → login `PATH` → install dirs) in `upd_drift_summary`; `t_behind_hint_reports_version_of_codeo_that_pool_update_updates` in `tests/codeo-command-update-3.test.sh`. |
| Tests cover each of the three cases. | met | New real-shell worker tests in `tests/codeo-pool.test.sh`, `tests/codeo-command-update-3.test.sh`, and `tests/serve-multiproject.test.sh`, plus updated SSH assertions in `tests/codeo-command.test.sh` and `tests/worktree-pool.test.sh`. |

#### Documentation

`docs/updating.md`, `templates/containers/.devcontainer/codeo.1` (and embedded `.devcontainer/codeo.1`), `codeo update --help` and `upd_remote` comment in `templates/containers/.devcontainer/codeo`, `.devcontainer/README.md`, and `changelog.d/785.md` were updated to remove the old limitation and document the unified lookup order.

#### Review

Independent reviewer (`QC Reviewer #785`, `pro`, read-only on `origin/main...HEAD` diff and acceptance criteria; did not run `tests/run.sh`). Audited all 4 acceptance criteria, Bash 3.2/BSD portability, quoting/injection safety, `set -euo pipefail`, `system-path.test.sh`, comment line lengths (<= 120 cols), and documentation alignment. Verdict: `CLEAR` (0 blocking findings, 6 non-blocking observations).

#### Findings

- **F1** — non-blocking, `/codeo:plan`. On macOS Bash 3.2 (which predates `globasciiranges`), `case $p in *[!A-Za-z0-9._/+:-]*)` in `worker_conf_path_snippet` / `worker_serve_cmd` follows worker `LC_COLLATE` for non-ASCII letters (shell metacharacters, whitespace, quotes, and control chars are unaffected).
- **F2** — non-blocking, `/codeo:plan`. `upd_drift_summary` now runs two sequential SSH calls bounded by `UPD_PROBE_LIMIT` (20 s) each, so a worker that answers near 20 s on `serve.conf` and stalls on `--version` can take up to ~40 s (unreachable workers fail fast on the first call).
- **F3** — non-blocking, `/codeo:plan`. If `serve.conf` has a valid `path=` alongside an invalid sibling setting (`docker_host=bad host`), `upd_worker_env` clears `upd_path` while `codeo-pool.sh`'s `worker_conf_path_snippet` still uses the valid `path=`.
- **F4** — non-blocking, `/codeo:implement`. Minor test nits: `grep -q '^login-dir|\|^local-dir|'` uses BRE `\|` instead of `-Eq`, redundant `cp "$script" "$cm_dir/body_codeo"` before `sed`, and `serve-multiproject.test.sh` SSH stub does not strip `/opt/homebrew/bin:/usr/local/bin`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 1: clear (0 blocking, F1–F4 non-blocking) · cost: codeo 1.16.0 · 7m · subagent · time: model 2m00s · tools 5m00s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m00s · on linux-x86_64

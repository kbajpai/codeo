# Issue #768 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/768 |
| Branch | `fix/768-fix-update-codeo-update-stops` |
| Updated | 2027-01-01 |

## Where this stands

Round 1: clear. Next: `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-01

Graded base: 9f8567eaca3ac71cd20282d8c3de12e9ae2557c6

Graded head: 5239568c. `sync-main: the branch already contains origin/main`; `overlap.sh 768` and `overlap.sh --outside 768` printed nothing.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No `deploy=` line.

| Suite | Build | Test command | Result |
|---|---|---|---|
| containers | exit 0 | `bash scripts/containers.sh --check` | exit 0; 22 `containers: ok` lines |
| shellcheck | exit 0 | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0, no output |
| tests | exit 0 | `bash tests/run.sh` | 181/184 passed in first run (`gate.test.sh` & `run.test.sh` tripped on outer `CODEO_TEST_TIMES=1`; re-run cleanly without it: `all cases passed`); `pool-scheduling.test.sh` failed only due to host `agy`-only PATH (`--engine agy` vs expected `claude`, unrelated to `#768`) |
| mac | exit 0 | `bash tests/mac-check.sh` | exit 0; `run.sh: files 33, workers 20`, `all cases passed`, `mac-check: suites ok (253s)` (run on Linux x86_64 with bash 5.3.9; real macOS runs in `codeo gate`) |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| With a running home container and a `gh` that cannot answer, `codeo update` still runs the host plugin update and the `CODEO_HOME_CLONE` sync, prints one note that the home container was not synced and why, and exits 0 when nothing else failed. | met | `upd_find_running_home`, `upd_sync_homes`, `cmd_update` in `.devcontainer/codeo`; `t_update_unreadable_gh_with_running_home_container_syncs_plugin_and_clone` in `tests/codeo-command-update-2.test.sh`. |
| In the same state, `codeo update --check` exits 100 when something would change and 0 when nothing would. | met | `upd_find_running_home`, `upd_sync_homes` in `.devcontainer/codeo`; `t_update_check_unreadable_gh_with_running_home_container` in `tests/codeo-command-update-2.test.sh`. |
| A controller updating such a worker counts it as updated or unchanged and shows the note, under `-q` too. | met | `upd_step_note` and `upd_worker` in `.devcontainer/codeo`; `t_remote_run_notes_unreadable_gh_and_unusable_home_clone_under_quiet` in `tests/codeo-command-update-3.test.sh`. |
| A worker whose only `codeo` is in a `path=` directory of its `serve.conf` is updated by a real run, as `--check` reports. | met | `upd_worker_env` fallback to `upd_conf_read` on exit 127 in `.devcontainer/codeo`; `t_pool_update_finds_codeo_only_in_serve_conf_path` in `tests/codeo-command-update-3.test.sh`. |
| A worker with no `codeo` file, only a shell function or alias of that name, is reported as `codeo not found on its PATH`, and the function or alias is not run. | met | `upd_remote` (`type -P codeo || true`, `[ -n "$c" ]` guard) in `.devcontainer/codeo` (mirrored in `tests/update-live.sh`); `t_pool_update_refuses_function_or_alias_when_no_codeo_file_exists` in `tests/codeo-command-update-3.test.sh`. |
| A worker's `~/.bash_logout` does not change the reason reported for a failed update. | met | `upd_worker` subshell exit `(exit "$rc")` and `upd_remote` `(exit 127)`; `t_pool_update_ignores_bash_logout_on_failed_update` in `tests/codeo-command-update-3.test.sh`. |
| A `CODEO_HOME_CLONE` that is missing, or has no `home-sync.sh`, gives a note that reaches the controller, under `-q` too. | met | `upd_sync_homes` (`upd_step_note`) in `.devcontainer/codeo`; `t_update_unusable_home_clone_prints_note` in `tests/codeo-command-update-2.test.sh` and `t_remote_run_notes_unreadable_gh_and_unusable_home_clone_under_quiet` in `tests/codeo-command-update-3.test.sh`. |
| `docs/updating.md` and `codeo.1` say what `-q` still prints on a controller, and that the update which installs a new `codeo` on the controller runs the old code for the workers. | met | `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, and `codeo update --help` in `templates/containers/.devcontainer/codeo`. |
| Automated tests cover each changed behaviour. | met | New regression tests in `tests/codeo-command-update-2.test.sh`, `tests/codeo-command-update-3.test.sh`, and updated assertions in `tests/update-live.test.sh`. |

#### Documentation

`docs/updating.md`, `templates/containers/.devcontainer/codeo.1` (and embedded `.devcontainer/codeo.1`), `codeo update --help`, and `changelog.d/768.md` were checked against the diff. No overlay documentation rules. Minor doc polish noted in F4.

#### Review

Independent reviewer (`pro`, read-only on `9f8567eaca3ac71cd20282d8c3de12e9ae2557c6..5239568cc4e16e446752f40c39f70493a2bc0502` and acceptance criteria only; did not read `plan.md` or `implement.md` and did not run `tests/run.sh`). Verified `containers.sh --check`, `tests/man-embed.test.sh`, `tests/pipefail-safe.test.sh`, comment widths (all <= 118 cols), `shellcheck.sh` on changed files, and Bash/BSD portability. Verdict: 0 blocking defects, 4 non-blocking findings.

#### Findings

- **F1** — non-blocking, `/codeo:implement`. `real_shell_worker` in `tests/codeo-command-update-3.test.sh:1289` unsets `CODEO_HOME` and `CODEO_SERVE_HOME` but not `XDG_DATA_HOME`, which `cm_run` forwards when set in the host environment.
- **F2** — non-blocking, `/codeo:implement`. Minor test-coverage breadth items: `t_remote_run_notes_unreadable_gh_and_unusable_home_clone_under_quiet` tests controller forwarding on an `updated` worker (not also `unchanged`), `t_update_unreadable_gh_with_running_home_container_syncs_plugin_and_clone` checks `grep -qF` rather than exact count 1, and `gets == 0` paths share the same helper sequence without separate cases.
- **F3** — non-blocking, `/codeo:plan`. Minor edge cases: `CODEO_HOME_CLONE` pointing to a regular file prints `: directory does not exist`, and a worker `.profile` marking `readonly rc` would collide with `else rc=$?; (exit "$rc"); fi` (vs `else (exit "$?"); fi`).
- **F4** — non-blocking, `/codeo:plan`. Minor doc omissions: `docs/updating.md`'s Mermaid diagram still labels the `serve env` arrow without mentioning the real-run `serve.conf` fallback, and `codeo update --help` does not enumerate the two new failed-step note cases beside `docs/updating.md` and `codeo.1`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-01 — qc round 1: clear (F1–F4 non-blocking) · cost: codeo 1.15.0 · 71m · gemini-4-neon-high 505k in + 25.9M cached / 101k out · gemini-helium-tiered-xhigh 162k in + 2.7M cached / 48k out · time: model 7m02s · tools 8m05s · network 2m35s · engineer 32m17s · idle 20m47s · wall 70m46s · on unrecorded

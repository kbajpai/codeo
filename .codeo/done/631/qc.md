# Issue #631 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/631 |
| Branch | `fix/631-engine-mode-leftovers-unreported-user` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 graded `f79ef42f` against `origin/main` (`15bfaf46b3db630ca5f303ac5ed2984eebf39db8`): all checks and targeted suites pass, no blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-25

Graded base: 15bfaf46b3db630ca5f303ac5ed2984eebf39db8

HEAD `f79ef42f` (merged with `origin/main` including #626 and #630; container templates re-stamped and rendered cleanly).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/codeo-command.test.sh` | exit 0, `all cases passed` (120-col comment check included) |
| `bash tests/codeo-command-update.test.sh` | exit 0, `all cases passed` |
| `bash tests/codeo-command-update-2.test.sh` | exit 0, `all cases passed` |
| `bash tests/cmd-mode.test.sh` | exit 0, `all cases passed` (Bash 3.2 portability scan included) |
| `bash tests/serve.test.sh` | exit 0, `all cases passed` |
| `bash tests/serve-multiproject.test.sh` | exit 0, `all cases passed` |
| `bash tests/agy-host-mode.test.sh` | exit 0, `all cases passed` |
| `bash tests/containers.test.sh` | exit 0, `all cases passed` |
| `bash tests/readme.test.sh` | exit 0, `all cases passed` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| Updating a stale `agy` plugin adds no Claude plugin at a new scope unreported | met | `upd_sync_plugin` passes `--engine agy` (or `--engine claude`) on every `install.sh` invocation (`templates/containers/.devcontainer/codeo`); verified by `t_update_syncs_a_stale_agy_beside_a_current_claude` and `t_update_passes_engine_matching_stale_plugins` in `tests/codeo-command-update-2.test.sh` |
| `codeo update -q` prints nothing on success | met | `engine_resolve "" ${upd_quiet:+--quiet}` suppresses the `agy`-only `PATH` notice under `-q`/`--quiet` while preserving invalid-engine errors; verified by `t_update_quiet_on_agy_only_host_prints_nothing` in `tests/codeo-command-update-2.test.sh` |
| A service start ignores a stray `CODEO_HOST_MODE`, or the docs say it wins | met | `codeo-serve.sh` drops `CODEO_HOST_MODE` in `do_start` and `do_start_worktree`, and `codeo-container.sh` searches `CODEO_SERVE_HOME`, `$script_dir`, `CODEO_HOME`, and `$(default_home)` for the saved `engine` file; verified by `t_start_container_gets_the_service_repo_and_a_clean_env` and `t_start_drops_stray_host_mode` in `tests/serve.test.sh` and `t_service_host_reads_saved_engine_across_homes` in `tests/cmd-mode.test.sh` |
| The three pages are accurate | met | Diff review of `docs/review-engine.md` (installed stand-in plugin `PreToolUse` hook observed in agy 1.6.3), `.devcontainer/README.md` (`[--engine claude\|agy]` in `codeo home` row), and `docs/troubleshooting.md` (`plugin-pin` `agy` lookup and `plugins.sh` in `agy` containers), plus `tests/readme.test.sh` |

#### Documentation

`docs/review-engine.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, and `changelog.d/631.md` match the implementation and findings accurately.

#### Review

Inspected full `git diff origin/main..HEAD` across templates, rendered files, tests, and docs:

- Bash 3.2 and BSD/macOS portability verified by code inspection and `tests/cmd-mode.test.sh` (`script_uses_only_bash_3_2_and_bsd_constructs`).
- Template stamps (`codeo` 264, `codeo-container.sh` 85, `codeo-serve.sh` 75) and `templates/containers.manifest` verified by `scripts/containers.sh --check`.
- Clean integration with #626's both-engine partial failure isolation (`both_engines` path preserves per-engine failure reporting while single-engine path also passes explicit `--engine`).
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — round 1: all checks and targeted suites pass on merged tree, no blocking findings; clear · cost: unavailable · time: unavailable

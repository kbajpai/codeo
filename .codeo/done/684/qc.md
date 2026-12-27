# Issue #684 — qc

| | |
|---|---|
| Issue | [#684](https://github.com/kbajpai/codeo/issues/684) — fix(serve): codeo issue ignores the pool's implicit fallback default for the controller |
| Branch | `fix/684-fix-serve-codeo-issue-ignores` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 clear. Forward to `/codeo:close`.

## Questions

None.

## Notes

- Verified `CODEO_ISSUE_QUIET_POOL_NOTE` keeps `! -v` (without `$`) in `templates/containers/.devcontainer/codeo` so `tests/codeo-help.test.sh`'s `case_every_variable_is_documented` passes while preserving `codeo go`'s local fallback path.
- Verified every input text line in `templates/containers/.devcontainer/codeo.1` is `<= 80` bytes.

## Outcome

### Round 1

2026-12-27

#### Checks

- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tools/man-embed.sh --check` — pass
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/684` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 684 --base origin/main` — pass (empty; all changed paths inside footprint)
- `bash tests/manpage.test.sh` — pass (all cases passed, 11s)
- `bash tests/mac-check.sh` — pass (31/31 test files, all syntax checks ok, 143s)
- `CODEO_TEST_PROGRESS=1 bash tests/run.sh` — pass (178/178 test files, all cases passed)
- Targeted regression suites: `tests/pool-scheduling.test.sh` (9s), `tests/codeo-command.test.sh` (113s), `tests/codeo-command-go-done-serve.test.sh` (97s), `tests/codeo-help.test.sh` (79s), `tests/serve-hosts.test.sh` (8s), `tests/readme.test.sh` (3s), `tests/host-launch.test.sh` (58s), `tests/worktree-pool.test.sh` (8s) — all pass

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| With workers and no `controller_role` or priority, `codeo issue <N>` dispatches to a worker. | met | `controller_is_fallback` and `pool_has_workers` in `templates/containers/.devcontainer/codeo` (rendered to `.devcontainer/codeo`) default `ctrl_fallback=1` whenever `serve_role == controller` and `pool.conf` has workers with neither `controller_role=active` nor `priority <= 10`; verified by `t_issue_dispatches_to_pool_by_default_on_a_controller` (`default`, `fallback`, `prio11`) in `tests/codeo-command.test.sh` and `t_codeo_issue_and_serve_hosts_agree_on_controller_role` in `tests/pool-scheduling.test.sh`. |
| With `controller_role=active`, or with `--host local`, it starts on the controller. | met | `controller_is_fallback` returns 1 for `controller_role=active` and `priority <= 10`, and `cmd_issue` sets `picked_host=local` for `--host local` without invoking `codeo-pool.sh pick`; verified by `t_issue_dispatches_to_pool_by_default_on_a_controller` (`host-local`), `t_issue_notes_the_local_start_when_controller_is_active` (`active`, `prio10`) in `tests/codeo-command.test.sh`, and `t_codeo_issue_and_serve_hosts_agree_on_controller_role` (`active`, `prio10`, `host_local`) in `tests/pool-scheduling.test.sh`. |
| With no workers, it starts on the controller. | met | `pool_has_workers` ignores blank lines and `#` comments (matching `codeo-pool.sh` `pool_lines`), leaving `has_pool_workers=0` and `ctrl_fallback=0` when `pool.conf` is absent, empty, or comments-only; verified by `t_issue_prints_no_note_without_a_pool` in `tests/codeo-command.test.sh` and `t_codeo_issue_and_serve_hosts_agree_on_controller_role` (`no_workers`, `comments_only`) in `tests/pool-scheduling.test.sh`. |
| `codeo serve hosts` and `codeo issue` agree on the controller's role in each case above. | met | `t_codeo_issue_and_serve_hosts_agree_on_controller_role` in `tests/pool-scheduling.test.sh` executes both real `codeo-pool.sh hosts` (`TIER` column) and `codeo issue` across `default` (`fallback`/dispatch), `fallback` (`fallback`/dispatch), `active` (`active`/local), `prio10` (`p10`/local), `prio11` (`p11`/dispatch), `host_local` (`fallback`/local override), `no_workers` (`local`/local), and `comments_only` (`local`/local). |
| Tests cover these cases, replacing the one that expects a local start by default, and the docs describe the default. | met | Replaced legacy `t_issue_notes_the_local_start_on_a_controller` in `tests/codeo-command.test.sh`, added `t_codeo_issue_and_serve_hosts_agree_on_controller_role` in `tests/pool-scheduling.test.sh`, and updated `templates/containers/.devcontainer/codeo` (`issue` help), `templates/containers/.devcontainer/codeo.1` (`.devcontainer/codeo.1`), `.devcontainer/README.md`, and `changelog.d/684.md` explicitly noting the behavior change for existing pools and how to opt out (`codeo serve set local --active`, `controller_role=active`, `priority <= 10`, or `--host local`). |

#### Findings

- Blocking findings: none.
- Non-blocking: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — qc round 1 clear: all suites (178/178), mac-check (31/31), manpage, shellcheck, containers, man-embed, dossier-check, and overlap checks passed · cost: unavailable

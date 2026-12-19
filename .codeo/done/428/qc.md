# Issue #428 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/428 |
| Branch | `fix/428-isolate-home-codeo-host-root` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 is clear: both acceptance criteria are met, no finding is blocking. Next: `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-19 — out-of-scope, promised for later: `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails with `exit: want [15] got [127]` at the merge base `da1848b` as on this branch. Phase 1 cause: the case's `rm` shim `exec`s `$(command -v rm)`, which in this session resolves to a session wrapper (`/workspaces/.claude/rm-guard/…/rm`) first on `PATH`, not `/usr/bin/rm`. Pre-existing and environment-dependent; file it with `/codeo:issue`.

## Outcome

### Round 1 — 2026-12-19

Graded base: da1848bac9d802439eec51efa881aef439399f2b

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `Behind:` line). `overlap.sh 428`: nothing printed, exit 0. `overlap.sh --outside 428`: nothing printed, exit 0.

`git diff origin/main...HEAD --stat`: `.codeo/428/*` (dossiers), `docs/plans/2026-12-19-isolate-home-docker-config-test-428.md` (+89), `tests/serve.test.sh` (+21).

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/428/implement.md
  .codeo/428/init.md
  .codeo/428/issue.md
  .codeo/428/plan.md
suite.shell=true
```

**Build.** `shell` suite `build` (`true`): exit 0.

**Suite.** `bash tests/run.sh`: exit 1, one failure:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

Every other file passed, `serve.test.sh` and `serve-portable.test.sh` included. The `review.test.sh` failure is not in this diff: re-run in this pass at the merge base `da1848b` (a clean worktree), it prints the same `FAIL` line and `1 case(s) failed`. Root cause under Notes. Not a finding against this change (out of scope by rule).

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | The case passes on a machine that has `~/.docker/cli-plugins` (a test creates the directory in a fake `HOME` and shows the case is unaffected by the real one). | met | `t_the_credential_free_config_case_ignores_the_machines_plugin_dirs` (`tests/serve.test.sh:641-659`) creates `.docker/cli-plugins` under a fake `HOME` (and the Docker.app and Homebrew directories under a fake `CODEO_HOST_ROOT`), proves with a control that they reach `serve install`, then runs the case there; `bash tests/serve.test.sh` passes in this pass's `tests/run.sh`. The reviewer re-ran it with the case's `HOME` prefix removed, with its `CODEO_HOST_ROOT` prefix removed, and with both removed: each fails with rc=1. |
| 2 | The case still fails if `serve install` writes a credential into the Docker config. | met | The case asserts the whole file equals `{"auths":{"codeo.invalid":{}}}` (`tests/serve.test.sh:635`), unchanged by the diff; any added credential changes the bytes. Shown once in `implement.md` (Task 2, `FAIL t_install_macos_writes_a_credential_free_docker_config: config.json is: {"auths":{"codeo.invalid":{"auth":"c2VjcmV0"}}}`), as the plan's Q2 a chose. |

**Rules.** No invariants document configured; the overlay has no further rules (`invariants-extra` exit 3).

**Documentation.** The plan says no page moves. Checked: no page under `docs/` outside `docs/plans/` mentions the case (`grep -rln` found none), and the change has no user-visible behaviour. Holds.

**Review** (Claude, `model: opus`, given the criteria and the range `da1848b..559f286` without the dossiers). "Ready to merge? Yes." No critical or important issues; the reviewer confirmed the guard is not vacuous, is safe under `set -e`, uses bash 3.2 constructs, and shares no scratch path with other cases.

**Findings.**

- F1 — non-blocking, `/codeo:plan`'s. The plan's Task 1 Step 3 expects a `FAIL t_install_macos_writes_a_credential_free_docker_config: …` line; the guard calls the case with `$current` still set to the guard's name, so that failure is printed under the guard's name. `implement.md` records the deviation; the plan text is stale only as a reference.
- F2 — non-blocking, `/codeo:plan`'s. The plan's Review Focus says the guard covers "all three" candidate locations; `docker_cli_plugin_dirs` (`.devcontainer/codeo-serve.sh:788-797`) checks four, and `$HOME/Applications/Docker.app/...` is not created. Detection is unaffected (both `$HOME` candidates leak through the same variable, and the reviewer showed a dropped `HOME` is caught).
- F3 — non-blocking, `/codeo:plan`'s. The plan cites `write_docker_config` at lines 802-811; the function starts at 803.
- F4 — non-blocking, `/codeo:implement`'s. The new comment (`tests/serve.test.sh:638-640`) says dropping the case's `HOME` and `CODEO_HOST_ROOT` makes the guard fail; dropping *either* does, which is more precise. Wording only.

No issue filed by this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-19 — round 1: clear · cost: codeo 1.4.0 · 22m · opus-5-5 232k in + 3.1M cached / 15k out · time: model 1m10s · tools 20m52s · network 0m00s · engineer 0m00s · idle 0m00s · wall 22m02s · on linux-x86_64

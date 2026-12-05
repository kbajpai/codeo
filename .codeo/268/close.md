# Issue #268 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 2: sent back to `/codeo:implement` because CI's `tests` check fails on #287 (three tests in `tests/serve.test.sh`). Next: `/codeo:implement`, `/codeo:qc`, then `/codeo:close`.

## Questions

## Notes

## Outcome

### Round 1 — pull request opened
2026-12-05

#287 https://github.com/kbajpai/codeo/pull/287

Went out on `qc.md` round 6, **verdict: clear**. No override.

### Round 2 — review feedback
2026-12-05

CI's `tests` check on #287 fails, so the pull request cannot merge (`mergeStateStatus` BLOCKED; `qc-verdict` passed). Failing run: https://github.com/kbajpai/codeo/actions/runs/47537257946 (job 145727427053, step "Run the test suite", `bash tests/run.sh`). The log, verbatim:

```
=== FAIL: serve.test.sh
FAIL t_install_saves_known_hosts_and_syncs_the_pool: sync stdin: 1
local runner host.docker.internal 22
host.docker.internal ssh-ed25519 AAAAHOSTKEY
FAIL t_status_tells_a_missing_container_from_a_docker_that_cannot_answer: no docker: rc=0 out=serve: codeo-tester-5 missing
FAIL t_authorize_without_docker_refuses_before_writing: rc=0 err=
FAIL t_authorize_without_docker_refuses_before_writing: err:
FAIL t_authorize_without_docker_refuses_before_writing: wrote something before refusing
failed: serve.test.sh
```

Cause, read from the tests (`tests/serve.test.sh`): they pass in the dev container and fail on the runner because they depend on the machine they run on.
- `t_status_tells_a_missing_container_from_a_docker_that_cannot_answer` and `t_authorize_without_docker_refuses_before_writing` simulate "no docker" by removing the stub from `$scratch/bin`, but the real `PATH` stays appended (`PATH="$scratch/bin:$PATH"`); the runner has `/usr/bin/docker`, so the real one is found, `status` answers `missing` and `authorize` does not refuse. The dev container has no docker, so the tests pass there.
- `t_install_saves_known_hosts_and_syncs_the_pool` expects the pool line `local dev host.docker.internal 22` (line ~800); the runner's login user is `runner`, so the line reads `local runner …`. The test hard-codes the user `dev`.

What must change: the three tests must give the same result on a machine with docker installed and for any login name (for example run them with a `PATH` that finds no real docker, and take the user from `id -un` or set it for the test). Check the other tests in the suite for the same two dependencies. `/codeo:qc` should run the suite with a docker on `PATH` as well.

qc round at review: 6

## Log

- 2026-12-05 — archived the dossier, opened #287, board: In review on #268 · cost: codeo 1.0.14 · 3m · sonnet-5-5 31k in + 1.7M cached / 4k out
- 2026-12-05 — sent back to implement: CI tests failing on #287, board: In progress on #268 · cost: codeo 1.0.14 · 16m · sonnet-5-5 38k in + 4.1M cached / 9k out

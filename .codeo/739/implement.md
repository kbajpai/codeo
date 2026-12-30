# Issue #739 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/739 |
| Branch | `fix/739-tests-fix-git-env-test` |
| Updated | 2026-12-30 |

## Where this stands

All tasks in `docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md` are complete and the build commands pass. Handing off to `/codeo:qc`.

## Questions

None.

## Notes

None.

## Outcome

Implemented all three tasks from `docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md`:

- **Task 1 (`tests/git-env.test.sh`):**
  - Reproduced the failure in a temporary git repository with repo-local `user.name` and `init.defaultBranch` (`FAIL t_helper_scrubs_caller_git_config_env: control failed: hostile GIT_CONFIG_GLOBAL did not take effect (got 'Local Repo User')`, exit 1).
  - Updated `t_helper_scrubs_caller_git_config_env` to run its three negative-control `git config --get` probes from `$d` with `GIT_CEILING_DIRECTORIES` set to the physical path of `$scratch` (`pwd -P`), isolating them from any repo-local `.git/config` in the caller's working directory while still verifying `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_COUNT`, and `GIT_CONFIG_PARAMETERS` leak before `tests/git-env.sh` is sourced and are scrubbed afterwards.
  - Added regression case `t_helper_passes_from_repo_with_local_config` to `cases=(...)`.
- **Task 2 (`tests/release-runner.test.sh`):**
  - Updated Case 13 (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`) to replace the broad substring check `"901"` with specific PR, URL, and branch assertions (`PR #901`, `/pull/901`, `release/v9.9.9`, `PR #902`, `/pull/902`, `release/v8.8.8`) that cannot match commit SHAs in `$out`.
- **Task 3 (`changelog.d/739.md`):**
  - Added changelog fragment `changelog.d/739.md`.

**Documentation:** No page under `docs/` changed (per plan).

**Build:** All configured suite `build` commands (`containers`, `shellcheck`, `tests`, `mac`) are `true` (exit 0).

**Deviations:** None.

## Log

- 2026-12-30 — implemented tasks 1–3 from docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md · cost: unavailable · time: unavailable

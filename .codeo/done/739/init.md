# Issue #739 — init

| | |
|---|---|
| Issue | [#739](https://github.com/kbajpai/codeo/issues/739) |
| Branch | `fix/739-tests-fix-git-env-test` |
| Owner | `kbajpai` |
| Base | `main` at `54b3b3be69ef8623f805aaa9d84e58ad56d7617a` |
| Updated | 2026-12-30 |

## Where this stands

Branch `fix/739-tests-fix-git-env-test` cut off `main` at `54b3b3be69ef8623f805aaa9d84e58ad56d7617a` and pushed. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Fix two test flakes in `tests/git-env.test.sh` and `tests/release-runner.test.sh`: isolate `t_helper_scrubs_caller_git_config_env`'s negative controls from repo-local `.git/config` values, and narrow `resumes_open_release_pr_and_ignores_fork_or_wrong_base`'s fork-PR assertion so it does not match commit SHAs containing `901`.

**Acceptance criteria (verbatim from #739):**

- [ ] Running `bash tests/git-env.test.sh` from a git repository whose `.git/config` sets `user.name` (and `init.defaultBranch`) passes.
- [ ] `t_helper_scrubs_caller_git_config_env` still fails if `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_COUNT`, or `GIT_CONFIG_PARAMETERS` fails to take effect in the negative control or leaks past `tests/git-env.sh`.
- [ ] `tests/release-runner.test.sh` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`) does not fail when a commit hash in `$out` contains `901`, and still fails if PR `#901` is resumed or printed as the resumed PR.
- [ ] `bash tests/run.sh` passes cleanly (including `tests/git-env.test.sh` and `tests/release-runner.test.sh`).

**Out of scope:** Changing production behavior of `tests/git-env.sh` or `scripts/release.sh`; auditing unrelated test files for other potential flakes.

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-30 — initialized: branch fix/739-tests-fix-git-env-test off main at 54b3b3be69ef8623f805aaa9d84e58ad56d7617a · cost: codeo 1.14.0 · 3m · gemini-4-neon-high 137k in + 1.6M cached / 14k out · time: model 0m30s · tools 1m33s · network 1m10s · engineer 0m00s · idle 0m00s · wall 3m13s · on unrecorded

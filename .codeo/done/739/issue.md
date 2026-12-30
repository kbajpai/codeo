# Issue #739 — issue

| | |
|---|---|
| Draft | `.codeo/intake/new-tests-git-env-release-runner-flakes.kbajpai/issue.md` |
| Owner | `kbajpai` |
| Updated | 2026-12-30 |
| Source | `.codeo/intake/triage/2026-12-30.kbajpai.3.md` (Q1, Q2) |

## Where this stands

Draft ready for review gate (bundled from triage Q1 and Q2 per engineer instruction). Awaiting explicit engineer approval before filing on GitHub.

## Notes

- Bundled triage items: `qc:734:git-env-local-config` (Q1) and `qc:734:release-runner-hash-collision` (Q2).
- Duplicate check: no open issue covers either flake (only open issues are `#339` and `#733`).
- Phase 1 reproduction confirmed `tests/git-env.test.sh` fails in a repo with local `user.name` set (`FAIL t_helper_scrubs_caller_git_config_env: control failed: hostile GIT_CONFIG_GLOBAL did not take effect (got 'Local Repo User')`, exit 1); confirmed `tests/release-runner.test.sh:785` asserts `assert_not_contains "ignored fork PR #901" "901" "$out"` against output containing commit hashes.
- Proposed labels: `bug`, `priority: medium` (rubric: worth doing; workaround exists or effect is limited, and neither blocker nor high fits). No Issue Type (user-owned repository).

## Draft

**Title:** tests: fix git-env.test.sh local config failure and release-runner.test.sh 901 hash flake

**Labels:** `bug`, `priority: medium`

---

### Description

Two test scripts have environment- and hash-dependent flakes that cause false failures in `bash tests/run.sh` and `tests/mac-check.sh`:

1. **`tests/git-env.test.sh` fails when repo-local `.git/config` sets `user.name`.**
   In `t_helper_scrubs_caller_git_config_env` (`tests/git-env.test.sh:72-87`), the negative-control checks run `git config --get user.name` from the caller's working directory with `GIT_CONFIG_GLOBAL="$d/hostile-global.gitconfig"` (and `GIT_CONFIG_NOSYSTEM=1`), without isolating repo-local `.git/config`. Because git gives repository-local config higher precedence than `GIT_CONFIG_GLOBAL`, any checkout whose `.git/config` defines `user.name` returns the repo-local value instead of `Hostile Global`, failing the test.
   - **Steps to reproduce:**
     1. In a checkout (or temporary git repository) where `git config --local user.name "Local Repo User"` is set, run `bash tests/git-env.test.sh` from inside that repository.
   - **Observed:** `FAIL t_helper_scrubs_caller_git_config_env: control failed: hostile GIT_CONFIG_GLOBAL did not take effect (got 'Local Repo User')` (exit 1).
   - **Expected:** `tests/git-env.test.sh` passes regardless of whether the surrounding repository's `.git/config` sets `user.name` (or other git config keys exercised by the negative controls).

2. **`tests/release-runner.test.sh` flakes when a generated commit hash contains `901`.**
   In `resumes_open_release_pr_and_ignores_fork_or_wrong_base` (`tests/release-runner.test.sh:767-788`), the test fixtures a fork PR `#901` alongside the real release PR `#888` and asserts `assert_not_contains "ignored fork PR #901" "901" "$out"` (`tests/release-runner.test.sh:785`). Because `$out` includes git commit SHAs generated at runtime, any commit hash containing the 3-character substring `901` causes a spurious failure.
   - **Observed:** During QC for `#734` (`tests/mac-check.sh`), `resumes_open_release_pr_and_ignores_fork_or_wrong_base` failed once and passed on re-run and in a clean clone.
   - **Expected:** The assertion verifies that fork PR `#901` (and wrong-base PR `#902`) was not resumed without matching arbitrary substrings inside commit SHAs.

### Motivation / Context

Both issues surfaced during `/codeo:implement` and `/codeo:qc` for `#734` (recorded in `.codeo/done/734/implement.md` and `.codeo/done/734/qc.md`). False test failures disrupt local development checkouts that set repo-local `user.name` and introduce non-deterministic flakes in `codeo gate` / `tests/mac-check.sh`.

### Key Requirements

- `tests/git-env.test.sh` negative-control checks must not be affected by repo-local `.git/config` settings in the checkout where the test is invoked, while still proving that hostile `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_COUNT`, and `GIT_CONFIG_PARAMETERS` leak into `git` before `tests/git-env.sh` is sourced and are scrubbed after.
- `tests/release-runner.test.sh` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`) must assert that fork PR `#901` (and wrong-base PR `#902`, if checked) was ignored in a way that cannot falsely trigger when a generated commit SHA happens to contain `901`.
- Both test scripts must continue to work on Linux and macOS (Bash 3.2+).

### Acceptance Criteria

- [ ] Running `bash tests/git-env.test.sh` from a git repository whose `.git/config` sets `user.name` (and `init.defaultBranch`) passes.
- [ ] `t_helper_scrubs_caller_git_config_env` still fails if `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_COUNT`, or `GIT_CONFIG_PARAMETERS` fails to take effect in the negative control or leaks past `tests/git-env.sh`.
- [ ] `tests/release-runner.test.sh` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`) does not fail when a commit hash in `$out` contains `901`, and still fails if PR `#901` is resumed or printed as the resumed PR.
- [ ] `bash tests/run.sh` passes cleanly (including `tests/git-env.test.sh` and `tests/release-runner.test.sh`).

### Out of Scope

- Changing production behavior of `tests/git-env.sh` or `scripts/release.sh`.
- Auditing unrelated test files for other potential flakes.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.codeo/done/734/qc.md` (`## Notes`) and `.codeo/done/734/implement.md` (`Deviations`)
- `tests/git-env.test.sh:72-87` (`t_helper_scrubs_caller_git_config_env`)
- `tests/release-runner.test.sh:767-788` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`)
- Triage run `.codeo/intake/triage/2026-12-30.kbajpai.3.md` (`qc:734:git-env-local-config`, `qc:734:release-runner-hash-collision`)

## Outcome

Filed as #739 (https://github.com/kbajpai/codeo/issues/739).

## Log

- 2026-12-30 — drafted bundled bug issue from triage Q1+Q2; awaiting review gate approval · cost: unavailable · time: unavailable
- 2026-12-30 — filed as #739 (https://github.com/kbajpai/codeo/issues/739) · cost: unavailable · time: unavailable

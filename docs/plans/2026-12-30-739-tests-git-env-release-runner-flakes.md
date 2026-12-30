# Plan: Fix `git-env.test.sh` local config failure and `release-runner.test.sh` 901 hash flake (#739)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` or `superpowers:executing-plans` to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate two environment- and hash-dependent test flakes in `tests/git-env.test.sh` and `tests/release-runner.test.sh` so both suites pass deterministically on Linux and macOS (Bash 3.2+).

**Architecture:**
1. In `tests/git-env.test.sh` (`t_helper_scrubs_caller_git_config_env`), run the three negative-control `git config --get` probes from the non-repository scratch directory `$d` with `GIT_CEILING_DIRECTORIES="$scratch"` so repo-local `.git/config` in the caller's working directory cannot shadow `GIT_CONFIG_GLOBAL`, while still proving that hostile `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_COUNT`, and `GIT_CONFIG_PARAMETERS` leak into `git` before `tests/git-env.sh` is sourced and are scrubbed afterwards. Add a regression case running the helper check from a temporary git repository whose `.git/config` sets `user.name` and `init.defaultBranch`.
2. In `tests/release-runner.test.sh` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`), replace the overly broad `assert_not_contains "ignored fork PR #901" "901" "$out"` check with specific PR/URL/branch assertions (`PR #901`, `/pull/901`, `release/v9.9.9`, `PR #902`, `/pull/902`, `release/v8.8.8`) that cannot match hex commit SHAs in `$out` yet still fail if fork PR `#901` or wrong-base PR `#902` is resumed.

**Tech Stack:** Bash 3.2–5.3, `git`, `shellcheck`.

**Spec:** GitHub issue #739 and `.codeo/739/plan.md`.

## Global Constraints

- Bash 3.2 and BSD/macOS portable (`tests/git-env.test.sh` and `tests/release-runner.test.sh` both run under `tests/mac-check.sh` and `tests/gnu-free.test.sh`).
- Keep `set -euo pipefail` safe (no `producer | grep -q` pipelines).
- Do not change production behavior of `tests/git-env.sh` or `scripts/release.sh`.
- Do not audit or edit unrelated test files.
- No documentation page under `docs/` moves; add `changelog.d/739.md`.
- No invariants document and no shared environment are configured.

## File Structure

- `tests/git-env.test.sh`: isolate negative-control `git config --get` calls in `t_helper_scrubs_caller_git_config_env` and add regression case `t_helper_passes_from_repo_with_local_config`
- `tests/release-runner.test.sh`: narrow fork/wrong-base PR assertions in `resumes_open_release_pr_and_ignores_fork_or_wrong_base`
- `changelog.d/739.md`: changelog fragment

## Tasks

### Task 1: Isolate negative-control git config probes in `tests/git-env.test.sh`

**Files:**
- Modify: `tests/git-env.test.sh`

- [ ] **Step 1: Reproduce the failure (TDD red).** Run `bash tests/git-env.test.sh` from a temporary git repository where `git config --local user.name "Local Repo User"` and `git config --local init.defaultBranch "local-repo-branch"` are set. Confirm it fails with `FAIL t_helper_scrubs_caller_git_config_env: control failed: hostile GIT_CONFIG_GLOBAL did not take effect (got 'Local Repo User')`.
- [ ] **Step 2: Isolate negative controls.** In `t_helper_scrubs_caller_git_config_env`, run `ctrl_global`, `ctrl_count`, and `ctrl_param` inside `$d` (`cd "$d" && GIT_CEILING_DIRECTORIES="$scratch" ...`).
- [ ] **Step 3: Add regression case.** Add `t_helper_passes_from_repo_with_local_config` (listed in `cases=(...)`) that creates a temporary git repository with local `user.name` and `init.defaultBranch` configured and runs `t_helper_scrubs_caller_git_config_env` from inside that repository, asserting it succeeds with zero failures.
- [ ] **Step 4: Proof of done.** Run `bash tests/git-env.test.sh` both from the repo root and from a temporary git repo with repo-local `user.name` and `init.defaultBranch` set → exit 0, `all cases passed`; also verify `bash tools/shellcheck.sh` passes on `tests/git-env.test.sh`.

### Task 2: Narrow fork/wrong-base PR assertions in `tests/release-runner.test.sh`

**Files:**
- Modify: `tests/release-runner.test.sh`

- [ ] **Step 1: Update Case 13 (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`).** Replace `assert_not_contains "ignored fork PR #901" "901" "$out"` with targeted checks verifying neither `PR #901`, `/pull/901`, `release/v9.9.9` (fork PR) nor `PR #902`, `/pull/902`, `release/v8.8.8` (wrong-base PR) appear in `$out`.
- [ ] **Step 2: Verify assertion catches a resumed `#901` and ignores `901` in a commit SHA.** Confirm `$out` formats resumed PRs as `PR #<num>` / `/pull/<num>` / `(<branch>)` and that a synthetic `$out` containing a commit SHA like `abc901def` passes the assertions while `PR #901` fails them.
- [ ] **Step 3: Proof of done.** Run `bash tests/release-runner.test.sh` → exit 0, `all cases passed`.

### Task 3: Add changelog fragment and verify build

**Files:**
- Create: `changelog.d/739.md`

- [ ] **Step 1: Add `changelog.d/739.md`.** Single bullet describing both test flake fixes with `(#739)`.
- [ ] **Step 2: Proof of done.** Confirm `bash tests/run.sh git-env release-runner` exits 0 (`all cases passed`) and `bash tools/shellcheck.sh` exits 0.

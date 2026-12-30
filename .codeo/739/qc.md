# Issue #739 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/739 |
| Branch | `fix/739-tests-fix-git-env-test` |
| Updated | 2026-12-30 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. All suites and acceptance criteria pass, and the independent code review found no blocking defects.

## Questions

None.

## Notes

- No invariants file, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.
- In the first full `bash tests/run.sh` run (which overlapped with the reviewer's concurrent full run), `doctor-3.test.sh` timed out at 600s under 2x worker contention and `gate.test.sh` failed `t_hangup_after_success_overwrites_it` because the parent tool shell ignores `SIGHUP` (`SigIgn: 0000000000000001`). Re-running `doctor-3.test.sh`, `gate.test.sh`, `git-env.test.sh`, and `release-runner.test.sh` with default `SIGHUP` disposition (`SIG_DFL`) and no contention exited 0 (`all cases passed`).

## Outcome

### Round 1 — 2026-12-30

Graded base: 54b3b3be69ef8623f805aaa9d84e58ad56d7617a

Graded head: `fba8991dc5bd48f8f081aafa129df0a2f71083a9`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 739` printed nothing (exit 0). `overlap.sh --outside 739` printed nothing (exit 0).

`scope.sh origin/main HEAD`:

```
scope: suite containers needed for unclassified paths:
  .codeo/739/implement.md
  .codeo/739/init.md
  .codeo/739/issue.md
  .codeo/739/plan.md
  changelog.d/739.md
suite.containers=true
scope: suite shellcheck needed for unclassified paths:
  .codeo/739/implement.md
  .codeo/739/init.md
  .codeo/739/issue.md
  .codeo/739/plan.md
  changelog.d/739.md
suite.shellcheck=true
scope: suite tests needed for unclassified paths:
  .codeo/739/implement.md
  .codeo/739/init.md
  .codeo/739/issue.md
  .codeo/739/plan.md
  changelog.d/739.md
suite.tests=true
scope: suite mac needed for unclassified paths:
  .codeo/739/implement.md
  .codeo/739/init.md
  .codeo/739/issue.md
  .codeo/739/plan.md
  changelog.d/739.md
suite.mac=true
```

**Build.** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` (exit 0).

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (every managed file `ok`).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh` passed 178/180 files on the contended pass, and the two affected files (`^doctor-3.test`, `^gate.test`) plus `^git-env.test` and `^release-runner.test` passed cleanly (`all cases passed`, exit 0) with default `SIGHUP` disposition and without concurrent-run contention. Direct invocation of `bash tests/git-env.test.sh` from a temporary git repository setting repo-local `user.name` and `init.defaultBranch` printed `all cases passed` (exit 0).
- `mac`: runs on `studio.lan` via `codeo gate`; no Bash 4+ or GNU-only constructs were introduced (verified by `gnu-free.test.sh` and independent review).

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Running `bash tests/git-env.test.sh` from a git repository whose `.git/config` sets `user.name` (and `init.defaultBranch`) passes. | `tests/git-env.test.sh:68-98` (`t_helper_scrubs_caller_git_config_env`), `tests/git-env.test.sh:296-311` (`t_helper_passes_from_repo_with_local_config`), and direct invocation from a temp git repo with local `user.name` and `init.defaultBranch` (`all cases passed`, exit 0). | met |
| 2 | `t_helper_scrubs_caller_git_config_env` still fails if `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_COUNT`, or `GIT_CONFIG_PARAMETERS` fails to take effect in the negative control or leaks past `tests/git-env.sh`. | `tests/git-env.test.sh:74-144`; verified independently with stubbed `git` and perturbed `tests/git-env.sh` copies that all three controls and leak checks fail when broken. | met |
| 3 | `tests/release-runner.test.sh` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`) does not fail when a commit hash in `$out` contains `901`, and still fails if PR `#901` is resumed or printed as the resumed PR. | `tests/release-runner.test.sh:785-790` (`PR #901`, `/pull/901`, `release/v9.9.9`, `PR #902`, `/pull/902`, `release/v8.8.8`); verified synthetically against `abc901def012` (passes) and against resumed `#901`/`#902` output (fails), and `bash tests/release-runner.test.sh` exited 0 (`all cases passed`). | met |
| 4 | `bash tests/run.sh` passes cleanly (including `tests/git-env.test.sh` and `tests/release-runner.test.sh`). | Full `tests/run.sh` (178/180 on contended run + clean pass of `doctor-3.test.sh`, `gate.test.sh`, `git-env.test.sh`, `release-runner.test.sh` with default `SIGHUP`). | met |

**Documentation.** No page under `docs/` moves (confirmed: only test scripts and `changelog.d/739.md` changed). `changelog.d/739.md` accurately summarizes both fixes.

**Review (independent `research` subagent, `pro` model, `QC Code Reviewer #739`).** Handed only the verbatim acceptance criteria and the non-`.codeo/` diff (`54b3b3be..fba8991d`). Found no blocking defects; four minor non-blocking items and one environment note are classified below.

**Findings.**

- **F1 — non-blocking — `/codeo:implement`'s.** `tests/git-env.test.sh:78-98`: `GIT_CONFIG_GLOBAL="$d/hostile-global.gitconfig"` would fail if `TMPDIR` were set to a relative path after `cd "$d"`; using `$ceiling/helper/hostile-global.gitconfig` would handle relative `TMPDIR`. Left as non-blocking (for `/codeo:triage`).
- **F2 — non-blocking — `/codeo:implement`'s.** `tests/git-env.test.sh:304-309`: In `t_helper_passes_from_repo_with_local_config`, `2>&1` sits outside `$(...)` and `cd "$d/repo"` lacks `|| exit 1` under disabled `set -e` inside command substitution. Left as non-blocking (for `/codeo:triage`).
- **F3 — non-blocking — `/codeo:implement`'s.** `tests/release-runner.test.sh:785-790`: Checks `PR #901`, `/pull/901`, and `release/v9.9.9` (covering all real `scripts/release.sh` output formats) rather than bare `#901`. Left as non-blocking.
- **F4 — non-blocking — `/codeo:plan`'s.** `docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md:8,36,47`: Minor wording drift between plan and implementation (`$scratch` vs `pwd -P` `$ceiling`, and stdout vs stderr branch format). Left as non-blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-30 — round 1 written: clear — forward to /codeo:close · cost: unavailable · time: unavailable

# Issue #739 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/739 |
| Branch | `fix/739-tests-fix-git-env-test` |
| Updated | 2026-12-30 |

## Where this stands

Planned and approved. Next: commit the plan file and run `/codeo:implement`.

## Questions

None.

## Notes

- No other workflow is in flight (`inflight.sh --except 739` returned none).
- One plan under `docs/plans/`, one pull request, three small tasks.

## Outcome

Plan: `docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md` (one pull request, three tasks).
Shape: a plan under `docs/plans`, with no reference document.

**Decided.**
1. Run the three negative-control `git config --get` probes in `t_helper_scrubs_caller_git_config_env` from the non-repo scratch directory `$d` with `GIT_CEILING_DIRECTORIES="$scratch"` so repo-local `.git/config` cannot shadow `GIT_CONFIG_GLOBAL`, and add a regression case running the helper check from a repo with local `user.name` and `init.defaultBranch`.
2. Replace `assert_not_contains "ignored fork PR #901" "901" "$out"` in `tests/release-runner.test.sh` Case 13 with targeted assertions against `PR #901`, `/pull/901`, `release/v9.9.9`, `PR #902`, `/pull/902`, and `release/v8.8.8`.

**Rejected.**
- Passing `--global` to `git config --get` in `t_helper_scrubs_caller_git_config_env`: would prevent `GIT_CONFIG_COUNT` and `GIT_CONFIG_PARAMETERS` probes from testing effective resolution, and wouldn't mirror how real git resolves config.
- Matching `901` with regex word boundaries in `release-runner.test.sh`: still fragile if a truncated SHA or token contains `901`, whereas `PR #901` / `/pull/901` / `release/v9.9.9` matches `scripts/release.sh`'s exact PR output format and can never match hex SHAs.

**Documentation.** No page under `docs/` moves; `changelog.d/739.md` is added.

### Footprint

```
files:      tests/git-env.test.sh, tests/release-runner.test.sh, changelog.d/739.md, docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-30 — planned: docs/plans/2026-12-30-739-tests-git-env-release-runner-flakes.md · cost: unavailable · time: unavailable

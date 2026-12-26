# Issue #624 — init

| | |
|---|---|
| Issue | [#624](https://github.com/kbajpai/codeo/issues/624) — The test suite's result depends on the caller's git settings |
| Step | init |
| Branch | `fix/624-test-suite-s-result-depends` |
| Owner | `kbajpai` |
| Base | `main` at `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/624-test-suite-s-result-depends` off `main` at `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** In the dev container, where `GIT_CONFIG_GLOBAL` is set, `bash tests/script-progress.test.sh` exits 1 with 7 `t_wiki_progress` failures on `main` (08abfd8). With the variable unset, all 6 cases pass. Git then ignores the test's `$HOME/.gitconfig` and its `insteadOf` rewrite.
- **Acceptance Criteria:**
  - [ ] `bash tests/script-progress.test.sh` passes with `GIT_CONFIG_GLOBAL` set to a real file.
  - [ ] `bash tests/run.sh` passes in the dev container without unsetting anything.
  - [ ] A check fails if a test's result again depends on the caller's `GIT_CONFIG_GLOBAL`.
- **Out of Scope:** - Changing the dev container's `GIT_CONFIG_GLOBAL`.
- **Unresolved Questions:** None.
- **Branch:** `fix/624-test-suite-s-result-depends` off `origin/main` (`d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`).
- **Adopted Intake Dossier:** `.codeo/624/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/624-test-suite-s-result-depends off main at d3ae541f47f47d43abcd70adfcf5de4c2513a3f4 · cost: unavailable · time: unavailable

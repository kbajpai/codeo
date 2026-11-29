# Issue #234 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/234 |
| Branch | `docs/234-release-v1-0-13-once` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 is finished: Tasks 1-11 done, release `v1.0.13` tagged and published, this branch pinned to it. Task 12 (your container rebuild and `claude plugin list`) waits until the pin PR merges. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- Ruling: the plan's Task 1 proof `grep -c 'v1.0.9.1\|v1.0.9;x' tests/install.test.sh` expects at least 2, but `grep -c` counts lines and both stubs share line 348 (`origin/main` also gives 1); accepted as passed, stubs unchanged.
- Ruling: Tasks 5 and 6's push and PR were run by the controller, not a subagent (deterministic commands); no separate whole-branch review was dispatched, `/codeo:qc` grades the change.
- The README's `/codeo:close` Troubleshooting Fix line ("settle it yourself, then run `/codeo:close` again") follows `skills/close/SKILL.md`, not something the script does.

## Outcome

Plan: `docs/plans/2026-11-29-release-v1-0-13.md`. Tasks 1-11 are done; Task 12 (rebuild, then check the plugin version) is yours and waits for the pin PR.

**Built**
- Release PR #241 merged as `63de7343fc5e250a053b4cab919bb5d4c689920a` (opened 15:04Z, merged 15:10Z, 2026-11-29): versions moved to 1.0.13, `tests/quickstart.test.sh` reads `tools/changelog.sh cat`, README corrected (how `codeo update` ends) and completed (help and man page, the `archive:` refusals, the per-login run files), changelog assembled with `Safe to bump mid-workflow: no` (from #198).
- Task 8: a clean clone at that SHA reports `1.0.13` and `bash tests/run.sh` ends `all cases passed`.
- Task 9: tag `v1.0.13` is on origin at that SHA, lightweight (`git ls-remote --tags origin v1.0.13`).
- Task 10: GitHub Release `v1.0.13` (`Latest`, not draft, not prerelease), notes from the changelog section, first line `Config schema: 1 (unchanged)`.
- Task 11: `.codeo/config.json` `plugin.ref` is `v1.0.13` (`4633866`); `origin/main` merged in (`6ce7ae8`, one commit, no conflict, no `also changed on` lines); `bash tests/run.sh` ends `all cases passed` on this branch. `overlap.sh 234` printed nothing.

**Documentation pages changed:** `README.md` (in the release PR) and `docs/updating.md` (version numbers only).

**Build result:** the suite's `build` is `true`; `bash tests/run.sh` was also run on the branch, passing.

**Deviations:** the plan's Task 1 proof expected at least 2 lines for the refused-version stubs; both share one line, so 1 is right (ruling in `## Notes`). Tasks 5-6's commands ran in the controller, not a subagent. Not yet true: criterion 6 (the pin merged through its own PR) is met when `/codeo:close`'s PR merges, and criterion 7 needs your rebuild after that.

## Log

- 2026-11-29 — Tasks 1-6 done, release PR #241 opened, waiting for the merge · cost: 10m · sonnet-5-5 150k in + 6.5M cached / 25k out
- 2026-11-29 — tasks 7-11: clean clone, tag, Release, pin · cost: 27m · sonnet-5-5 155k in + 8.3M cached / 30k out

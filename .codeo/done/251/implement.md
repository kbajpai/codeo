# Issue #251 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/251 |
| Branch | `feat/251-release-v1-0-14-main` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 is finished: Tasks 1-9 done, release `v1.0.14` tagged at `ff7d690` and published, this branch merged with `main` and pinned to it (`6b74340`). Task 10 (your container rebuild and `claude plugin list`) waits until the pin PR merges. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- Ruling: the plan's Task 1 proof `grep -c 'v1.0.9.1\|v1.0.9;x' tests/install.test.sh` expects at least 2, but `grep -c` counts lines and both stubs share one line (`origin/main` gives 1 too; `grep -o` shows each once on both sides); accepted as passed, stubs unchanged.
- Ruling: Task 4's suite run, push and `gh pr create` ran in the controller, not a subagent (deterministic commands), as did Tasks 5-9's commands; no whole-branch review was dispatched, `/codeo:qc` grades the change.
- The release PR opened 2026-11-30T13:50:09Z, the date the changelog heading and both `.TH` lines carry.
- After the merge of `main` into this branch, `.claude-plugin/plugin.json` here says 1.0.14 while the installed plugin is still 1.0.13 and `plugin.ref` says v1.0.14, so `/codeo:doctor`'s `plugin-pin` check fails until the rebuild (Task 10); that is the expected order.

## Outcome

Plan: `docs/plans/2026-11-30-release-v1-0-14.md`. Tasks 1-9 are done; Task 10 (rebuild, then check the plugin version) is yours and waits for the pin PR.

**Built.**
- Release PR #254 (`release/v1.0.14` from `origin/main` at `4a5c652`, 16 files, merged as `ff7d6907466c28dcc04e0b629932a3e07273ce04`): the version moved (`plugin.json`, both `CODEO_VERSION=` lines, both `.TH` lines with date 2026-11-30, `install.sh`, `README.md`, `docs/updating.md`, `tests/install.test.sh`, with `1.0.14`→`1.0.15` first for #200's "newer codeo" examples), `README.md` corrected (the usage-error `Try` line, doctor's `--markdown` and exit statuses), and `CHANGELOG.md`'s `## v1.0.14 — 2026-11-30` assembled from the six fragments (30 bullets), the fragments removed.
- Clean clone of `ff7d690`: version 1.0.14, `bash tests/run.sh` ends `all cases passed`.
- Tag `v1.0.14` (lightweight) on `ff7d690`, pushed by the engineer; GitHub Release `v1.0.14` created from the changelog section (30 bullets, first line `Config schema: 1 (unchanged)`, not a draft, not a prerelease, marked Latest).
- This branch: `origin/main` merged in (1 commit), `.codeo/config.json` `plugin.ref` set to `v1.0.14` (`6b74340`).

**Documentation changed:** `README.md` (two sentences) and `docs/updating.md` (version numbers only), both in #254.

**Build result:** the suite's `build` is `true`; `bash tests/run.sh` also ran on the release branch, on the clean clone and on this branch after the pin, passing each time.

**Deviations:** the Task 1 proof count (ruling in `## Notes`). Not yet true: criterion 6 (the pin merged through its own PR) is met when `/codeo:close`'s PR merges, and criterion 7 needs your rebuild after that.

## Log

- 2026-11-30 — Tasks 1-4 done, release PR #254 opened, waiting for the merge · cost: 10m · sonnet-5-5 242k in + 6.2M cached / 36k out
- 2026-11-30 — Tasks 5-6: #254 merged as ff7d690, clean-clone test passed (1.0.14, all cases passed), release worktree removed, waiting for the tag push · cost: unavailable (no separate reading was taken for this short turn; it is inside the next line's)
- 2026-11-30 — tasks 7-9: tag verified, Release published, pin on this branch · cost: 46m · sonnet-5-5 249k in + 8.9M cached / 43k out

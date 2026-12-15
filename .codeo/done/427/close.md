# Issue #427 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/427 |
| Branch | `fix/427-fix-red-macos-ci-job` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Pull request #435 is open and waiting on the engineer: it was opened as a draft by `/codeo:implement`; this run recorded it and archived the dossier. Mark it ready for review, refresh its body from the archived dossiers, review and merge it, then run `/codeo:close` again.

## Questions

None.

## Notes

- Beside #405 (plan Q5, Q6): both edit `tests/cmd-mode.test.sh`; whichever merges second rebases.
- The pull request's body and draft state were not touched here, as the engineer said they would mark it ready and refresh the body after this archive.
- No shared environment is configured, so there was no lease to release.
- Non-blocking findings carried forward from `qc.md` round 2 (F7 to F11): the dead "no export directory was made" guard in `cm_export_gone` (`tests/cmd-mode.test.sh`), the `serve-portable` wording in `CONTRIBUTING.md` and `changelog.d/427.md`, the `gnu-free` scan's `sha256sum` and file-coverage gaps, the `suites ok` seconds including toolchain time, and an unreachable empty `.secs` case in `tests/run.sh`.
- After the merge: record the first `macos` run on `main` (criteria 1 and 3 can only be shown there).

## Outcome

### Round 1 — pull request opened
2026-12-15

#435 https://github.com/kbajpai/codeo/pull/435

Went out on `qc.md` round 2, ``**Verdict: clear — forward to `/codeo:close`.**`` (head `2a3d1f8`; CI run 49432929708: `macos` 670 s, every job green). No override. Tree clean and pushed, a merge with `origin/main` is clean, `base-moved.sh` found nothing moved under a graded file, `overlap.sh` found no overlap.

## Log

- 2026-12-15 — recorded pull request #435 (opened as a draft by implement), archived the dossier; board: In review on #427 · cost: codeo 1.1.1 · 1m · sonnet-5-5 36k in + 818k cached / 3k out · time: model 0m17s · tools 0m20s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m37s · on linux-x86_64

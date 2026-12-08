# Issue #302 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 |
| Branch | `docs/302-make-codeo-issue-add-how` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. All six tasks of `docs/plans/2026-12-08-issue-start-section-302.md` are committed, each reviewed, and the affected tests end `all cases passed`. Two files of the full suite fail on `origin/main` too (see Notes). Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-08 — `sync-main.sh` and `overlap.sh 302` ran at the start of the round: the branch already contained `origin/main` and no overlap was left unraised.
- 2026-12-08 — `bash tests/run.sh` (full suite, 7 minutes) failed three files: `modes.test.sh` (a real fault of this branch: `scripts/issue-start.sh` was not executable; fixed in `ba0bd94`, `modes` now passes) and `codeo-pool.test.sh` and `home-launch.test.sh` (`N sleep process(es) left behind`). The last two fail the same way on an untouched `origin/main` checkout in this container (a `sleep infinity` process there is counted), so they are not this branch's; neither file is touched here. No other file failed.
- 2026-12-08 — no `needs lease` task, no shared environment configured: no lease taken, nothing deployed.

## Outcome

| Task | Commit | What |
|---|---|---|
| 1 | `9b5a86e` | `issue/start-section` registered in `lib/extension-points.tsv`, documented in `docs/extension-points.md` and listed in `docs/skills.md`; `tests/overlay.test.sh` covers absent and present. Seen failing first (`unknown extension point`). |
| 2 | `8a318f4`, `ba0bd94` | `lib/issue-start.md` (default text), `scripts/issue-start.sh` (`add`, `fill`) and `tests/issue-start.test.sh` (nine cases, including the `codeo --help` check and its self-test). Seen failing first (script missing); the mutation `codeo frobnicate <N>` made the help case fail. `ba0bd94` set the executable bit and made the overlay's stderr use `mktemp`, with a case for an unwritable `TMPDIR`. |
| 3 | `a51d61c`, `0323a78` | `skills/issue/SKILL.md` steps 4, 6 and 7, rule issue-11 with its inventory bullet and pin, new cases in `tests/issue-skill.test.sh`. The review found two Important wording gaps (the create call must file the body with the section; the PATCH runs only after `fill` exits 0); both fixed in `0323a78` and re-reviewed clean. |
| 4 | `95c0cbe` | `docs/skills.md` (purpose paragraph, reads-and-writes bullet, non-goal) and `docs/first-workflow.md` step 1. |
| 5 | `a0a2b39` | `changelog.d/302.md`. |
| 6 | none | the full suite, as in Notes. |

**Build.** The shell suite's `build` is `true`; it passed.

**Documentation pages changed.** `docs/extension-points.md`, `docs/skills.md`, `docs/first-workflow.md`, `docs/skills-inventory.md` (rule issue-11), and `changelog.d/302.md`.

**Checks run here.** On the final tree: `bash tests/run.sh` for `issue-start`, `issue-skill`, `overlay`, `skills`, `inventory`, `modes`, `pipefail`, `agnostic`, `changelog` and `links`: each `all cases passed`. shellcheck on the new and changed shell files prints only SC1091 for `source`, as `overlay.sh` does.

**Deviations from the plan.**
- Task 1 step 4 said `bash tests/run.sh skills` passes after Task 1; its own parenthetical said otherwise. Ruled in the pre-flight scan: `skills` is red between Tasks 1 and 3 (no marker yet), green at Task 3.
- Tasks 4 and 5 went to one implementer in two commits and were reviewed together.
- The final whole-branch review (sonnet) found no Critical or Important issue; its small items were fixed in `ba0bd94`: the overlay stderr temp file, the create-call pin counting both calls, and the wording of the step 4 note. Left alone as cosmetic: no blank line before `### Reference` in a body that has none, and LF inserted into a CRLF body.
- Every subagent ran on `sonnet` (`models.subagent`), reviewers included.

## Log

- 2026-12-08 — implemented: tasks 1-6 of docs/plans/2026-12-08-issue-start-section-302.md, no environment, no lease · cost: codeo 1.1.0 · 23m · sonnet-5-5 587k in + 13.3M cached / 70k out

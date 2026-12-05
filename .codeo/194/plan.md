# Issue #194 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Planned: the plan is `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md` (unstaged). Commit it, then run `/codeo:implement`.

| | |
|---|---|
| Plan | `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, 16 tasks; no reference doc (no architectural choice outlives the work) |

**What it does.** Criterion 1 of #194 already holds (#195-#201 closed). Three read-only audits of `main` found the gaps in criteria 2-4; the plan closes them test-first and ends with the engineer's own step.

**Decisions** (Q1-Q10; "Go with your picks" throughout, Q8 chosen by the engineer):
- Fix G1, G7, G8, G9, G10 (ownership), F1, F2, F3 and F4 (fail-open); F5 is filed as its own issue.
- Container owner is the GitHub login (Q8), `CODEO_OWNER` no longer a bypass, `--override "<words>"` recorded in the tracking comment; containers made before this change are still found by their OS-user names.
- An unverified web login never satisfies `lock.sh verify`; a hosted session passes with `--override`.
- Legacy fallbacks (G2, G4, G6, G11) are accepted, documented, and removed by a follow-up issue after v1.1.0.
- `doctor` gains rows for `issue/**`, CODEOWNERS paths, the claim/live-ref assumption and the board `Status` options; the token scope and the new rows go in the release checklist and troubleshooting.
- The live rulesets are applied by the engineer (Task 15) after the pull request merges.
- Sequenced after #268: Tasks 9-11 (the container scripts) wait for it to merge; the other tasks go ahead (Q9, Q10).

**Rejected:** OS user as the container identity (Q8); closing the legacy fallbacks now; fixing F5 here; proceeding beside #268.

**Documentation the plan changes:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `.devcontainer/README.md`, `.devcontainer/codeo.1`, `.sbx/README.md`, and `changelog.d/194.md`. No wiki module.

**Intake questions resolved:** `init.md` Q1 stays as recorded there (verify the criteria, fix gaps, then close the tracker); nothing else was open.


## Log

- 2026-12-05 — Q1-Q7 raised · cost: codeo 1.0.14 · 6m · fable-5-2 73k in + 679k cached / 7k out · sonnet-5-5 535k in + 10.6M cached / 54k out
- 2026-12-05 — Q1-Q7 answered ("Go with your picks"), plan drafted, Q8 raised · cost: codeo 1.0.14 · codeo 1.0.14 · 3m · sonnet-5-5 148k in + 1.2M cached / 27k out
- 2026-12-05 — Q8 answered (GitHub login), draft reworked for it · cost: codeo 1.0.14 · 6m · sonnet-5-5 166k in + 2M cached / 33k out
- 2026-12-05 — plan approved and written; overlap with #268 raised as Q9 · cost: codeo 1.0.14 · 7m · sonnet-5-5 172k in + 2.5M cached / 35k out
- 2026-12-05 — planned: docs/plans/2026-12-05-verify-multi-engineer-safety-194.md · cost: codeo 1.0.14 · 10m · sonnet-5-5 176k in + 3.3M cached / 40k out

# Issue #322 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-09 |

## Where this stands

Tasks 1-9 of `docs/plans/2026-12-09-user-facing-wiki-322.md` are built, reviewed and committed. Task 10 is the engineer's: saving the wiki's first page on GitHub, signing agy in on their machine, and a real `/codeo:wiki` run. Nothing is open. The next step is `/codeo:qc`.

## Questions

None. The overlaps with #294, #325 and #326 were answered at plan time (Q9-Q12); `overlap.sh` still lists #326's `tests/fixtures/agy/*` and `tests/review.test.sh`, which Q12 covers.

## Notes

- Rebased/merged: `sync-main.sh` merged origin/main twice with no conflict. It also changed on main: `docs/setting-up.md` (#294); this branch's one-clause edit there merged cleanly.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-user-facing-wiki-322.md` |
| Tasks | 1-9 complete; 10 is engineer-only |
| Build | suite `shell` build is `true`: ran, exit 0 |

**Built:**
- `scripts/wiki.sh` (verbs settings, status, stage, generate, check, clone, diff, publish, clean, touched), the `wiki` point of `scripts/review.sh` plus `review.sh refuses`, `github.sh pr files`, `lib/wiki/*`.
- `/codeo:wiki` (`skills/wiki/SKILL.md`, rules wiki-01..05), step 13a of `/codeo:close` (rule close-19), the `wiki` doctor row, config keys `wiki` and `wiki.publish`, extension points `wiki/role-guard` and `wiki/pages`, `wiki` as a home-only role entry (container files restamped), this repository's overlay and `"wiki": {"publish": true}`.
- Tests: `tests/wiki.test.sh`, `review-wiki`, `wiki-skill`, `agy-fixtures`, additions to `close-skill`, `agy-cue`, `role`, `role-guard`, `doctor`, `github`, `readme`, `inventory`.

**Documentation changed:** `docs/wiki.md`, `skills.md`, `skills-inventory.md`, `review-engine.md`, `handoff.md`, `home-checkout.md`, `setting-up.md`, `troubleshooting.md`, `extension-points.md`, `configuration.md`, `README.md`, `changelog.d/322.md`.

**Deviations from the plan:**
- Extra rule `wiki-05` (the role-guard refusal has no override).
- `wiki.sh check` stops reading `pages.md` at a `## Guidance` heading so regeneration notes cannot allow a page name.
- The final review found that `review.agy.repoContext: true` would export the committed tree for the wiki point; the point now forces it off (test added).
- A `**wiki.**` entry in `docs/troubleshooting.md` and a twenty-sixth check in `tests/readme.test.sh`.
- `skills/wiki/SKILL.md` step 9 ends with the closing block, as `tests/closing-block.test.sh` requires.

**Left for the engineer (Task 10):** save a first page in the wiki editor so `<repo>.wiki.git` exists; sign agy in on their machine; run `/codeo:wiki` once and answer its offer. Not run here: a live agy call on the finished skill and any push to the wiki.

**Checks run:** whole `bash tests/run.sh` after the final merge: all cases passed. Minors the task reviews left (see the SDD ledger) are non-blocking.

## Log

- 2026-12-09 — implemented plan Tasks 1-9; Task 10 left to the engineer · cost: codeo 1.1.0 · 0m · sonnet-5-5 15k in + 608k cached / 3k out

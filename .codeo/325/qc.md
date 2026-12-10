# Issue #325 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Updated | 2026-12-10 |

## Where this stands

Round 1 stopped at step 2: `overlap.sh 325` printed six paths #326 has changed or plans to change, raised as Q1. Nothing has been built, run or graded yet. Re-run `/codeo:qc` once Q1 is answered.

## Questions

### Q1 — #326 touches the agy fixtures this branch adds: proceed, sequence, or re-scope?

**Why it matters:** `overlap.sh 325` printed these lines for #326 (`feat/326-widen-agy-beyond-review-context`, assignee kbajpai, step `plan` (working), waiting on `/codeo:implement`):

- #326 `tests/fixtures/agy/README.md`
- #326 `tests/fixtures/agy/boundary-canary.sh`
- #326 `tests/fixtures/agy/boundary-cli-result.txt`
- #326 `tests/fixtures/agy/boundary-container-result.txt`
- #326 `tests/fixtures/agy/boundary-hook-result.txt`
- #326 `tests/fixtures/agy/boundary-user-result.txt`

These are the concrete paths under the `glob:tests/fixtures/agy/**` that plan.md Q8 already settled as *proceed and coordinate* (this branch merges first; #326 rebases). `overlap.sh` does not recognise those paths as raised because Q8 quotes the glob, not the paths. #326's branch has changed none of them so far (its `changed:` line lists only its plan, `scripts/spec-tests.sh` and `tests/spec-tests.test.sh`); the overlap comes from its footprint. With *proceed and coordinate*, QC goes on and grades this branch; with *sequence after #326*, it stops until #326 merges; *re-scope* would mean dropping fixtures the findings rest on.

**Options:**

- **Proceed and coordinate (recommended).** Same as plan.md Q8: these files are new on this branch, #326 only reads them, and this branch merges first.
- **Sequence after #326.** Wait for #326 to merge and rebase onto it.
- **Re-scope.** Move the fixtures out of `tests/fixtures/agy/`.

**Answer:**

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, exit 0; no `also changed on main:` lines. Graded base once grading runs: `2ca53ba` (`git merge-base HEAD origin/main` after the sync).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/325/*.md`, `changelog.d/325.md`); no `deploy=` line (no environment configured).
- `overlap.sh --outside 325`: nothing printed, exit 0.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-10 — round 1 stopped at step 2 on the #326 overlap, Q1 raised · cost: codeo 1.1.0 · 1m · opus-5-5 151k in + 692k cached / 2k out

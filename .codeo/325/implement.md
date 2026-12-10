# Issue #325 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Updated | 2026-12-10 |

## Where this stands

Round 1 is built and reviewed: Tasks 1-8 are done, the engineer's Mac run (Task 5 step 2) is recorded, and the build command exits 0. Task 9 is done: the engineer filed the follow-up as #342 and linked it from #325 and #326. Hand-off is to `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-10 — the engineer ran the container canary on the Mac; the result is `boundary-container-result.txt` (commit 6e6387b). Task 9 is still the engineer's: file the follow-up issue from the draft in the findings note's `## Follow-up issue (draft)` section, in the home checkout, and link it from #325 and #326.
- Deferred minors (ledger): findings note's `--sandbox` start claim is now worded as inferred; `note-hook-shell-write-caveat` wording; the second-user result records three empty agy responses as `denied` (disclosed in the note and in Limits, mechanism probes are the evidence there).

## Outcome

2026-12-10

Plan: `docs/plans/2026-12-09-agy-read-only-boundary-325.md`. Tasks 1-8 done; each task was reviewed (spec and quality), fix rounds run where the review found Important issues, and a final whole-branch review found no Critical issue.

**Built.** `tests/fixtures/agy/boundary-canary.sh` with four candidates (second OS user, `hooks.json` hook, agy's own `--sandbox`/`--settings`, container with a read-only bind mount) and one recorded result file each (`boundary-{user,hook,cli,container}-result.txt`); the shape test in `tests/agy-fixtures.test.sh`; the README rows; the findings note `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` with the recommendation (second OS user, container ranked second; hook and CLI rules are layers) and the follow-up issue draft; `tests/review-docs.test.sh` checks `boundary_findings` and `limits_match_boundary_findings`; `changelog.d/325.md`. Nothing under `scripts/`, `lib/`, `hooks/` or `skills/` changed.

**Documentation changed.** `docs/review-engine.md`: banner, Contents row, Limits (new bullet; plan-mode bullet corrected where the canaries answered what it left unproven), Deferred work (hook-adapter prerequisite).

**Build.** `true` (the configured build command) exits 0. The whole suite was run as a check, not a grade: all pass except `home-launch.test.sh`, which failed once in the full run with stray `sleep` processes from the container and passed alone three times.

**Deviations.** Task 5 ran in two parts by plan (step 2 on the engineer's Mac). The second-user canary ran in the Linux dev container and the container canary on the engineer's Mac, so the cost comparison is not like for like (stated in the note). Untested and marked so: hosted web sessions, `--network none`, the second user on macOS, the hook script on macOS.

**Task 9 (the engineer's), done 2026-12-10.** The follow-up issue is #342, filed from the draft in the findings note and linked from #325 and #326.

## Log

- 2026-12-09 — Tasks 1-5 (step 1) built and reviewed, branch pushed, waiting for the engineer's Mac run · cost: codeo 1.1.0 · 136m · sonnet-5-5 1.5M in + 37.4M cached / 306k out
- 2026-12-10 — Tasks 6-8 built and reviewed; round 1 handed off to /codeo:qc · cost: codeo 1.1.0 · 240m · sonnet-5-5 1.9M in + 45.3M cached / 365k out
- 2026-12-10 — Task 9 confirmed: follow-up #342 filed and linked from #325 and #326 (checked with gh)

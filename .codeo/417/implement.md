# Issue #417 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-14 |

## Where this stands

Round 1, stopped before any task. The branch already contains `origin/main`. `overlap.sh 417` raised two overlaps with #405 (`feat/405-make-codeo-home-single-home`, kbajpai, at `init`, waiting on its own plan questions Q10-Q11), both in files this plan changes (Task 11 for the first, Tasks 10-11 for the second). #405 has a footprint (it lists both files) and no changed files yet. Nothing is built; tasks start when Q1 and Q2 are answered.

## Questions

### Q1 — #405 also plans to change `glob:docs/troubleshooting.md`: proceed and coordinate, sequence after #405, or re-scope?

**Why it matters:** #405 (`feat/405-make-codeo-home-single-home`, assignee kbajpai, step `init`) lists `docs/troubleshooting.md` in its footprint. This plan's Task 11 edits the *Checks from /codeo:doctor* group of that page: the group's intro and summary count, the `superpowers.`, `agy.` and `suites.` entries, and two new entries (`git-identity.`, `host-service.`). #405's pages are about the home container (`home-checkout.md`, `quickstart.md`, `setting-up.md`), so I expect it to touch other sections, but its text is not written yet, and its `host-service`-adjacent wording about the home container could land near mine. The two are edits to different parts of one long file, which git merges cleanly unless the same lines move.
**Options:**
- **proceed and coordinate (recommended).** Implement now; whichever of the two merges second merges the base branch in (step 2a does this) and re-reads the page. Costs a possible small conflict in `docs/troubleshooting.md`, and a note on #405 that Task 11 adds a `host-service.` entry which may need to agree with how #405 words the home container's host service.
- **sequence after #405.** Wait for #405 to merge. No conflict risk, but this branch waits through #405's unanswered questions, its plan and its implementation.
- **re-scope.** Drop Task 11 from this plan and file the troubleshooting entries as a follow-up. Leaves `tests/readme.test.sh` (Q2) and the `doctor_checks` list out of step, so not advised.

**Answer:**

### Q2 — #405 also plans to change `glob:tests/readme.test.sh`: proceed and coordinate, sequence after #405, or re-scope?

**Why it matters:** #405 lists `tests/readme.test.sh` in its footprint. This plan changes it in Task 11 only: the `doctor_checks` list gains `git-identity` and `host-service`, and "twenty-six" becomes "twenty-eight" in the header comment and one failure message. Those are three lines in the doctor checks section of the file; #405 most likely edits other checks (quick start, home checkout). The risk is a textual conflict if #405 touches the same checks block, and a count that would disagree if another workflow adds a doctor row first.
**Options:**
- **proceed and coordinate (recommended).** Implement now; the second to merge resolves any conflict, and a failing `tests/readme.test.sh` after a merge names the exact entry that is missing.
- **sequence after #405.** Wait for it, as for Q1.
- **re-scope.** Leave the `doctor_checks` list and the count to a follow-up; `bash tests/readme.test.sh` would then fail for the two new rows, so the new rows would have to go too.

**Answer:**

## Notes

- 2026-12-14 — `sync-main.sh`: the branch already contains `origin/main`; nothing merged, no `also changed on` lines.
- 2026-12-14 — the plan file `docs/plans/2026-12-14-fix-doctor-bugs-417.md` is committed (`be4a8c3`) and named by `plan.md`'s `## Outcome`; its dossier checks pass.
- 2026-12-14 — lease `skill:doctor` is held by #417 (taken at plan). No shared environment is configured, so there is no environment lease.
- 2026-12-14 — no agy cue in this invocation.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 646k cached / 1k out · time: model 0m24s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m38s · on linux-x86_64

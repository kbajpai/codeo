# Issue #495 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/495 |
| Branch | `fix/495-stop-doctor-skipping-base-branch` |
| Updated | 2026-12-19 |

## Where this stands

Round 1, after answers. Q1-Q3 are answered; Q4-Q5 are the overlap questions with #342 and #392, answered from Q3. The draft is at `.codeo/495/plan-draft.md`, awaiting the engineer's approval at the review gate. Nothing is open.

## Questions

### Q1 — With a committed `github` and your own `local`, are the ruleset rows judged, or shown as informational?

**Why it matters:** the issue's first acceptance criterion allows either, and they differ in the exit status. Judged, a missing or weakened base-branch ruleset is a `fail` row and `doctor` exits 1 for the person who is `local`, exactly as it does for everyone else on that repository. Informational, the rulesets are still read and the finding is printed, but the row stays `ok` and the exit status does not change, so a script or a skill that only reads the status does not notice.
**Options:**
- **Judged, as under `github` (recommended).** The skip follows the committed `gate.mode` alone: `local` there prints `not checked, gate.mode is local`; anything else reads the rulesets and judges all seven rows, whatever the person's own setting. The `(your user setting)` suffix disappears, because a user setting can no longer cause the skip. The `gate` row still follows the effective mode, so a person who is `local` over `github` sees both the `gate` row and judged ruleset rows. One rule, no new row state, and the rows mean the same for everyone on a repository. The cost: a person who is `local` on a `github`-default repository that really has no rulesets (a plan without them, say) gets `fail` rows they cannot silence from their own setting; the committed mode is then the wrong one and is what to change.
- **Informational.** The rulesets are read and each row prints what it found, but as `ok` with a detail such as `<finding> (not judged: you are local, the repository's gate.mode is github)`. Nothing new fails for a local user. It needs a second wording for every row's failure text, more tests, and a broken ruleset then does not change the exit status.

**Answer:**
Judged, following the committed gate.mode alone (absent counts as github). When committed gate.mode is github and the user setting is local, all seven ruleset rows are read and judged normally (and the (your user setting) suffix is removed), while the gate row continues to follow the effective mode. Updating doctor_gate_user_github_over_a_local_repository so committed local keeps the ruleset rows skipped (matching criterion 2 strictly) is fine.

### Q2 — #491 is open and not started. Does this plan go first, or wait for it?

**Why it matters:** the issue asks that this be planned together with, or sequenced after, #491, because both edit the same branch of `scripts/doctor.sh` (the `elif [[ $gate_mode == local ]]` skip and the fetch guard above it). #491 has no branch, no assignee and no dossier, so `inflight.sh` does not list it and there is no footprint to compare; the overlap is known only from the two issue texts. Whichever lands second has to rebase onto the other's version of that branch.
**Options:**
- **This one first; #491 sequences after it (recommended).** #495 changes *which mode* decides the skip (the committed one); #491 changes *which rows* the skip covers under a committed `local` (`ruleset-claims` leaves it). This plan would introduce one variable for the committed mode and leave the skip branch itself in one piece, so #491 then edits a branch that already reads the right mode. I would note on #491 that it starts from #495's merge.
- **Wait: stop here until #491 is merged.** Safe, but #491 also carries the unreproduced `plugin-pin` gap, so its plan may take longer than this one.
- **Fold #491's `ruleset-claims` change into this plan.** One edit to the branch, but it widens this issue past its own "Out of scope" line, and #491 would have to be re-cut to its `plugin-pin` half.

**Answer:**
This one (#495) goes first; #491 sequences after its merge. Leave a note on #491 that it starts from #495's merge.

### Q3 — Which pages does this plan correct: the two the issue names, or every page the change makes wrong?

**Why it matters:** the acceptance criteria name `docs/gate.md` (line 51) and `docs/configuration.md` (the `gate.mode` row). Four more places say the same thing and become wrong the moment the skip follows the committed mode: `docs/troubleshooting.md` (**gate.**: "nothing reads the rulesets and the base branch has no server-side protection", and the `(your user setting)` suffix), `docs/setting-up.md` (line 81: "With the effective gate mode `local` (your own setting, else `gate.mode`) the seven `ruleset` rows read `not checked`"), `docs/skills.md` (the `gate` paragraph: "under an effective `local` the seven `ruleset` rows say `not checked`") and `docs/release-checklist.md` (step 5: "With the effective gate mode `local`, which this repository sets"), plus the header comment of `scripts/doctor.sh`. The issue puts #494 (wording leftovers from #489) out of scope, and I have not read #494's list, so some of these sentences may already be claimed there.
**Options:**
- **Every page the change makes wrong (recommended).** One documentation task per page, each limited to the sentences about the ruleset rows and the mode that decides them; `changelog.d/495.md` too. A page left saying "effective mode" after this merges would be wrong because of this change, which is this plan's to fix; I would check #494's text first and leave out any sentence it already owns, naming it in the plan.
- **Only the two the issue names.** Smallest diff, but four pages then contradict `doctor` until #494 or a new issue catches up, and I would file that issue with `/codeo:issue`.

**Answer:**
Correct every page this change makes wrong (docs/gate.md, docs/configuration.md, docs/troubleshooting.md, docs/setting-up.md, docs/skills.md, docs/release-checklist.md, and the header comment of scripts/doctor.sh), plus changelog.d/495.md, leaving out any sentence #494 already owns and naming it in the plan. Note the non-overlapping sections in docs/troubleshooting.md (#342) and docs/release-checklist.md (#392) during the overlap check.

### Q4 — #342 also changes `docs/troubleshooting.md`. Proceed alongside it?

**Why it matters:** #342 (`feat/342-run-agy-throwaway-second-os`, assignee kbajpai, at `qc`, waiting on `/codeo:implement` after a send-back) changes `docs/troubleshooting.md` at lines 12, 260 and 286 (the group count, a sentence about the home sync, and a new `codeo: agy boundary not set up` entry). This plan edits one sentence in the `**gate.**` entry at line 436. The hunks do not touch, so the two merge in either order, but whichever merges second rebases the file. #494's text also names the `**gate.**` entry (the `invalid JSON` and `expected an object` messages); that is a different sentence of the same paragraph.
**Options:** proceed and coordinate · sequence after #342 · re-scope.

**Answer:**
Proceed and coordinate. Taken from the engineer's Q3 answer ("Note the non-overlapping sections in docs/troubleshooting.md (#342) … during the overlap check"); recorded as `beside #342` in the footprint.

### Q5 — #392 also changes `docs/release-checklist.md`. Proceed alongside it?

**Why it matters:** #392 (`feat/392-pin-verify-toolchain-downloads-c`, assignee kbajpai, at `implement`, waiting on `/codeo:qc`) changes `docs/release-checklist.md` around lines 103-105 (the pins `refresh` step). This plan edits the paragraph of step 5 at line 78 that says what `doctor` reads under `local`. The hunks are 25 lines apart and do not touch.
**Options:** proceed and coordinate · sequence after #392 · re-scope.

**Answer:**
Proceed and coordinate. Taken from the engineer's Q3 answer ("… and docs/release-checklist.md (#392) during the overlap check"); recorded as `beside #392` in the footprint.

### Q6 — `overlap.sh` reports `glob:docs/troubleshooting.md` with #342. Proceed alongside it?

**Why it matters:** the same overlap as Q4, in the form the script prints it: #342 (`feat/342-run-agy-throwaway-second-os`, assignee kbajpai, step `qc`) and this plan both change `docs/troubleshooting.md`, in hunks that do not touch.
**Options:** proceed and coordinate · sequence after #342 · re-scope.

**Answer:**
Proceed and coordinate, as Q4 (the engineer's Q3 answer).

### Q7 — `overlap.sh` reports `glob:docs/release-checklist.md` with #392. Proceed alongside it?

**Why it matters:** the same overlap as Q5, in the form the script prints it: #392 (`feat/392-pin-verify-toolchain-downloads-c`, assignee kbajpai, step `implement`) and this plan both change `docs/release-checklist.md`, in hunks 25 lines apart.
**Options:** proceed and coordinate · sequence after #392 · re-scope.

**Answer:**
Proceed and coordinate, as Q5 (the engineer's Q3 answer).

## Notes

Read for this plan: `scripts/doctor.sh` (the effective-mode read at 198-205, the fetch guard at 220-223, the skip at 670-674, the `gate` row at 904), `tests/doctor-3.test.sh` (`doctor_gate_user_local_over_a_github_repository`, which today asserts the skip and no ruleset read; `doctor_gate_user_github_over_a_local_repository`; `doctor_gate_user_file_invalid_is_a_gate_fail`, which already covers the third acceptance criterion's fallback), `.codeo/done/489/plan.md` Q4, and #491's text.

Calls I am making unless told otherwise:
- A committed `gate.mode` that is absent counts as `github` (the documented default), so a user `local` over no committed mode gets judged rows.
- `doctor_gate_user_github_over_a_local_repository` shows today's other half: a user `github` over a committed `local` reads the rulesets. Under Q1's first option the committed `local` decides and those rows become `not checked`, which is the issue's second acceptance criterion read strictly ("with the committed `gate.mode` `local`, the six rows are unchanged"). That test changes with it; say so under Q1 if you want a user `github` to keep reading them.
- One pull request; no reference document, a plan under `docs/plans/`.

Other workflows in flight (#342, #362, #392) touch none of `scripts/doctor.sh`, `tests/doctor*.test.sh`, `docs/gate.md`, `docs/configuration.md`, `docs/setting-up.md` or `docs/skills.md`. #342 changes `docs/troubleshooting.md` and #392 changes `docs/release-checklist.md`; if Q3 brings those pages in, each becomes an overlap question when the footprint is drafted. The project has no invariants document, no shared environment and no wiki module, and `skills/doctor/SKILL.md` does not mention the skipped rows, so no `skill:` lease is expected.

### Footprint

```
files:      scripts/doctor.sh, tests/doctor-3.test.sh, docs/gate.md, docs/configuration.md, docs/troubleshooting.md, docs/setting-up.md, docs/skills.md, docs/release-checklist.md, changelog.d/495.md, docs/plans/2026-12-19-doctor-ruleset-rows-follow-committed-gate-mode-495.md
wiki:       none
exclusive:  none
sequenced:  beside #342 — docs/troubleshooting.md (Q4, Q6); beside #392 — docs/release-checklist.md (Q5, Q7); beside #491 — the skip branch of scripts/doctor.sh; #491 starts from #495's merge (Q2)
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-19 — Q1-Q3 raised · cost: codeo 1.4.0 · 1m · fable-5-2 92k in + 586k cached / 7k out · time: model 1m05s · tools 0m12s · network 0m01s · engineer 0m00s · idle 0m00s · wall 1m18s · on linux-x86_64
- 2026-12-19 — Q1-Q3 answered, Q4-Q5 recorded from Q3, draft at the review gate · cost: codeo 1.4.0 · 7m · fable-5-2 96k in + 698k cached / 7k out · sonnet-5-5 142k in + 813k cached / 25k out · time: model 3m59s · tools 0m14s · network 0m10s · engineer 2m17s · idle 0m00s · wall 6m40s · on linux-x86_64

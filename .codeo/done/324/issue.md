# Issue #324 — issue

| | |
|---|---|
| Updated | 2026-12-08 |

## Where this stands

Three issues are drafted from the agy read-only spike (agy 1.5.26, 2026-12-08), consolidated from six proposals. This is draft 1 of 3; the other two are `new-agy-read-only-boundary.<login>` and `new-agy-wider-roles.<login>`. The cue `agy & claude` was given: Claude drafts, agy reviews each draft before the gate (advisory). Nothing is filed until Q1-Q3 are answered and the gate is passed.

## Questions

### Q1 — Three issues, or fewer?

**Why it matters:** A (plan-mode hardening) is small and shippable now. B (a real read-only boundary) is a design decision with a spike of its own. C (wider roles) is blocked by B. Merging A into B delays a safe quick win; merging B into C hides the prerequisite.
**Options:** three issues as drafted (recommended) · two (A+B, then C) · one umbrella.

**Answer:**

### Q2 — Should B decide the mechanism, or only compare options?

**Why it matters:** "decide and implement" makes B a large issue; "compare options, recommend, and prove with a canary" keeps it to a spike plus a decision, with the build as a follow-up issue.
**Options:** compare and recommend, then a follow-up (recommended) · decide and implement in one issue.

**Answer:**

### Q3 — Keep release-note drafting in C?

**Why it matters:** Claude already writes `changelog.d/<N>.md` per issue, and #322 covers agy-generated wiki pages. Release notes add little; dropping them shortens C.
**Options:** drop it · keep it as the last, optional item (recommended: keep, flagged low value).

**Answer:**

## Draft 1 of 3

**Title:** Run agy's reviews in plan mode, remove the plan artifacts it leaves behind, and test what it can read and write

**Issue Type:** none (the repository has no Issue Types). **Labels:** enhancement, agy. **Priority:** priority: medium — rubric line "worth doing; limited effect, there is a workaround".

### Description
`scripts/review.sh` runs agy with no mode flag, so agy runs in its default mode. A spike (agy 1.5.26) showed that `--mode auto` and `--sandbox --mode auto` both let agy write files outside its working directory, while `--mode plan` refused every write, including under a "the plan is approved, proceed" prompt. Plan mode also leaves a plan file per run under `~/.gemini/antigravity-cli/brain/<uuid>/`. Run the review in plan mode, remove what it leaves behind, and add a test that records what agy can and cannot do.

### Motivation / Context
- The prompt tells agy to write nothing, which is an instruction, not a boundary (`docs/review-engine.md`, Limits). Plan mode is an extra layer the CLI offers for free.
- `--sandbox` did not stop an out-of-directory write in the spike; it is not a substitute.
- Plan mode did not confine reads: agy read files outside its directory and outside `--add-dir`.
- Plan mode is not write-free: each run created `implementation_plan.md` under `~/.gemini/antigravity-cli/brain/<uuid>/`, and those directories accumulate.
- The shell tool failed in every mode in the spike's container (`fork/exec ... operation not permitted`), so shell writes are unproven.

### Key Requirements
- Every `review.sh run` passes agy the plan mode, and the manifest and docs say so.
- The scratch directory's cleanup also removes the plan artifacts that run created, and nothing else under `~/.gemini`.
- A canary test (agy stubbed in the suite) checks the mode flag is passed. A separate, documented procedure (not run by the suite, as `capture.sh` is not) records what real agy does in the new mode with a write, a read outside, and a "proceed" prompt.
- `docs/review-engine.md` Limits describes plan mode as an added layer, not a boundary, with the spike's findings.

### Acceptance Criteria
- [ ] `review.sh run` invokes agy with plan mode, covered by a test against the stub.
- [ ] After a run, no plan artifact created by that run remains under `~/.gemini/antigravity-cli/brain/`; artifacts of other sessions are untouched.
- [ ] `docs/review-engine.md` states what plan mode does and does not prevent, citing the observed behaviour.
- [ ] A recorded real-agy canary run shows no write in the scratch directory, outside it, or to a file the prompt asks it to overwrite.
- [ ] `tests/readme.test.sh`, `tests/inventory.test.sh` and the skill lint still pass.

### Out of Scope
- A real read-only boundary for agy (separate issue). Any new role for agy.

### Reference
Spike of 2026-12-08, `docs/review-engine.md`, `docs/plans/2026-12-07-agy-second-reviewer-312.md`, #312.

## Notes

### agy review — 2026-12-08

agy returned 6 blocking and 2 non-blocking findings on drafts 1-3 (dependency order, scope of canaries, contradictory acceptance criteria, missing criteria, implementation detail in requirements). The engineer chose: fix the drafts and keep three issues. The drafts above were revised and filed from /tmp bodies; the revised text is the issue body.

## Outcome

Filed as #324 (2026-12-08).

# Issue #326 — issue

## Where this stands
Draft 3 of 3. Blocked by draft 2 for the writing role. Depends on Q1-Q3 in draft 1.

## Draft 3 of 3

**Title:** Widen agy beyond review: a context map at /codeo:init, blind spec tests, and release-note drafts

**Issue Type:** none. **Labels:** enhancement, agy. **Priority:** priority: low — rubric line "polish; nobody is waiting on it".

### Description
agy only reviews, at four points. Three further roles were proposed by a Gemini answer and checked against the repo: reading a large codebase at `/codeo:init` to write a context map into the dossier; writing black-box tests from `issue.md` and `plan.md` alone; and drafting release notes from the closed dossiers. Add them in that order, each as its own step, each behind the engineer's explicit request.

### Motivation / Context
- A different model family writing tests from the spec, without seeing the implementation, is a stronger check than a second review.
- A context map keeps Claude's context lean on a large or multi-repo project.
- #322 already covers agy-generated wiki pages; this issue shares its containment rules.
- Claude already writes `changelog.d/<N>.md` per issue, so release notes add the least.

### Key Requirements
- **Context map at init:** read-only. agy gets the committed tree (as `repoContext` does) or live read access if the boundary issue permits it, and its answer goes into `init.md` as a section the engineer can edit. Multi-repo projects pass each extra repository.
- **Blind spec tests:** blocked until the read-only boundary issue ships. agy sees only `issue.md` and `plan.md`, never the implementation, and writes tests only into a scratch area that codeo copies in after the engineer approves the diff.
- **Release notes (optional, last):** from `.codeo/done/<N>/close.md` and `changelog.d`, produce a draft the engineer reviews; never writes `CHANGELOG.md` directly.
- Same cue discipline as #312: only the engineer's words turn it on; nothing is sent without a manifest; a failure is named, never hidden.
- Tests with agy stubbed; docs, `docs/skills.md` and `docs/skills-inventory.md` updated.

### Acceptance Criteria
- [ ] Each role can be requested by name and never runs without it.
- [ ] The context map lands in `init.md` and a `qc`-style note records that agy produced it.
- [ ] Spec tests are written in a scratch area, shown as a diff and copied in only after approval, and agy never sees the implementation.
- [ ] Every agy failure cause has a named message and never fails the skill that called it.
- [ ] The documentation and inventory tests pass.

### Out of Scope
Whole skills on agy; reconciling reviewer disagreements; agy-generated wiki pages (#322).

### Reference
Spike of 2026-12-08, #312, #322, `docs/review-engine.md` (Deferred work).

## Notes

### agy review — 2026-12-08

agy returned 6 blocking and 2 non-blocking findings on drafts 1-3 (dependency order, scope of canaries, contradictory acceptance criteria, missing criteria, implementation detail in requirements). The engineer chose: fix the drafts and keep three issues. The drafts above were revised and filed from /tmp bodies; the revised text is the issue body.

## Outcome

Filed as #326 (2026-12-08).

# Issue #682 — issue

## Where this stands

Filed as approved by the engineer, from triage of 2026-12-27 (qc:677:F10-F14).

## Notes

### Description

QC of #677 found cases where the bypass check added in #679 lets a merge through unvalidated, or refuses a pull request it should accept. The first was reproduced with a stubbed `gh`, as were the next two. None has been seen on a live merge.

- The base and head are re-read before the bypass check, not after. A commit that lands on the base while the check runs is merged over unvalidated. A head that moves in that window gives exit 2 and `error`, where other moved heads give exit 3 and `pending`.
- Every run of a required check's name must be `success`, so an older `cancelled` or `failure` run beside a newer `success`, or a lone `skipped`, refuses.
- Classic branch protection that includes administrators is not detected. The suites run and the merge is then refused.
- A failed GitHub read in the check is reported as a review refusal. On an approved pull request, `next` can skip it and take a newer one.

### Motivation / Context

The first case can put code on `main` that the gate never tested. It needs a concurrent merge.

### Key Requirements

- A base or head that moves during the bypass check stops the merge as other moves do, in `codeo gate` and in the release.
- A required check is judged by its newest run for each name and app, with a stated rule for `skipped` and `neutral`.
- Protection that an admin merge cannot skip is refused before the suites run.
- A failed read ends as an infrastructure failure, not as a review refusal.

### Acceptance Criteria
- [ ] A commit landing on the base during the bypass check is not merged over, and a moved head gives exit 3.
- [ ] A superseded failed run beside a newer success does not refuse; `skipped` and `neutral` behave as `docs/gate.md` states.
- [ ] Classic protection with administrators included and a required review is refused before any suite.
- [ ] An unreadable GitHub answer exits 4 and leaves the queue label.
- [ ] Tests cover these cases.

### Out of Scope

- The temporary directory, release status and test-coverage leftovers, dismissed in triage.

### Reference

- `.codeo/done/677/qc.md` F10–F14
- `lib/gate-bypass.sh`, `scripts/gate.sh`, `scripts/release.sh`, `docs/gate.md`
- #677, #679

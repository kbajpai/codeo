# Issue #452 — issue

## Questions

### Q1 — What is in and out of scope?

**What:** triage run 2026-12-16 Q2 passed the #402 findings (F4-F6, G3-G5, H2-H5, J1-J4), the `close.md` launcher guard and two Copilot threads on PR #449.

**Answer:** One issue, launcher guard first. Drop J3 and the relative-URL half of F4, both fixed in `9c30fbf` (`install.sh:387`, `install.sh:442`, checked on `origin/main`). Bug, priority medium.

## Outcome

Filed as #452 (`bug`, `priority: medium`), approved at the review gate on 2026-12-16.

## Log

2026-12-16 — drafted, approved and filed as #452

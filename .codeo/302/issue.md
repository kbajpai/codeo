# Issue #302 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 |
| Branch | none |
| Updated | 2026-12-07 |

## Where this stands

Follow-up to #301, where the engineer asked for a "How to start this issue" section listing every start path, for new developers. For every future issue the /codeo:issue skill must add it. No duplicate found. Draft awaits the review gate.

## Questions

### Q1 — Should the section be a follow-up issue rather than part of #301?

**Why it matters:** #301 is docs-only; this changes a skill.

**Answer:**
Yes, draft it separately (engineer: "Yes" to drafting the second issue).

## Notes

- /codeo:issue has one extension point (`issue/role-guard`, lib/extension-points.tsv:1); `plan/plan-shape` is precedent for a text-supplying point.
- Start paths come from docs/quickstart.md and docs/first-workflow.md (see #301's section).
- Open for /codeo:plan: built-in default text vs project-supplied via overlay.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-07 — drafted, awaiting review gate

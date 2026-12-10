# Issue (draft) — issue

## Where this stands
Draft 1, at the review gate. Q1-Q3 answered in the conversation and recorded below.

## Questions

### Q1 — Throwaway user per run, or a dedicated persistent user?

**Why it matters:** the source draft allowed either, but its cleanup criterion removes the user on every exit, which only fits a throwaway user.
**Options:** throwaway per run · dedicated, persistent · leave to /codeo:plan.

**Answer:**
Throwaway per run.

### Q2 — Should the existing agy reviews switch to the live checkout when the boundary is available?

**Why it matters:** yes adds a requirement and a criterion for /codeo:qc, plan, issue and triage; no keeps this issue to the mechanism.
**Options:** no, mechanism only · yes, switch reviews too.

**Answer:**
No, mechanism only; the reviews stay copy-only and adopting the boundary is #326's or a later issue's.

### Q3 — Keep "linked from #325 and #326" as an acceptance criterion?

**Why it matters:** naming both under Reference makes GitHub cross-link them; a criterion would need someone to edit those issues.
**Options:** reference only · keep the criterion.

**Answer:**
Reference only.

## Draft 1

**Title:** Run agy as a throwaway second OS user so it can read the live checkout and write only to a scratch directory

**Issue Type:** none (user-owned repository). **Labels:** enhancement, agy. **Priority:** priority: medium — rubric line "worth doing; there is a workaround": agy stays copy-only until this lands, and #326, which needs it, has not started.

Body: see `body.md` in this directory.

## Notes

Source: the "Follow-up issue (draft)" section of `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` on `feat/325-decide-prove-real-read-only` (8cc799a).

## Outcome

_Pending — written at filing._

## Log

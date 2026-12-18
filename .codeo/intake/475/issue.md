# Issue #475 — issue

| | |
|---|---|
| Draft | `new-456-token-private-repo-leftovers.kbajpai` |
| Updated | 2026-12-18 |

## Where this stands

Called by `/codeo:triage` (run 2026-12-18, Q1, with the `plugin-pin` doc note folded in from Q6). The engineer chose one leftovers issue with the security and token findings and R5-1 first. No duplicate exists: searches for `GH_TOKEN` container, private repository token, `CODEO_NO_GH_AUTH`, `GIT_CONFIG_COUNT`, `proof_fetch` and `plugin-pin` private found only #456 and #467 (closed) and unrelated issues. A light check on `main` confirmed R2-3 (`proof_fetch` passes `GH_TOKEN` to `docker exec`), R5-1 (`scripts/codeo-init.sh:51,55` use plain `git ls-remote` and `git clone`), R5-2 (no mention in the three help pages) and R2-7 (no git floor named in the docs). R2-7, R3-4, R3-6, R3-7, R4-6, R5-3, R5-4 and branch-mode-5xx were taken from QC's wording and are left for `/codeo:plan` to re-check, as the draft says. The draft is at the review gate.

## Questions

None. The engineer's answer in the triage run fixed the scope, the order and the inclusions.

## Notes

- Excluded on purpose: R5-5 and F9 (doc precision, footprint gap), which the engineer did not ask for.
- Fix directions (QC's "container credentials first plus scoped config" for R2-3) are `/codeo:plan`'s; the draft states requirements only.

## Draft

**Title:** Close the token-handling, private-repository and help leftovers from #456

**Issue Type:** none (the repository has no Issue Types)

**Labels:** `bug`, `documentation`

**Priority:** `priority: medium`, by the rubric's `medium` line: worth doing, with a workaround (`CODEO_NO_GH_AUTH=1`, a git credential helper) and limited effect. The token-in-container findings have a security reading, but the token is already the user's own and reaches only their own container; none breaks a release.

**Body:** `/tmp/claude-1000/s/635329261056/scratchpad/i-456/body-with-section.md` (Description, Motivation / Context with the findings grouped token handling, the private-repository route, the rest; Key Requirements; seven Acceptance Criteria; Out of Scope; Reference; the start section).

## Outcome

Filed as #475 (https://github.com/kbajpai/codeo/issues/475) with labels `bug`, `documentation`, `priority: medium`, approved by the engineer at the review gate.

## Log

- 2026-12-18 — drafted from /codeo:triage Q1; at the review gate.
- 2026-12-18 — approved and filed as #475.

# Issue #325 — issue

## Where this stands
Draft 2 of 3. Depends on Q1-Q3 in `new-agy-plan-mode-hardening.<login>`.

## Draft 2 of 3

**Title:** Decide and prove a real read-only boundary for agy, so it can read the live checkout and, later, write only to a scratch area

**Issue Type:** none. **Labels:** enhancement, agy. **Priority:** priority: medium — rubric line "worth doing; a workaround exists (agy only reviews copies)"; it blocks the wider roles.

### Description
agy is not read-only and codeo's hooks do not enforce under it. Plan mode (see the hardening issue) is a model-level mode, not a verified boundary, and `--sandbox` did not confine writes in a spike. Find an enforcement that holds, prove it with canary tests, and record which agy roles it permits.

### Motivation / Context
- Two wanted roles need more than a copy of the diff: live read access to the checkout, and writing generated tests.
- `docs/review-engine.md` already defers "whole skills on agy" until a hook adapter, then a launch command, then a rule for who writes.
- The spike found agy reads anywhere the user can and writes anywhere in `--mode auto`, with or without `--sandbox`.

### Key Requirements
- Compare at least these mechanisms and recommend one: agy in a container with a read-only bind mount; agy under a separate OS user with read-only permissions; agy with a hook adapter if it offers one; the CLI's own sandbox, if a documented configuration makes it real.
- For the chosen mechanism, a canary test shows a write attempt fails in the checkout, in `$HOME` and in the scratch directory, a read of a secret outside the allowed paths fails, and network egress is what the project says it is.
- Test shell writes, which the spike could not.
- Say what each role in the wider-roles issue needs from the boundary.
- Name what the mechanism costs: container image size, the sign-in's location (credentials today live in `~/.gemini`, not on a volume), and a hosted web session, where a container may not be possible.

### Acceptance Criteria
- [ ] A findings note under `docs/plans/` compares the mechanisms with canary results for each.
- [ ] It recommends one mechanism, or states that none holds and agy stays copy-only.
- [ ] If one holds, a follow-up issue to build it is filed, or the issue says why it was built here.
- [ ] `docs/review-engine.md` Limits is updated to match.

### Out of Scope
Running whole skills on agy. Building the new roles. Changing `hooks/subagent-model.sh`.

### Open question (nobody can answer yet)
Whether any boundary short of a container or a separate user exists for agy 1.5.x; the CLI's documentation has to be checked.

### Reference
Spike of 2026-12-08, `docs/review-engine.md` (Limits, Deferred work), #312.

## Notes

### agy review — 2026-12-08

agy returned 6 blocking and 2 non-blocking findings on drafts 1-3 (dependency order, scope of canaries, contradictory acceptance criteria, missing criteria, implementation detail in requirements). The engineer chose: fix the drafts and keep three issues. The drafts above were revised and filed from /tmp bodies; the revised text is the issue body.

## Outcome

Filed as #325 (2026-12-08).

# Issue draft — CI actions target the deprecated Node.js 20 runtime

## Problem statement

Every CI run prints a warning annotation, `Node.js 20 is deprecated. The following actions target Node.js 20 but are being forced to run on Node.js 24: actions/checkout@v4`. The engineer saw it on PR #245 while the merge was blocked. `.github/workflows/ci.yml` pins `actions/checkout@v4` twice, at line 21 (job `tests`) and at line 30 (job `qc-verdict`). The runner forces Node 24 today, so the jobs still pass. Once GitHub drops the forced fallback, an action that targets Node 20 may stop running.

## Investigation (Phase 1)

- Check run 141508830800 (`qc-verdict`, run 46314681443, head `9811a24`) has one annotation, at level `warning`, with the message quoted above. The job's conclusion is `success`.
- PR #245 showed `mergeStateStatus: BLOCKED` because the required `tests` check was still `IN_PROGRESS`. The earlier run 46314656800 (head `97a6b53`) was `cancelled` by the workflow's `concurrency` group when the new push arrived. Run 46314681443 then completed with both `tests` and `qc-verdict` at `success`.
- So the warning did not block the merge. The block was the required check still running.
- There are no other `uses:` lines in the repository, and no shipped workflow templates.
- Searching the issues for "Node.js 20" and "actions/checkout" found no duplicate.

## Questions

### Q1 — File it, given the warning does not block the merge?
The merge on #245 was blocked by the `tests` check still running, not by this warning, and both checks have now passed. Should this still become an issue: clearing the deprecation before GitHub removes Node 20?
**Options:** file it · don't file (nothing to do)
**Answer:**

### Q2 — Scope: bump only, or also guard against it coming back?
**Options:** (a) only move `ci.yml`'s actions to a release that targets Node 24 · (b) also add a test that fails when a workflow pins an action version known to target Node 20
**Answer:**

## Outcome

_Pending — written at the review gate._

## Log

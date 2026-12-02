# Issue #261 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/261 |
| Branch | `docs/261-make-readme-short-landing-page` |
| Updated | 2026-12-02 |

## Where this stands

Round 1. Plan committed. Q1 answered (proceed and coordinate), but the plan's own Task 0 requires #259 and #265 merged first, and neither is. Nothing is built. Waiting on the engineer to confirm building ahead of them, or on both merges.

## Questions

### Q1 — #259 changes `.devcontainer/README.md`, which this plan also edits

**Why it matters:** `overlap.sh` printed `259	.devcontainer/README.md`. #259 (branch `fix/259-doctor-s-containers-check-cannot`, assignee kbajpai, step implement, waiting on `/codeo:qc`) has already changed that file, and this plan's Task 8 retargets its README links. Its footprint does not list the file, so Q5-Q7 in `plan.md` did not cover it. Whichever merges second has to redo or merge the other's edits to that page.

**Options:** proceed and coordinate · sequence after #259 · re-scope.

**Answer:**
Proceed and coordinate (my pick, on the engineer's "Go with your picks"). The plan edits only link targets in `.devcontainer/README.md`, so a later merge with #259 is a small conflict; resolve it when whichever branch lands second syncs the base.

## Notes

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-02 — Q1 raised · cost: unavailable

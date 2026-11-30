# Issue — issue (draft: release v1.0.14 and pin codeo to it)

## Where this stands

Round 1. No open release issue exists (searched "release"; the last one, #234 for v1.0.13, is closed). Q1-Q3 open.

## Outcome

_Pending — written at the hand-off._

## Problem statement

The latest release is v1.0.13, and `.codeo/config.json` pins `plugin.ref` to it. Four changes have merged to `main` since then, each with a fragment under `changelog.d/`: #239 (low-priority QC leftovers, PR #248), #240 (medium-priority QC leftovers, PR #245), #246 (CI `actions/checkout` v7, PR #247) and #243 (`/codeo:meta` and `/codeo:doctor` as Markdown tables, PR #250). Users and this project's own containers get none of these until they are released. The issue asks for a release cut from `main` that follows `docs/release-checklist.md` steps 6-8: assemble the changelog with `tools/changelog.sh`, bump the version, test a clean clone, tag, and create a GitHub Release. Then this project's pin moves to the new tag in a second pull request, the same shape as #234.

## Questions

### Q1 — Version
**Why it matters:** it is written into `plugin.json`, the changelog heading and the tag. Every earlier release was a patch bump, including ones that added features. #243 adds a `--markdown` flag to `doctor.sh`.
**Options:** v1.0.14, a patch as before (my default) · v1.1.0, a minor bump for the new flag.

**Answer:**

### Q2 — What goes in
**Why it matters:** it sets the gate the release waits on.
**Options:** A. only what is merged now (#239, #240, #243, #246), released as soon as the issue is started (my default) · B. also wait for #249 (Python in this repo's dev container, in flight) · C. also wait for #200 (version skew, in flight and the larger of the two).

**Answer:**

### Q3 — Extra checks
**Why it matters:** #213, #224 and #182 added "check the README" to the release. #243 changed what `/codeo:doctor` and `/codeo:meta` print, and the README may show the old output.
**Options:** include a README check against what is released (my default) · no extra checks.

**Answer:**

## Log

- 2026-11-30 — Q1-Q3 raised · cost: unavailable

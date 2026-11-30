# Issue — issue (draft: release v1.0.14 and pin codeo to it)

## Where this stands

Round 1. No open release issue exists (searched "release"; the last one, #234 for v1.0.13, is closed). Q1-Q3 answered (defaults); draft awaiting approval at the review gate.

## Outcome

_Pending — written at the hand-off._

## Problem statement

The latest release is v1.0.13, and `.codeo/config.json` pins `plugin.ref` to it. Four changes have merged to `main` since then, each with a fragment under `changelog.d/`: #239 (low-priority QC leftovers, PR #248), #240 (medium-priority QC leftovers, PR #245), #246 (CI `actions/checkout` v7, PR #247) and #243 (`/codeo:meta` and `/codeo:doctor` as Markdown tables, PR #250). Users and this project's own containers get none of these until they are released. The issue asks for a release cut from `main` that follows `docs/release-checklist.md` steps 6-8: assemble the changelog with `tools/changelog.sh`, bump the version, test a clean clone, tag, and create a GitHub Release. Then this project's pin moves to the new tag in a second pull request, the same shape as #234.

## Questions

### Q1 — Version
**Why it matters:** it is written into `plugin.json`, the changelog heading and the tag. Every earlier release was a patch bump, including ones that added features. #243 adds a `--markdown` flag to `doctor.sh`.
**Options:** v1.0.14, a patch as before (my default) · v1.1.0, a minor bump for the new flag.

**Answer:**
v1.0.14, a patch bump (default).

### Q2 — What goes in
**Why it matters:** it sets the gate the release waits on.
**Options:** A. only what is merged now (#239, #240, #243, #246), released as soon as the issue is started (my default) · B. also wait for #249 (Python in this repo's dev container, in flight) · C. also wait for #200 (version skew, in flight and the larger of the two).

**Answer:**
A — only what is merged now (#239, #240, #243, #246) (default).

### Q3 — Extra checks
**Why it matters:** #213, #224 and #182 added "check the README" to the release. #243 changed what `/codeo:doctor` and `/codeo:meta` print, and the README may show the old output.
**Options:** include a README check against what is released (my default) · no extra checks.

**Answer:**
Include a README check (default).

## Log

- 2026-11-30 — Q1-Q3 raised · cost: unavailable

## Draft

**Title:** Release v1.0.14 from main, check the README, and pin codeo to it
**Issue Type:** none (user-owned repository has no Issue Types)
**Labels:** `enhancement`
**Priority:** `priority: medium` (rubric: worth doing; four merged changes are unreleased, but nobody is blocked)

### Description

Cut release v1.0.14 from `main`: a version bump and changelog pull request, a clean-clone test of the merged commit, the `v1.0.14` tag, and a GitHub Release for it. Check the README against what is released. Then move this project's own codeo pin to the new tag so its sessions and dev containers run it.

### Motivation / Context

The latest release is v1.0.13, pinned in `.codeo/config.json` (`plugin.ref`). Four changes have merged since, each with a fragment under `changelog.d/`: #239 (low-priority QC leftovers), #240 (medium-priority QC leftovers), #246 (CI `actions/checkout` on Node 24) and #243 (`/codeo:meta` and `/codeo:doctor` as Markdown tables, with a new `doctor.sh --markdown` flag). Users and this project's containers get none of them until they are released. #243 changed what `/codeo:doctor` and `/codeo:meta` print, which the README may still show the old way.

### Key Requirements

- The release contains what is merged to `main` when the issue is started: #239, #240, #243 and #246. The list is fixed: an issue merged later ships in a later version, and #249 and #200, which are in flight, are not waited for.
- Follow `docs/release-checklist.md` steps 6-8. Tagging is the engineer's own action; an agent does not push the tag.
- The version is v1.0.14, a patch bump as for earlier releases.
- The changelog is assembled from the fragments with `tools/changelog.sh`, and the new section's `Config schema`, `Shared state` and `Safe to bump mid-workflow` lines stay accurate for everything merged since v1.0.13.
- The release PR sets `version` in `.claude-plugin/plugin.json` only.
- The README is checked against what the release does, in particular the `/codeo:doctor` and `/codeo:meta` output, and corrected where it differs.
- The merged commit the tag names is tested from a clean clone.
- A GitHub Release exists for the tag.
- Pinning this project to the new tag is a second pull request, because the tag must exist first.

### Acceptance Criteria

- [ ] `.claude-plugin/plugin.json` says `1.0.14` and `CHANGELOG.md` has a `## v1.0.14 — <date>` section built from the fragments, with the fragments removed, merged to `main` through a pull request.
- [ ] The README matches what `/codeo:doctor` and `/codeo:meta` print in v1.0.14.
- [ ] `bash tests/run.sh` run in a clean clone of the merged commit ends `all cases passed`.
- [ ] `git ls-remote --tags origin` lists `v1.0.14` pointing at that merged commit.
- [ ] `gh release view v1.0.14` shows a release for the tag.
- [ ] `.codeo/config.json` `plugin.ref` is `v1.0.14`, merged through its own pull request.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.0.14.

### Out of Scope

- Waiting for or including #249 and #200 or any other issue not merged when the release starts.
- Changing the release checklist or adding release automation.

### Reference

- `docs/release-checklist.md` (steps 6-8); `CHANGELOG.md`; `tools/changelog.sh`; `changelog.d/`.
- Merged since v1.0.13: #239 (PR #248), #240 (PR #245), #246 (PR #247), #243 (PR #250).
- Previous release issue: #234 (v1.0.13).

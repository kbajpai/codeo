# Issue #687 — issue

## Where this stands

Filed.

## Questions

### Q1 — Should the single release approval also cover merging the pin PR?

**Why it matters:** decides whether `codeo release` finishes unattended after its one prompt or asks again.
**Options:** one approval covers both (recommended) · ask a second time.

**Answer:**
One approval covers both (engineer approved the drafts and the recommendation).

## Notes

### Draft A — Pin plugin.sha for v1.12.1 so codeo installs from main (bug, priority: blocker)

Description: `main` pins `v1.12.1` with no `plugin.sha`, so `plugins.sh` refuses to install and `/codeo:doctor` fails `plugin-allow`.
Acceptance: `plugin.sha` on `main` is `033e0576eccba171e118d76bf3a1d88a147bfa6b`; `plugin-allow` passes; the tag is not moved.

### Draft B — Release should pin plugin.sha itself after publishing (enhancement, priority: medium)

Description: `tools/release.sh prepare` removes `plugin.sha`; `pin-sha` is a separate manual step that `scripts/release.sh` never runs. Recurred for v1.12.0 (#674) and v1.12.1.
Requirements: after publishing, the release opens the pin PR and does not report done until it is merged; if it cannot, it fails naming the command to finish; re-running resumes; the gate and branch rules are not bypassed.
Acceptance:
- [ ] After a successful release, `main` has `plugin.sha` equal to the tag's commit, with no manual step.
- [ ] A release whose pin did not merge exits non-zero and says how to finish.
- [ ] Re-running it completes the pin without republishing.
- [ ] `/codeo:doctor` passes `plugin-allow` on `main` after a release.
Out of scope: moving tags; changing the `plugin.sha` requirement.

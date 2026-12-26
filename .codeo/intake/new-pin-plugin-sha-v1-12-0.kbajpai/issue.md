# Issue draft — issue

## Where this stands

Drafted, waiting for the engineer's approval. No open questions: the request named the change and the commit.

## Notes

### Draft

Title: Pin plugin.sha for v1.12.0 so codeo installs from main
Labels: bug, priority: blocker (the base branch is broken for new containers until fixed). No Issue Type: none defined.

### Description

`main` pins codeo `v1.12.0` in `.codeo/config.json` with no `plugin.sha`. `/codeo:doctor` fails `plugin-allow` with "plugin.sha is required when plugin.ref is set", and `.devcontainer/scripts/plugins.sh`, which reads the pin from `origin/main`, refuses to install codeo from it.

Steps to reproduce: on `main` at `60f60e06` (release v1.12.0), run `/codeo:doctor`.
Expected: `plugin-allow` passes. Observed: it fails with the line above.

### Motivation / Context

A container that does not already have this pin installed cannot install codeo from `main`, including a new issue container. `tools/release.sh prepare` removes `plugin.sha` by design, and the follow-up `bash tools/release.sh pin-sha v1.12.0` has not landed.

### Key Requirements

- `plugin.sha` is `60f60e0634852b70813dbb52baceb39c6d046e33`, the commit the `v1.12.0` tag points to on `origin`.
- The `v1.12.0` tag is not moved.

### Acceptance Criteria
- [ ] `.codeo/config.json` on `main` has `plugin.sha` equal to `60f60e0634852b70813dbb52baceb39c6d046e33`.
- [ ] `/codeo:doctor` reports `plugin-allow` as passing.
- [ ] `.devcontainer/scripts/plugins.sh` installs codeo `v1.12.0` in a new container without a refusal line.

### Out of Scope

- Changing the release process so the follow-up pin cannot be forgotten.
- The other doctor failures (`gh` token scope, `ruleset-review`).

### Reference

- `docs/release-checklist.md` (the `pin-sha` follow-up), `tools/release.sh`, `.devcontainer/scripts/plugins.sh`
- Added as a requirement by #618

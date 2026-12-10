# Issue #344 — issue

### Q1. Consolidated from triage run 2026-12-10 — file as drafted?
Filed from `/codeo:triage` findings; the engineer approved all four drafts at the review gate (consolidated A-D).
**Answer:** approved, filed as #344: Pin and verify what the dev container image downloads

## Draft

### Description

The image build trusts several downloads without checking them: the base tag `ubuntu:26.04`, the `gh` apt key, and the Claude and Antigravity installer scripts. `docs/installing.md` ("What is downloaded and not verified") lists each one.

### Motivation / Context

An unpinned download in the image build is a supply-chain gap. A rebuild takes whatever those sources serve that day.

### Key Requirements

- Pin the base image by digest.
- Check the `gh` apt key against a recorded fingerprint.
- Pin the Claude and Antigravity installers by version and checksum.
- Add a refresh step run at every release so the pins do not age; the release checklist names it.

### Acceptance Criteria

- [ ] `.devcontainer/Dockerfile` has no mutable base tag and no unchecked key or installer.
- [ ] A build fails when a digest, fingerprint or checksum does not match.
- [ ] `docs/release-checklist.md` has the refresh step, and `docs/installing.md` lists only what is still unverified.

### Out of Scope

`codeo update`'s `SHA256SUMS` check, and the sandbox image, which is already pinned.

### Reference

`.codeo/done/290/implement.md` (the C9 follow-up promised in its plan), `docs/installing.md`

## Outcome
Filed as #344, board Backlog.

## Log
2026-12-10 — filed #344

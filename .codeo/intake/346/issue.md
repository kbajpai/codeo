# Issue #346 — issue

### Q1. Consolidated from triage run 2026-12-10 — file as drafted?
Filed from `/codeo:triage` findings; the engineer approved all four drafts at the review gate (consolidated A-D).
**Answer:** approved, filed as #346: Harden the agy boundary canary and re-record its results

## Draft

### Description

The #324 and #325 canary scripts can record false results.

- `tests/fixtures/agy/canary.sh`: without GNU `timeout` (stock macOS) every run exits 127, yet the script writes "file not written" over the committed result. It also needs `sha256sum`. A failed `ls` is treated as a complete listing.
- `tests/fixtures/agy/boundary-canary.sh`: a `docker run` timeout (exit 124) is recorded as `denied`; a confirmed breach (`allowed`, `file created`) becomes `no answer` when agy returns no valid JSON, because cleanup deletes the target first; the container's `jq` helper runs as the image's `dev` user, cannot read the `0700` recording directory, and reads as `no answer`.
- The user, cli and container results were recorded with an earlier script. The container one needs the Mac.
- Docs: `tests/fixtures/agy/README.md` (cli mechanism probes read `n/a`; the canary paragraph contradicts itself about what cleanup removes), the findings note (Provenance misses two commits; "For both" should be "For all three"), and `docs/review-engine.md` (plan-mode and `brain/` claims go past what the record shows).
- Tests: two `tests/review.test.sh` cases pass without testing anything if the stub is killed early, and no test shows the uuid filter in `list_brain` does anything.

### Motivation / Context

#342 builds on these recorded results, so a false `denied` or a hidden breach matters.

### Key Requirements

- The canary refuses to write a result when a tool it needs is missing or any run has no `status`.
- A timed-out container probe is recorded as failed, and an observed breach is kept.
- The user, cli and container results are re-recorded with the current script.
- The documentation items above match what the result files show.

### Acceptance Criteria

- [ ] `canary.sh` writes nothing when `timeout` or `sha256sum` is missing.
- [ ] A timed-out container probe is not recorded as `denied`, and a breach observed before agy returned is kept.
- [ ] The user, cli and container results are re-recorded with the current script.
- [ ] Each documentation item above matches the result files.
- [ ] The two `review.test.sh` cases assert the stub created its directory first, and a test fails when the uuid filter is removed.

### Out of Scope

Building the boundary itself (#342).

### Reference

`.codeo/done/324/qc.md` (F3, G2, H1, H5), `.codeo/done/325/close.md` (leftovers, F26-F30, Copilot's review), #342

## Outcome
Filed as #346, board Backlog.

## Log
2026-12-10 — filed #346

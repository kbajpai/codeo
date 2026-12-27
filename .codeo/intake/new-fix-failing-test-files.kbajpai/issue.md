# Issue (new) — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none (intake) |
| Updated | 2026-12-26 |

## Where this stands

Draft stored to be filed later. `bash tests/run.sh` fails in three files, and `bash tests/mac-check.sh`
fails in one of them. Seen while QC'ing #676 (PR #678); the same files fail with the same lines on the
base commit `a624fb84`, so #676 did not cause them. `codeo gate` runs the same suites, so they will
likely make it refuse merges, PR #678 included.

## Questions

### Q1 — One issue for all three files, or one each?

**Why it matters:** the causes look unrelated.
**Options:** (a) one issue (draft below) · (b) three issues · (c) no preference, you pick.

**Answer:**

## Notes

### Revised draft (2026-12-27)

Title: fix(tests): authz, manpage and worktree-pool test files fail in the dev container
Labels: bug, priority: medium

### Description

In the dev container on `main` at `2dcacd5b`, `bash tests/run.sh authz manpage worktree-pool` fails in all three files.

- `authz.test.sh`: `release_approvers_gate` expects `tools/release.sh --dry-run` as an `sde` to be denied; it exits 0. Cause not established.
- `manpage.test.sh`: `mandoc -T lint` reports STYLE lines longer than 80 bytes in both `codeo.1` files.
- `worktree-pool.test.sh`: `role.sh` returns `stray` where the test expects `issue:42`. Likely cause: it reads the container's marker files.

### Motivation / Context

`codeo gate` passed `tests` and `mac` for #679 on the gate host, so merging is not blocked. A full run in a dev container fails, which hides new failures from `/codeo:qc`. The `authz` case covers who may release.

### Key Requirements

- The three files pass in a dev container and stay passing on the gate host and the Mac.
- The `authz` case is established as either a release permission gap or a test that depends on its environment, and fixed accordingly.

### Acceptance Criteria
- [ ] `bash tests/run.sh` exits 0 in the dev container.
- [ ] `bash tests/mac-check.sh` exits 0 in the dev container.
- [ ] The issue or its pull request says what made the `authz` case fail.

### Out of Scope

- Failures on a remote Linux gate worker.

### Reference

- `tests/authz.test.sh`, `tests/manpage.test.sh`, `tests/worktree-pool.test.sh`
- #676, #677 (their QC saw the same failures), #679

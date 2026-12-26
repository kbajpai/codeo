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

### Draft title

fix(tests): authz, manpage and worktree-pool test files fail on main

### Draft body

### Description

`bash tests/run.sh` exits 1 with `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh`.
`bash tests/mac-check.sh` exits 1 with `failed: worktree-pool.test.sh` (run in the Linux dev
container, not on a Mac).

- `worktree-pool.test.sh`: `role.sh` sees the container marker files and reads the test's
  `codeo-alice-…-42` folder as `stray`.
- `manpage.test.sh`: `mandoc -T lint` reports STYLE lines longer than 80 bytes in the two `codeo.1` files.
- `authz.test.sh`: `tools/release.sh --dry-run` as an `sde` exits 0. Cause not established.

### Motivation / Context

`codeo gate` runs these suites, so a failing `main` blocks merging through the local gate.

### Acceptance Criteria

- [ ] `bash tests/run.sh` exits 0 in the dev container.
- [ ] `bash tests/mac-check.sh` exits 0 in the dev container.

### Out of Scope

- The solo-repository gate merge (#677).

### Reference

- QC dossier for #676: `.codeo/done/676/qc.md`, on PR #678.

## Outcome

_Pending — written at the hand-off._

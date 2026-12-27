# Issue #680 — qc

| | |
|---|---|
| Issue | [#680](https://github.com/kbajpai/codeo/issues/680) |
| Branch | `fix/680-fix-tests-authz-manpage-worktree` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 is clear. Next: `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2026-12-27

Graded base: d0e489a6c1dd12495d37bdd580aa56610f2577dc

Graded head: ce85d97e1d7d1f1620a3a57092603e1d00601ec5

**Overlap.** `bash scripts/overlap.sh --outside 680 --base origin/main` exited 0 with empty output (all changed files are covered by `plan.md` `### Footprint`). `origin/main` advanced to `31af8bd5f` (#681) with zero file overlap.

**Commands.**

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (all 22 template-managed files `ok`) |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 (0 warnings) |
| `bash scripts/dossier-check.sh .codeo/680` | exit 0 (0 FAIL findings) |
| `bash scripts/overlap.sh --outside 680 --base origin/main` | exit 0 (empty output) |
| `mandoc -T lint` on `.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo.1` (container with `mandoc`) | exit 0 (0 messages) |
| `bash tests/run.sh authz manpage worktree-pool` (container with `/.dockerenv` + `mandoc`) | exit 0 (`all cases passed`) |
| `CODEO_DOCKERENV=<existing-file> CODEO_CONTAINERENV=<existing-file> CODEO_SANDBOX_MARK=<existing-file> bash tests/authz.test.sh && ... bash tests/worktree-pool.test.sh` | exit 0 (`all cases passed`, `worktree-pool: 10 cases passed`) |
| `bash tests/run.sh` (all 178 suites, clean detached UTF-8 host env) | exit 0 (178/178 passed) |
| `bash tests/mac-check.sh` (all 31 suites, clean detached UTF-8 host env) | exit 0 (`mac-check: suites ok`) |
| `bash tests/run.sh env-docs git-env` | exit 0 (`all cases passed`) |

**Acceptance Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `bash tests/run.sh` exits 0 in the dev container | met | All three dev-container failures (`authz.test.sh`, `manpage.test.sh`, `worktree-pool.test.sh`) pass in containers with `/.dockerenv` and `mandoc` (`mandoc -T lint` silent; `authz` and `worktree-pool` isolate container markers even under caller `CODEO_DOCKERENV=<existing-file>`); full 178-file suite passes |
| `bash tests/mac-check.sh` exits 0 in the dev container | met | `worktree-pool.test.sh` (the sole `mac-check.sh` failure in a dev container) passes inside containers with `/.dockerenv`; all 31 `mac-check.sh` suites pass (`mac-check: suites ok`) |
| The issue or its pull request says what made the `authz` case fail | met | Root cause documented in `docs/plans/680-fix-dev-container-test-failures.md` and `.codeo/680/implement.md` `## Outcome` (environment-dependent test, not a release permission gap: `scripts/release.sh` took its read-only `in_container()` preview early-exit before Step 1 Preflight `authz.sh check release`) |

**Documentation & Invariants.**
- `templates/containers/.devcontainer/codeo.1` edited first; `tools/man-embed.sh` and `scripts/containers.sh --stamp && --force && --check` run and clean.
- No new `CODEO_*` environment variables introduced (`env-docs.test.sh` passes).
- Bash 3.2 / BSD portable; `tools/shellcheck.sh` clean with 0 warnings.
- `changelog.d/680.md` added.

**Findings.** None (Blocking findings: none).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — round 1: clear — verified containers, man-embed, shellcheck, mandoc lint, dossier-check, overlap, container/host targeted suites, full tests/run.sh, and tests/mac-check.sh · cost: unavailable · time: unavailable

# Issue #608 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/608 |
| Branch | `feat/608-add-codeo-release-skill-codeo` |
| Updated | 2026-12-26 |

## Where this stands

Round 2 QC clear. All suites (`containers.sh --check`, `tools/shellcheck.sh`, Linux `tests/run.sh` 167/167, macOS `studio.lan` `tests/mac-check.sh` 29/29) and Independent QC Reviewer Round 2 (`CLEAR`) passed. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-26

- Graded base: `b72b9ea7802563f5dda1a2bc66a450dd525aee36`
- Commit graded: `975d7b8`
- Reviewer: Independent QC Reviewer subagent (`56cb013d-d929-4d01-8105-2addec6bd40e`)
- Blocking findings (`B1`–`B7`):
  - `B1`: `extract_changelog_section` matched `## [X.Y.Z]` instead of `codeo`'s real `## vX.Y.Z` heading format, leaving release notes blank in PR body and summary.
  - `B2`: `--dry-run` (without an open PR) skipped validation when `CODEO_RELEASE_GATE_CMD` was unset.
  - `B3`: live `/codeo:release` could not run `scripts/release.sh` in non-TTY agent shells, `CODEO_RELEASE_CONFIRM=1` was advertised in `--help`, and Step 3 conflicted with `docs-06` and `git branch -D`.
  - `B4`: post-approval merge had no retry for `codeo/gate` status-check propagation lag, discarded `.sha`, and masked head-modified 409 as exit 1 instead of 3.
  - `B5`: `find_open_release_pr` did not filter by base branch / same repo, swallowed `gh api` errors, and skipped tag/version checks on resumed PRs.
  - `B6`: Release Summary omitted gate results, `gate.sh` output was hidden, and `gate.sh` exit 3 was masked as exit 1.
  - `B7`: Step 7 executed `$root/tools/release.sh` (potentially stale) instead of `$merged_sha`, and `git ls-remote` ignored errors.
- Non-blocking findings (`N1`–`N5`): unquoted `bash -c` + missing override warnings, missing 40-hex `verified_tree` check in Step 5, unused `STUB_MERGE_MOVE_MAIN` + `tests/gnu-free.test.sh` coverage, `--project` missing from `help_text release`, and `suggest_version` `feat:` anchoring / base-10 arithmetic.
- **Verdict: blocking — back to `/codeo:implement`.**

### Round 2

2026-12-26

- Graded base: `b72b9ea7802563f5dda1a2bc66a450dd525aee36`
- Commits graded: `0a4d2a2` (QC Round 1 fixes) and `4ff3d5b` (skill-count & env-allowlist test pins + Round 2 minor help polish)
- Suites verified:
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass
  - `bash tests/run.sh` (Linux) — pass (`162/167` on `0a4d2a2` + `7/7` re-run on `4ff3d5b` covering `review-docs`, `agy-host-mode`, `env-docs`, `completion`, `run`, `codeo-help`, `gate`; all `167/167` suites green)
  - `bash tests/mac-check.sh` on `studio.lan` (macOS arm64 Bash 3.2/5.3) — pass (`29/29`, `mac-check: suites ok`)
- Independent QC Review (Round 2): `CLEAR` — verified all `B1`–`B7` and `N1`–`N5` resolved with zero blocking findings and strong regression tests (`tests/release-runner.test.sh` 17 cases, `tests/release-skill.test.sh`, `tests/release.test.sh`, `tests/gnu-free.test.sh`).
- Acceptance criteria (7/7):
  - [x] `codeo release` runs end-to-end on host with live progress, no issue required, pins, prepare, PR, `codeo gate --no-merge`, single final interactive approval, status-lag-retried merge, `tools/release.sh publish --verified-tree` from `$merged_sha`, verification, and cleanup.
  - [x] Integrates `/codeo:docs` (`#607`) pre-prepare (docs/man before checksums) and post-publish (GitHub Wiki when `wiki.publish == true`, diff + explicit confirmation), with `--skip-docs`.
  - [x] Declining final approval, `--prepare-only`, or `--dry-run` leaves `main`, tags, GitHub Releases, and Wiki untouched; `--yes` rejected; non-TTY live publish refused; `--dry-run` executes real local validation.
  - [x] Re-running with an open `release/vX.Y.Z` PR resumes cleanly (scoped to same repo + base branch + valid semver + tag absent).
  - [x] Non-`codeo` repository fails cleanly with explanatory error and zero mutations.
  - [x] `skills/release/SKILL.md` replaces `.claude/skills/release/SKILL.md` for Claude + `agy`, restricted to `home` by `role.sh` + overlay, container preview prints host command without mutating.
  - [x] `containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh`, and `tests/run.sh` pass.
- Documentation pages changed under `docs/`: `docs/release-checklist.md`, `docs/skills.md`, `docs/skills-inventory.md`, `docs/home-checkout.md`, `docs/handoff.md`, `docs/extension-points.md`.
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — QC round 1: 7 blocking findings (B1–B7) and 5 non-blocking findings (N1–N5) from independent review; routed back to `/codeo:implement` · cost: unavailable · time: unavailable
- 2026-12-26 — QC round 2: clear (all B1–B7 and N1–N5 resolved, Independent QC Round 2 CLEAR, Linux 167/167, macOS 29/29, shellcheck & containers ok); forwarded to `/codeo:close` · cost: unavailable · time: unavailable

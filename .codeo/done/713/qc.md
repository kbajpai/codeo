# Issue #713 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/713 |
| Branch | `fix/713-fix-gate-git-fails-dubious` |
| Updated | 2026-12-29 |

## Where this stands

Round 1: clear. All five acceptance criteria are met; 0 blocking findings (both non-blocking review suggestions also addressed). Next is `/codeo:close`.

## Questions

None.

## Notes

None.

## Outcome

### Round 1 — 2026-12-29

Graded base: 2703e49065db824a671231ef76ef891c6e540307

Head graded: `101f31b8` (plus non-blocking polish commit for test `pwd -P` canonicalization and `docs/gate.md` precision). The branch already contained `origin/main`. No overlaps; `overlap.sh --outside 713` printed nothing.

#### Commands

- Build: every suite's `build` is `true`; exit 0.
- `bash tests/gate-suites.test.sh`: exit 0, `all cases passed` (after confirming TDD red exit 128 `fatal: detected dubious ownership` on unmodified `scripts/gate.sh`).
- `bash tests/gate-linux.test.sh`: exit 0, `all cases passed` (after confirming TDD red failure on unmodified `scripts/gate-linux.sh`).
- `bash tools/shellcheck.sh`: exit 0, no findings.
- `bash tests/links.test.sh` and `bash tests/changelog.test.sh`: exit 0, `all cases passed`.
- Real Docker E2E verification (`scripts/gate.sh run 7 --dry-run` against real Docker with `USER root` and `USER 1001` when host UID is `1000`): `USER=root rc=0 (0 leftovers)` and `USER=1001 rc=0 (0 leftovers)`.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| 1. Image running as root: container suite running `git status` passes | met | `scripts/gate.sh:2096-2098`, `scripts/gate-linux.sh:501-503`; real Docker E2E `USER=root rc=0` |
| 2. Gatekeeper UID differing from image user's: same suite passes | met | Real Docker E2E `USER=1001 rc=0` (host UID 1000) |
| 3. Gate leaves no checkout behind after either run | met | Real Docker E2E `0 leftovers` for both `USER=root` and `USER=1001`; `assert_no_leftovers` in `tests/gate-suites.test.sh` |
| 4. Test covers differing-owner case and fails on today's scripts | met | `tests/gate-suites.test.sh` (`t_container_suite_sets_safe_directory_for_differing_owner`) and `tests/gate-linux.test.sh`; both failed on unmodified scripts and pass after fix |
| 5. `docs/gate.md` describes behaviour including any case that still does not work | met | `docs/gate.md:361` documents `GIT_CONFIG_COUNT=1` / `safe.directory` and all remaining differing-UID limitations (`GIT_CONFIG_*` clearing, Git < 2.31, restrictive `umask`, writes inside mount, image `ENV GIT_CONFIG_COUNT`) |

#### Documentation

`docs/gate.md` accurately describes both `scripts/gate.sh` (`/workspaces/<repo>`) and `scripts/gate-linux.sh` (`/workspaces/<repo-slug>`) behavior and edge cases.

#### Review

Independent QC reviewer (`research` subagent) reviewed `2703e490..101f31b8` excluding `.codeo/` and `docs/plans/`: 0 blocking findings, 2 non-blocking suggestions (canonicalizing `$src` with `pwd -P` in test stubs and noting Git < 2.31, restrictive `umask`, and `/workspaces/<repo-slug>` in `docs/gate.md`), both applied and re-verified.

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — round 1: clear · cost: unavailable · time: unavailable

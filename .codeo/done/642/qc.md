# Issue #642 — qc

| | |
|---|---|
| Issue | [#642](https://github.com/kbajpai/codeo/issues/642) — init.test.sh fails when the caller environment selects the agy engine |
| Branch | `fix/642-init-test-sh-fails-when` |
| Updated | 2026-12-26 |

## Where this stands

QC Round 1 complete and clear. Forward to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-26

- Verified reproduction before fix: `CODEO_HOST_MODE=agy setsid --wait bash tests/init.test.sh </dev/null` failed on `an_unattended_run_adopts_another_project` with extra `fail superpowers` row from agy mode.
- Verified after fix across all four caller environments (clean detached env):
  - `bash tests/init.test.sh` -> `all cases passed`
  - `CODEO_HOST_MODE=agy bash tests/init.test.sh` -> `all cases passed`
  - `ANTIGRAVITY_AGENT=1 bash tests/init.test.sh` -> `all cases passed`
  - `ANTIGRAVITY_CONVERSATION_ID=abc bash tests/init.test.sh` -> `all cases passed`
- Verified guards & linters: `bash tools/shellcheck.sh` (0 warnings), `bash tests/git-env.test.sh`, `bash tests/env-docs.test.sh`, `bash tests/changelog.test.sh`, `bash scripts/dossier-check.sh .codeo/642` (0 FAILs), `bash scripts/overlap.sh --outside 642 --base origin/main` (0 files outside footprint).
- Confirmed Bash 3.2 / BSD portability (`compgen -e`, `unset`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — qc round 1: clear (forward to /codeo:close) · cost: unavailable · time: unavailable

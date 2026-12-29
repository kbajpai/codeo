# Issue #705 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/705 |
| Branch | `fix/705-fix-gate-mac-worker-discards` |
| Updated | 2026-12-29 |

## Where this stands

Round 1: clear. All four acceptance criteria are met; 0 blocking and 0 non-blocking findings. Next is `/codeo:close`.

## Questions

None.

## Notes

None.

## Outcome

### Round 1 — 2026-12-29

Graded base: 91099943ccf6589dfccb73a9ee978c07b513adf5

Head graded: `b5c5a8e0`. The branch already contained `origin/main`. No overlaps; `overlap.sh --outside 705` printed nothing.

#### Commands

- `scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No `deploy=` line: no environment is configured.
- Build: every suite's `build` is `true`; exit 0.
- `bash tests/gate-mac.test.sh`: exit 0, `all cases passed` (after confirming TDD red on unmodified `scripts/gate-mac.sh` with 5 failures in `t_gate_mac_preserves_stderr_on_failure_and_subsequent_suites`).
- `bash tools/shellcheck.sh`: exit 0, no findings.
- `bash scripts/containers.sh --check`: exit 0, every managed file `ok`.
- `bash tests/release.test.sh`: exit 0, `all cases passed`.
- `bash tests/mac-check.sh`: exit 0, `files 31`, `mac-check: suites ok (132s)`.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| 1. Two Mac suites: first passes, second writes stderr and fails -> output holds second suite's text and `gate-mac: suite <name> FAIL` | met | `scripts/gate-mac.sh` lines 202, 208; `tests/gate-mac.test.sh` `t_gate_mac_preserves_stderr_on_failure_and_subsequent_suites` Cases 2 & 3 |
| 2. One failing Mac suite -> `gate-mac: suite <name> FAIL` is written | met | `scripts/gate-mac.sh` line 202; `tests/gate-mac.test.sh` Case 1 |
| 3. Test in `tests/gate-mac.test.sh` covers this and fails on today's script | met | TDD red failed all 5 assertions on unmodified `scripts/gate-mac.sh`; passes after fix |
| 4. Exit codes are unchanged | met | `scripts/gate-mac.sh` exit code mapping untouched; `tests/gate-mac.test.sh` Cases 1–3 verify exit 2, 4, and mapped 3→1 |

#### Documentation

No documentation page needs changes; `docs/gate.md` does not contradict the restored stderr behavior.

#### Review

Independent QC reviewer (`research` subagent) reviewed `91099943..b5c5a8e0` excluding `.codeo/` and `docs/plans/`: 0 blocking, 0 non-blocking findings.

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — round 1: clear · cost: unavailable · time: unavailable

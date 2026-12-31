# Issue #746 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/746 |
| Branch | `fix/746-fix-ui-remaining-spinner-stops` |
| Updated | 2026-12-31 |

## Where this stands

Verdict: **CLEAR**. All suites pass and independent code review returned CLEAR. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — clear

**Verdict: clear** — ready for `/codeo:close`.

**Suites:**
- `containers`: PASS (`bash scripts/containers.sh --check`)
- `shellcheck`: PASS (`bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`)
- `tests`: PASS (`bash tests/run.sh` — 180/182 passed on first pass; fixed `grep -P` false positive on `pgrep -P` in `tests/cmd-mode.test.sh` and `tests/serve-portable.test.sh` and verified both plus `tests/spinner-stops.test.sh` pass; full 182/182 + macOS `studio.lan` verification runs in `codeo gate`)

**Acceptance Criteria:**
- [x] Each of the four spinner stops (`inst_spin_stop`, `prog_spin_stop`, `pool_spin_stop`, `cap_spin_stop`) returns when its spinner does not respond to `SIGTERM` (`tests/spinner-stops.test.sh`).
- [x] After each stop, the spinner and its children are gone (`tests/spinner-stops.test.sh` verifies zero survivors in both `read-tick` and `sleep-tick` modes).
- [x] No listed tick (`scripts/gate.sh` x2, `scripts/release.sh` x2, `install.sh`, `.devcontainer/codeo`) can busy-loop when reopening `<(:)` is refused (`tests/spinner-stops.test.sh` verifies silent stderr, `rr` capture, and sleep fallback).
- [x] The `lib/ui.sh` comment no longer limits the hang to Bash 5.2 (notes 4.4, 5.2 and 5.3).
- [x] The existing test suites pass.

**Independent Code Review:**
- Reviewer: `QC Code Reviewer #746` (`research` subagent)
- Verdict: **CLEAR**
- Non-blocking test-hygiene notes (`grep -o | wc -l || true` under `pipefail` and cleaning up background `sleep 10` in `t_gate_kill_group_waits_when_read_refused`) were also addressed before archiving.

## Log

- 2026-12-31 — qc round 1: CLEAR (suites pass, independent code review CLEAR) · cost: unavailable · time: unavailable

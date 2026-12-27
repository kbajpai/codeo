# Issue #681 — qc

| | |
|---|---|
| Issue | [#681](https://github.com/kbajpai/codeo/issues/681) — fix(gate): tests fail on the remote Linux worker (SIGINT ignored, no origin/main) |
| Branch | `fix/681-fix-gate-tests-fail-remote` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 clear. Forward to `/codeo:close`.

## Questions

None.

## Notes

- Follow-up candidate for `/codeo:triage`: `scripts/gate-mac.sh` has the same `exec 8>&- 2> /dev/null || true` stderr-redirection pattern (lines 106, 161, 167, 173, 174, 202, 208); left outside #681 scope.

## Outcome

### Round 1

2026-12-27

#### Checks

- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/681` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 681 --base origin/main` — pass (empty; all changed paths inside footprint)
- `bash tests/mac-check.sh` — pass (31/31 test files, all syntax checks ok, 146s)
- `CODEO_TEST_PROGRESS=1 bash tests/run.sh` — pass (178/178 test files, all cases passed)
- Targeted regression suites: `tests/gate-linux.test.sh` (all 11 cases including 3 new regressions) and `tests/serve-multiproject.test.sh` (all 8 cases) — pass

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| A suite run by `gate-linux.sh` receives SIGINT with its default disposition. | met | `scripts/gate-linux.sh` restores `SIGINT` and `SIGQUIT` to `SIG_DFL` via `perl` (with `python3` fallback) before `exec bash -c 'set -m ...'` and runs `trap - INT QUIT` before host suite/preflight commands; verified by `t_remote_linux_gives_suites_default_sigint_and_sigquit` in `tests/gate-linux.test.sh` (both SSH dispatch and direct `gate-linux.sh` under `trap '' INT QUIT`). |
| `overlay.sh` reads base-branch overlays in the worker's checkout. | met | `scripts/gate.sh` (`linux_remote_cmd`) passes `$gate_base_branch` and `scripts/gate-linux.sh` populates `refs/remotes/origin/<base>` (verified against `$base_sha`) and `refs/remotes/origin/HEAD` in `unpack_ref` (`$dir/main`, `$dir/repo`) and container `$suite_wt`; verified by `t_remote_linux_sets_origin_base_for_overlay` for both `main` and `develop`. |
| The gate's table names the suite that failed. | met | Removed `2>/dev/null` from every `exec 8>&-` in `scripts/gate-linux.sh` so stderr (and `gate-linux: suite <name> FAIL` markers) is never redirected to `/dev/null`; `scripts/gate.sh` (`gate_run_linux_remote`) parses per-suite `FAIL` durations, filters markers to `lnames`, and falls back to the first unpassed suite; verified by `t_remote_linux_failure_table_names_failing_suite`. |

#### Findings

- Blocking findings: none.
- Non-blocking: `scripts/gate-mac.sh` carries the same `exec 8>&- 2> /dev/null || true` pattern on fd 8 close; out of scope for #681 (remote Linux worker), recorded in Notes for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-27 — qc round 1 clear: all suites (178/178), mac-check (31/31), shellcheck, containers, dossier-check, and overlap checks passed · cost: unavailable

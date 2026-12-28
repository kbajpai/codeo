# Issue #708 — qc

| | |
|---|---|
| Issue | [#708](https://github.com/kbajpai/codeo/issues/708) — fix(tests): make tests/run.sh pass in the gate's container runner, without network or caller environment |
| Branch | `fix/708-container-tests-no-network-env` |
| Updated | 2026-12-28 |

## Where this stands

Round 1 clear. All acceptance criteria met, including real Docker `--network=none` container execution via `bash tests/gate-container-real.sh` (`PASS containers`, `PASS shellcheck`, `PASS tests`) and independent code review (`CLEAR`). Forward to `/codeo:close`.

## Questions

None.

## Notes

- Non-blocking reviewer notes (scoping `local s` in test helpers and optional defensive unsets for direct non-`run.sh` invocations) do not affect correctness, portability, or any acceptance criterion.

## Outcome

### Round 1

2026-12-28

#### Checks

- `bash tests/gate-container-real.sh` — pass (`PASS containers`, `PASS shellcheck`, `PASS tests`, 6m 21s, under real gate `docker run --network=none --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512` flags)
- Offline dead-proxy check (`https_proxy=http://127.0.0.1:9 http_proxy=http://127.0.0.1:9`) on all four files:
  - `tests/container-runtime.test.sh` — pass (`all cases passed`)
  - `tests/pool-scheduling.test.sh` — pass (`all cases passed`)
  - `tests/ui.test.sh` — pass (`ui.test: all 10 cases passed`)
  - `tests/worktree-pool.test.sh` — pass (`worktree-pool: 10 cases passed`)
- `tests/meta.test.sh` environment matrix:
  - `CLAUDE_CONFIG_DIR` unset — pass (`all cases passed`)
  - `CLAUDE_CONFIG_DIR` set to empty directory — pass (`all cases passed`)
  - `CLAUDE_CONFIG_DIR` set to populated directory — pass (`all cases passed`)
  - `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` set (with empty `CLAUDE_CONFIG_DIR`) — pass (`all cases passed`)
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/dossier-check.sh .codeo/708` — pass (0 FAIL findings)
- `bash scripts/overlap.sh --outside 708 --base origin/main` — pass (empty; all changed paths inside footprint)
- Independent code review (`QC Code Reviewer #708` on `38237ee4`) — `CLEAR`

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| With the gate's `docker run` flags, `tests/run.sh` passes in a checkout prepared by the gate: `bash tests/gate-container-real.sh` on a gatekeeper prints `PASS tests`. | met | Ran `bash tests/gate-container-real.sh` on `ubuntu` against committed HEAD `38237ee4`; printed `PASS containers`, `PASS shellcheck`, `PASS tests` and exited 0 (6m 21s). |
| The four files in the first table pass with outbound network access blocked. | met | All four files (`tests/container-runtime.test.sh`, `tests/pool-scheduling.test.sh`, `tests/ui.test.sh`, `tests/worktree-pool.test.sh`) passed with `https_proxy=http://127.0.0.1:9 http_proxy=http://127.0.0.1:9` in a clean `env -i` shell and under Docker `--network=none`. |
| `tests/meta.test.sh` passes with `CLAUDE_CONFIG_DIR` unset, set to an empty directory and set to a populated one. | met | `tests/meta.test.sh` unsets `CLAUDE_CONFIG_DIR` (and `GH_CONFIG_DIR`) at startup; verified all three permutations exit 0 (`all cases passed`). |
| `tests/meta.test.sh` passes with `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` set in the caller's environment. | met | `tests/meta.test.sh` unsets `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` at startup; verified passing (`all cases passed`) with both variables set in the caller environment. |
| No test case is removed or skipped to meet these criteria. | met | Verified via `git diff origin/main..38237ee4` and independent code review: zero cases removed or skipped, and no production code (`codeo`, `gate.sh`, `meta.sh`) was weakened. |

#### Findings

- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-28 — qc round 1 clear: gate-container-real.sh (PASS containers/shellcheck/tests), offline 4-file check, meta env matrix, shellcheck, dossier-check, overlap, and independent review CLEAR · cost: unavailable

# Issue #718 — qc

| | |
|---|---|
| Issue | [#718](https://github.com/kbajpai/codeo/issues/718) |
| Branch | `fix/718-fix-gate-shellcheck-suite-no` |
| Updated | 2026-12-29 |

## Where this stands

Round 1 cleared with 0 blocking and 0 non-blocking findings, verified on both `x86_64` and `aarch64`. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2026-12-29

Graded base: 036be76f205ee57bd869c699184c88ebe6b6abbb

#### Scope & Suites

`scripts/overlap.sh --outside 718` reported zero files outside the plan footprint.

- `bash tests/gate-container-real.sh` on `x86_64` (`ubuntu`): `PASS containers`, `PASS shellcheck`, `PASS tests` (exit 0).
- `bash tests/gate-container-real.sh` on `aarch64` (`spark.lan`): `PASS containers`, `PASS shellcheck`, `PASS tests` (exit 0).
- `bash tests/shellcheck.test.sh`, `tests/repo-config.test.sh`, `tests/links.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, `tests/gnu-free.test.sh`, and `scripts/containers.sh --check`: all exited 0 (`all cases passed` / all `ok`).

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| The gate's `shellcheck` suite runs the version `tools/shellcheck.sh --pin` prints, or fails with a message naming both versions. | met | `.codeo/config.json` sets `shellcheck` suite `.test` to `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`; `tools/shellcheck.sh --check-host` verifies against `$pin` (`0.11.0`) and exits 1 naming both versions on mismatch. |
| A test covers it and fails on today's files. | met | `gate_shellcheck_suite_enforces_the_pin` in `tests/shellcheck.test.sh` failed on `main`'s `.codeo/config.json` (`red_rc=1`, 4 assertions) and passes after the fix. |
| `CONTRIBUTING.md`'s paragraph on the pin matches the behaviour. | met | `CONTRIBUTING.md` (`## Shellcheck and the macOS job`) updated to describe the enforced `--check-host && shellcheck.sh` container suite check accurately. |
| The three Linux suites still pass on x86_64 and aarch64. | met | `bash tests/gate-container-real.sh` passed all three suites (`PASS containers`, `PASS shellcheck`, `PASS tests`) on both `x86_64` (`ubuntu`) and `aarch64` (`spark.lan`). |

#### Documentation Check

`CONTRIBUTING.md` and `changelog.d/718.md` accurately describe the post-change behavior in present tense; `tests/links.test.sh` passed.

#### Independent Code Review

Independent reviewer (`QC Code Reviewer #718`) inspected the full diff outside `.codeo/718/` and `docs/plans/`: 0 blocking findings, 0 non-blocking findings.

#### Findings

None (0 blocking, 0 non-blocking).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — round 1: clear verdict (0 blocking, 0 non-blocking; verified x86_64 and aarch64); forward to /codeo:close · cost: unavailable · time: unavailable

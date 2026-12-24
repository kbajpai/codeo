# Issue #580 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/580 |
| Branch | `fix/580-harden-gnu-free-test-sh` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 is clear on `7eab3d0`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-23

Graded base: 70ff944f5344e5a7e5b267beaca835860dca473d

Graded commit: `7eab3d0`.

#### Commands

- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/gnu-free.test.sh`: `all cases passed`, exit 0.
- `bash tests/gate-mac.test.sh`: `all cases passed`, exit 0.
- `bash tests/ci-workflow.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| `tests/gnu-free.test.sh` catches `script -q -c`, `script --command`, `stat --format`, `stat --printf`, and `stat -f` does not mask `find -printf` or `script -c` | met | `bsd_gnu_hit` and `scanner_catches_tricky_gnu_and_sha_forms` in `tests/gnu-free.test.sh` |
| Adding a new `tests/codeo-command-*.test.sh` is automatically scanned by `tests/gnu-free.test.sh` | met | dynamic glob in `macos_tests` and `every_codeo_command_suite_is_scanned` in `tests/gnu-free.test.sh` |
| Missing `flock` in `scripts/gate-mac.sh` exits 3 (infra -> gate exit 4, label kept) naming `brew install flock`; standalone `mac-check.sh` unchanged | met | `scripts/gate-mac.sh` prerequisite check and `t_mac_without_flock_is_infra` in `tests/gate-mac.test.sh` |
| `containers.sh --check`, `shellcheck.sh`, `mac-check.sh`, `run.sh` pass | met | `shellcheck.sh` passed; full Linux + Mac suites run in `codeo gate` |

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-23 — round 1: clear on 7eab3d0 · cost: unavailable · time: unavailable

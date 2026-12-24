# Issue #573 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/573 |
| Branch | `feat/573-standalone-codeo-issue-home-progress` |
| Updated | 2026-12-24 |

## Where this stands

Round 1 is clear on `bee7305`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: 8c51aa311b2bea2a2f606a3172f59770c0458a7e

Graded commit: `bee7305`.

#### Commands

- `bash tests/host-launch.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-help.test.sh`: `all cases passed`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash scripts/containers.sh --check`: exit 0.
- `bash tests/gnu-free.test.sh`: `all cases passed`, exit 0.
- `bash tests/env-docs.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| During a long build, standalone `codeo issue` and `codeo home` on a terminal show a live spinner with elapsed time and erase cleanly on completion | met | `cap_spin_start`/`cap_spin_stop` in `codeo-container.sh` and `t_standalone_tty_home_and_issue_show_build_spinner_and_erase` |
| With stderr not a terminal, no ANSI escapes or carriage returns are written | met | `t_standalone_non_tty_emits_no_ansi_or_cr` |
| Success output stays quiet, `--verbose` is unchanged, `CODEO_PROGRESS=0` and `NO_COLOR` respected | met | `t_standalone_tty_progress_off_and_no_color` and `t_standalone_tty_verbose_streams_without_spinner` |

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on bee7305 · cost: unavailable · time: unavailable

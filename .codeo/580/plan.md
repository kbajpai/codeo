# Issue #580 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/580 |
| Branch | `fix/580-harden-gnu-free-test-sh` |
| Updated | 2026-12-23 |

## Where this stands

Planned and approved for unattended overnight execution. Next is `/codeo:implement`.

## Questions

None.

## Notes

- Open questions resolved cleanly:
  1. Dynamic discovery of `tests/codeo-command*.test.sh` in `tests/gnu-free.test.sh`, plus `every_codeo_command_suite_is_scanned` self-test.
  2. Unconditional `flock` check in `scripts/gate-mac.sh` (exit 3 with `brew install flock`), right beside `bash 4.3+` and `git`, while keeping standalone `tests/mac-check.sh`'s own `flock` check.

## Outcome

**Decided.**
- Split BSD-rejected checks in `tests/gnu-free.test.sh` into `bsd_stat_re` (covering `-c`, `--format`, `--printf`, exempt only when `stat -f` is on the line) and `bsd_other_re` (covering `find ... -printf` and `script ... -c` / `--command` with preceding short flags, never masked by `stat -f`).
- Discover `tests/codeo-command*.test.sh` dynamically in `tests/gnu-free.test.sh` and guard it with `every_codeo_command_suite_is_scanned`.
- Check for `flock` in `scripts/gate-mac.sh` (exit 3 = infrastructure) and test it via `t_mac_without_flock_is_infra` in `tests/gate-mac.test.sh` (using `REMOTE_PATH` in `tests/fixtures/gate-lib.sh`).
- Add `changelog.d/580.md`.

### Footprint

```
files:      tests/gnu-free.test.sh, scripts/gate-mac.sh, tests/gate-mac.test.sh, tests/fixtures/gate-lib.sh, changelog.d/580.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-23 — planned inline for #580 · cost: unavailable · time: unavailable

# Issue #580 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/580 |
| Branch | `fix/580-harden-gnu-free-test-sh` |
| Updated | 2026-12-23 |

## Where this stands

Implemented and verified on `7eab3d0`. Next is `/codeo:qc`.

## Questions

None.

## Notes

## Outcome

**Built.**
- `tests/gnu-free.test.sh`: split BSD-rejected scanning into `bsd_stat_re` (`-c`, `--format`, `--printf`, exempt only when `stat -f` appears on the line) and `bsd_other_re` (`find ... -printf` and `script ... -c` / `--command` with preceding short flags, never masked by `stat -f`), wrapped in `bsd_gnu_hit`. Dynamically appended every `tests/codeo-command*.test.sh` to `macos_tests`, added `every_codeo_command_suite_is_scanned`, and extended `scanner_catches_tricky_gnu_and_sha_forms`.
- `scripts/gate-mac.sh`: added a `flock` prerequisite check (exit 3 with `gate-mac: flock not found (try: brew install flock)`), keeping standalone `tests/mac-check.sh`'s own `flock` check intact.
- `tests/fixtures/gate-lib.sh` and `tests/gate-mac.test.sh`: added `REMOTE_PATH` support in the ssh stub and `t_mac_without_flock_is_infra`.
- Added `changelog.d/580.md`.

**Build.** Suite `shell`, build command `true`: exit 0.

**Test evidence.** On `7eab3d0`: `bash tools/shellcheck.sh` exit 0, `bash tests/gnu-free.test.sh` exit 0, `bash tests/gate-mac.test.sh` exit 0, `bash tests/ci-workflow.test.sh` exit 0.

## Log

- 2026-12-23 — implemented #580 (`7eab3d0`), checks green · cost: unavailable · time: unavailable

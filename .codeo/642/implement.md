# Issue #642 — implement

| | |
|---|---|
| Issue | [#642](https://github.com/kbajpai/codeo/issues/642) — init.test.sh fails when the caller environment selects the agy engine |
| Branch | `fix/642-init-test-sh-fails-when` |
| Updated | 2026-12-26 |

## Where this stands

Implemented and verified locally under TDD. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

- Added Bash 3.2-portable `scrub_host_mode_env()` in `tests/init.test.sh` (called at startup right after `unset CLAUDE_CONFIG_DIR`) to unset `CODEO_HOST_MODE`, `CODEO_CROSS_ENGINE`, `CODEO_AGY_PLUGINS_DIR`, and all exported `ANTIGRAVITY_*` environment variables.
- Added `caller_agy_env_is_scrubbed_by_test_harness` regression case in `tests/init.test.sh` verifying `codeo_host_mode` returns `claude` after scrubbing `CODEO_HOST_MODE=agy`, `ANTIGRAVITY_AGENT=1`, and `ANTIGRAVITY_CUSTOM=1`.
- Added `changelog.d/642.md` and `docs/plans/642-isolate-init-test-from-caller-agy-env.md`.

## Log

- 2026-12-26 — implemented: isolated `tests/init.test.sh` from caller `agy` host-mode env vars and added regression test · cost: unavailable · time: unavailable

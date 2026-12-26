# Plan: Isolate `tests/init.test.sh` from Caller `agy` Engine Selection (#642)

## Goal

Ensure `tests/init.test.sh` always runs against a deterministic default (`claude`) host-mode environment regardless of whether the caller exports `CODEO_HOST_MODE=agy` or any `ANTIGRAVITY_*` environment variable.

## Root Cause

`lib/engine.sh` (`codeo_host_mode`) selects `agy` mode whenever `CODEO_HOST_MODE=agy` or any non-empty `ANTIGRAVITY_*` variable is present in the process environment. `tests/init.test.sh` cleared `CLAUDE_CONFIG_DIR` and stripped `agy` from `PATH`, but left caller `CODEO_HOST_MODE` and `ANTIGRAVITY_*` variables intact. When `an_unattended_run_adopts_another_project` runs `scripts/doctor.sh` inside a scratch `HOME` with no `agy` plugins installed, `doctor.sh` enters `agy` mode and emits an extra `fail superpowers` row, breaking the exact fail-row assertion.

## Changes

1. **`tests/init.test.sh`:**
   - Add a Bash 3.2-portable `scrub_host_mode_env()` helper called at top-level startup right after `unset CLAUDE_CONFIG_DIR` that unsets `CODEO_HOST_MODE`, `CODEO_CROSS_ENGINE`, `CODEO_AGY_PLUGINS_DIR`, and every exported `ANTIGRAVITY_*` variable.
   - Add a unit test case `caller_agy_env_is_scrubbed_by_test_harness` verifying that `scrub_host_mode_env` resets `codeo_host_mode` to `claude` when `CODEO_HOST_MODE=agy`, `ANTIGRAVITY_AGENT=1`, and an arbitrary `ANTIGRAVITY_CUSTOM=1` are set in a subshell.
2. **`changelog.d/642.md`:**
   - Record the bugfix changelog entry.

## Verification

- `CODEO_HOST_MODE=agy setsid --wait bash tests/init.test.sh </dev/null` passes (`all cases passed`).
- `ANTIGRAVITY_AGENT=1 setsid --wait bash tests/init.test.sh </dev/null` passes (`all cases passed`).
- `ANTIGRAVITY_CONVERSATION_ID=abc setsid --wait bash tests/init.test.sh </dev/null` passes (`all cases passed`).
- Plain `setsid --wait bash tests/init.test.sh </dev/null`, `bash tools/shellcheck.sh`, `bash tests/git-env.test.sh`, `bash tests/env-docs.test.sh`, `bash scripts/dossier-check.sh .codeo/642`, and `bash scripts/overlap.sh --outside 642 --base origin/main` all pass.

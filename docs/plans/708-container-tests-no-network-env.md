# Plan #708 — Make `tests/run.sh` Pass in the Gate's Container Runner Without Network or Caller Environment

## Summary

Eliminate outbound network fetches and caller environment leaks in five test files so `bash tests/run.sh` passes cleanly inside `codeo gate`'s `--network=none` container runner (`bash tests/gate-container-real.sh` prints `PASS tests`) without removing or skipping any test case and without weakening `--network=none` or `codeo`'s `ensure_home` auto-download behavior for users.

## Root Cause & Fix

1. **Missing `ensure_home` helper scripts in test `CODEO_HOME` / `XDG_DATA_HOME/codeo` directories:**
   `.devcontainer/codeo`'s `ensure_home` requires all four base helper scripts (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`) to exist and be non-empty (`[[ -s ]]`) in `script_home()`, or it downloads missing ones from GitHub `main`. Four test files created partial test directories and hit the network:
   - `tests/container-runtime.test.sh` (`setup_runtime_case`): add executable `codeo-sandbox.sh` stub alongside `codeo-host.sh` and `codeo-track.sh` in `$cxdg_data/codeo/`.
   - `tests/pool-scheduling.test.sh` (`t_codeo_issue_auto_dispatches_when_controller_marked_fallback`, `t_codeo_issue_and_serve_hosts_agree_on_controller_role`): add executable stubs for `codeo-sandbox.sh`, `codeo-host.sh`, and `codeo-track.sh` in `$chome` alongside `codeo-pool.sh` and `codeo-container.sh`.
   - `tests/ui.test.sh` (`t_codeo_serve_live_progress_and_stdout_exit`): add executable stubs for `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, and `codeo-track.sh` in `$d/home` alongside `codeo-serve.sh` and `codeo-pool.sh`.
   - `tests/worktree-pool.test.sh` (`t_pool_issue_start_forwards_all_four_flags_and_handles_older_host`): copy `$repo/.sbx/codeo-sandbox.sh` into `$chome/codeo-sandbox.sh` alongside the other five scripts copied from the checkout.

2. **Caller environment leakage in `tests/meta.test.sh`:**
   - Unset `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF`, `CLAUDE_CONFIG_DIR`, and `GH_CONFIG_DIR` alongside the existing top-level `unset` in `tests/meta.test.sh` so neither `verbose_and_full_show_developer_details_without_secrets` nor `image_freshness_formats_status_and_shortens_sha` (nor any other case) depends on dev-container or host caller variables.

## Verification

- All four network-affected test files pass with `https_proxy=http://127.0.0.1:9 http_proxy=http://127.0.0.1:9`.
- `tests/meta.test.sh` passes with `CLAUDE_CONFIG_DIR` unset, empty directory, and populated directory, and with `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` set in the caller environment.
- `bash tests/gate-container-real.sh` on the gatekeeper passes all three container suites (`PASS containers`, `PASS shellcheck`, `PASS tests`).
- `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash scripts/dossier-check.sh .codeo/708`, and `bash scripts/overlap.sh --outside 708 --base origin/main` all pass cleanly.

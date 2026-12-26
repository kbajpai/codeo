# Implementation Plan: Isolate Per-Engine Failures When Both Engines Are Installed (`#626`)

## Problem

When both Claude Code (`claude`) and Antigravity (`agy`) are installed and selected:

1. In `install.sh` (`install_plugins`), the Claude half (`ensure_superpowers`, `ensure_codeo`) runs directly in the main shell and calls `die` / `exit 1` on any error. A Claude failure exits the script before the `agy` half (`ensure_agy_superpowers`, `ensure_agy_codeo`) is attempted. Similarly, when `agy` fails after Claude succeeded, `die` exits immediately without printing a closing summary naming that Claude succeeded and `agy` failed (or the restart hint for Claude Code).
2. In `templates/containers/.devcontainer/codeo` (`upd_sync_plugin` and `cmd_update`), `codeo update` invokes `install.sh --plugin-only --version <tag>` once with no `--engine`. When `install.sh` exits non-zero (e.g. `agy` failed after Claude succeeded, or Claude failed and `agy` succeeded), `upd_sync_plugin` prints only one generic note (`could not update host plugin to <tag>: <last>`), does not report which engine was updated and which failed, and returns `0` so `codeo update` exits `0`.

## Changes

1. **`install.sh`:**
   - Track `claude_failed=0` and `agy_failed=0` alongside `plugins_changed=0` and `agy_changed=0`.
   - Keep single-engine runs (`want_claude + want_agy == 1`) unchanged so single-engine hosts behave identically to before.
   - When both engines are selected (`want_claude == 1 && want_agy == 1`), run the Claude half and the `agy` half in isolated subshells (using `set +e; ( set -euo pipefail; ... ); rc=$?; set -e` so `errexit` remains active inside each subshell while any `die`/`exit` affects only that engine), recording `plugins_changed` / `agy_changed` back to the parent via a temporary file registered in `cli_tmps` and removed immediately after reading. Stop the spinner before subshells and clear `inst_spin_pid` / `inst_step_tag` inside them; mark the plugins step `inst_step_done` when both pass or `inst_step_fail` when either fails.
   - Update `summary()` so that:
     - When both engines succeed (`claude_failed == 0 && agy_failed == 0`), the closing summary and restart hint are unchanged.
     - When either engine failed (`claude_failed != 0 || agy_failed != 0`), do not query `installed_version` for a failed Claude half; print a clear closing line naming what succeeded and what failed (e.g. `install: partial - agy: codeo v<v>; Claude Code failed`, `install: partial - Claude Code: codeo v<v> (<scope> scope, superpowers <sp>); agy failed`, or `install: failed - Claude Code failed; agy failed`, prefixed with `codeo command v<cli_version>` when `want_cli == 1`), and emit the restart hint for whichever engine(s) changed.
   - In `main()`, exit `1` after `summary()` whenever `claude_failed != 0 || agy_failed != 0` (skipping `inst_done_summary`).

2. **`templates/containers/.devcontainer/codeo` (and re-stamped/rendered `.devcontainer/codeo`, `templates/containers.manifest`):**
   - Add `upd_plugin_failed=0` (reset at the start of `cmd_update`).
   - In `upd_sync_plugin`:
     - Read both `cur_raw=$(upd_host_plugin_ver)` and `agy_raw=$(upd_agy_plugin_ver)` before filtering out `$want`, and set `both_engines=1` when both `cur_raw` and `agy_raw` are non-empty.
     - Keep single-engine hosts (`both_engines == 0`) on the exact existing single-call path (same args, messages, and exit status).
     - When `both_engines == 1`:
       - Download and verify `install.sh` once; if fetching or checksum verification fails, print a clear error on stderr and set `upd_plugin_failed=1`.
       - For Claude (when `cur` is non-empty): run `env -u CODEO_HOST_MODE bash "$inst" --plugin-only --version "$tag" --engine claude`. On exit 0, print `host Claude plugin v$cur → $tag` and the Claude Code restart reminder; on failure, print `codeo: could not update host Claude plugin to $tag: <last>` on stderr and set `upd_plugin_failed=1`.
       - Regardless of Claude's result, for `agy` (when `agy` is non-empty): run `env -u CODEO_HOST_MODE bash "$inst" --plugin-only --version "$tag" --engine agy`. On exit 0 with `$(upd_agy_plugin_ver) == "$want"`, print `host agy plugin v$agy → $tag` and the `agy` restart reminder; otherwise print `codeo: host agy plugin was not updated to $tag; it is still v<ver>` or `codeo: could not update host agy plugin to $tag: <last>` on stderr and set `upd_plugin_failed=1`.
   - In `cmd_update` (both the `gets == 0` and `gets > 0` non-`--check` paths), return `1` at the end when `upd_plugin_failed != 0` (without rolling back the CLI update, and skipping `prog_done_summary`).
   - Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` to sync `.devcontainer/codeo` and `templates/containers.manifest`.

3. **Tests (`tests/install.test.sh` & `tests/codeo-command-update-2.test.sh`):**
   - In `tests/install.test.sh`, add stubbed test cases covering:
     - Both engines (`--engine both` and auto-detected both), failing Claude half: `agy` plugin is still installed/updated, stdout names `agy` updated and Claude failed, restart hint names `agy`, stderr contains Claude's error, exit code is `1`.
     - Both engines (`--engine both` and auto-detected both), failing `agy` half after Claude succeeded: Claude plugin is installed/updated, `agy` keeps its previous version, stdout names Claude Code updated and `agy` failed, restart hint names Claude Code, stderr contains `agy`'s error, exit code is `1`.
     - Both engines failing: `agy` is still attempted after Claude fails, output reports both failed, exit code is `1`.
     - Default mode (CLI + both plugins) with Claude failing and `agy` succeeding: CLI and `agy` stay installed, summary reports CLI + `agy` + Claude failed, exit code is `1`.
   - In `tests/codeo-command-update-2.test.sh`, add stubbed test cases covering:
     - Both engines stale, failing Claude half: `agy` is still updated to `v1.0.14`, stdout names `host agy plugin v1.0.13 → v1.0.14` and `agy` restart hint (not Claude), stderr names Claude failing, `codeo update` exits non-zero without rolling back the CLI.
     - Both engines stale, failing `agy` half after Claude succeeded: stdout names `host Claude plugin v1.0.13 → v1.0.14` and Claude Code restart hint (not `agy`), stderr names `agy` failing, `agy` stays at `1.0.13`, `codeo update` exits non-zero.
     - Both engines stale when CLI is already at newest version (`gets == 0`) with one engine failing: still updates the other engine, reports which succeeded and which failed, and exits non-zero.
     - Both engines stale and both succeeding: both updated, both restart reminders shown, exit `0`.

4. **Changelog (`changelog.d/626.md`):**
   - Add a one-line `Fixed` fragment for `#626`.

## Verification

- `env -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID -u CODEO_HOST_MODE -u CODEO_AGY_PLUGINS_DIR bash tests/install.test.sh`
- `env -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID -u CODEO_HOST_MODE -u CODEO_AGY_PLUGINS_DIR bash tests/codeo-command-update.test.sh`
- `env -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID -u CODEO_HOST_MODE -u CODEO_AGY_PLUGINS_DIR bash tests/codeo-command-update-2.test.sh`
- `env -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID -u CODEO_HOST_MODE -u CODEO_AGY_PLUGINS_DIR bash tests/containers.test.sh`
- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash scripts/dossier-check.sh .codeo/626`

# Issue #626 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/626 |
| Branch | `fix/626-both-engines-installed-claude-failure` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-both-engines-partial-failure-626.md` with zero deviations:

- `install.sh`:
  - Added `claude_failed=0` and `agy_failed=0` tracking alongside `plugins_changed` and `agy_changed`.
  - Kept single-engine runs unchanged.
  - When both engines are selected (`want_claude=1 && want_agy=1`), isolated the Claude and `agy` halves in separate subshells (`set +e; ( set -euo pipefail; ... ); rc=$?; set -e`) with a temp flag file (registered in `cli_tmps` and removed after reading) so a Claude failure never prevents `agy` from running and `plugins_changed` / `agy_changed` propagate accurately.
  - Updated `summary()` to clearly report which engine succeeded and which failed (`install: partial - ...` / `install: failed - ...`) with restart hints only for engines that changed, without re-querying a failed Claude half; `main()` exits `1` when either failed.
- `templates/containers/.devcontainer/codeo` (stamped and rendered to `.devcontainer/codeo` and `templates/containers.manifest` via `scripts/containers.sh --stamp && --force && --check`):
  - Added `upd_plugin_failed=0` (reset at the start of `cmd_update`).
  - Kept single-engine hosts on the existing single-call path.
  - When both engines have `codeo` installed (`both_engines=1`), invoked `install.sh --plugin-only --version "$tag" --engine claude` and `--engine agy` independently so a failure in one does not stop the other, clearly reported `host Claude plugin` / `host agy plugin` updates on stdout and per-engine errors on stderr, and set `upd_plugin_failed=1` so `cmd_update` exits `1` (on both `gets == 0` and `gets > 0` paths) without rolling back the CLI update.
- `tests/install.test.sh`: added 4 stubbed test cases (`t_both_engines_claude_failure_still_installs_agy`, `t_both_engines_agy_failure_reports_claude_updated`, `t_both_engines_both_fail_attempts_agy_and_exits_nonzero`, `t_both_engines_default_mode_claude_failure_keeps_cli_and_installs_agy`).
- `tests/codeo-command-update-2.test.sh`: added 4 stubbed test cases (`t_update_both_engines_claude_failure_still_updates_agy`, `t_update_both_engines_agy_failure_reports_claude_updated`, `t_update_both_engines_already_newest_cli_partial_failure`, `t_update_both_engines_both_succeed`).
- `changelog.d/626.md`: added one-line `Fixed` fragment.

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-both-engines-partial-failure-626.md (targeted tests, containers --check, and shellcheck green) · cost: unavailable · time: unavailable

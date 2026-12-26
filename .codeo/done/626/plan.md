# Issue #626 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/626 |
| Branch | `fix/626-both-engines-installed-claude-failure` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-both-engines-partial-failure-626.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-both-engines-partial-failure-626.md`.

Decisions:

- In `install.sh`, keep single-engine runs unchanged; when both engines are selected (`want_claude=1` and `want_agy=1`), isolate each engine half in a subshell with `set -euo pipefail` active so a Claude failure never stops the `agy` install/update, record `plugins_changed` / `agy_changed` via a temporary file cleaned by `cli_cleanup`, print a partial/failed summary clearly naming which engine succeeded and which failed (with restart hints only for changed engines), and exit `1` when either failed.
- In `templates/containers/.devcontainer/codeo` (`upd_sync_plugin` and `cmd_update`), keep single-engine hosts unchanged; when both engines are installed, invoke `install.sh --plugin-only --version "$tag" --engine claude` and `--engine agy` independently so a failure in one never blocks the other, clearly report which engine updated (`host Claude plugin` / `host agy plugin`) and which failed on stderr, and exit `1` at the end of `cmd_update` (for both `gets == 0` and `gets > 0`) without rolling back the CLI update.
- Re-stamp and render container templates via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- Add stubbed tests in `tests/install.test.sh` and `tests/codeo-command-update-2.test.sh` covering failing Claude (verifying `agy` still installs/updates and exit is non-zero), failing `agy` (verifying output reports Claude succeeded and `agy` failed and exit is non-zero), both failing, and `gets == 0` partial failure.

Documentation pages changed under `docs/`: none.

### Footprint

```
files:      install.sh, templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, tests/install.test.sh, tests/codeo-command-update-2.test.sh, changelog.d/626.md, docs/plans/2026-12-25-both-engines-partial-failure-626.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-both-engines-partial-failure-626.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

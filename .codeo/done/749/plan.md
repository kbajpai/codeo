# Issue #749 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/749 |
| Branch | `feat/749-feat-agy-container-parity-turbo` |
| Updated | 2026-12-31 |

## Where this stands

Plan written and ready for `/codeo:implement`.

## Questions

None. All design choices (Q1–Q4) were settled during `/codeo:issue` intake.

## Notes

- Verified `agy plugin validate` accepts `SessionStart` and `PreInvocation` entries in root `hooks.json` with exit 0.
- `session-title.sh` checks Claude payload fields (`hook_event_name` + `session_id` without `hookEventName`/`conversationId`) first so existing Claude tests remain unaffected even when run inside an `agy` host shell where `ANTIGRAVITY_*` variables are exported.
- `3d'` (`trustedWorkspaces` merge) and `3c'''` (`agy` `--remote-control` wrapper) run only when `mode == agy`, preserving existing `claude`-mode container startup behavior and tests.

## Outcome

Plan: `docs/plans/2026-12-31-749-agy-container-parity.md` (one pull request, five tasks).

**Decided.** Seed Turbo / auto-accept defaults and terminal `title` command in `3c''` (keeping credential/`rm -rf` denies and `sudo` ask, omitting `git push`/`gh` asks), install an idempotent interactive `agy()` `--remote-control` shell wrapper via `$HOME/.config/codeo/agy-rc.sh` + `$HOME/.bashrc` in `agy` mode (`3c'''`), merge `trustedWorkspaces` safely in `agy` mode (`3d'`), extend `.devcontainer/scripts/session-title.sh` with `ConversationService/GetConversation` + `UpdateConversation` parity and wire it via `hooks/session-title.sh` in root `hooks.json`, update `.devcontainer/README.md`, and add `tests/agy-container-parity.test.sh` + `changelog.d/749.md`.

**Documentation.** Update `.devcontainer/README.md` and add `changelog.d/749.md`.

### Footprint

```
files:      .devcontainer/scripts/devcontainer-start.sh, .devcontainer/scripts/session-title.sh, templates/containers.manifest, hooks/session-title.sh, hooks.json, .devcontainer/README.md, tests/agy-container-parity.test.sh, changelog.d/749.md, docs/plans/2026-12-31-749-agy-container-parity.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-31 — planned: docs/plans/2026-12-31-749-agy-container-parity.md · cost: unavailable · time: unavailable

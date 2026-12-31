# Issue #749 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/749 |
| Branch | `feat/749-feat-agy-container-parity-turbo` |
| Updated | 2026-12-31 |

## Where this stands

All tasks implemented and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- Updated `.devcontainer/scripts/devcontainer-start.sh`:
  - Step `3c''`: seeds `agentMode: "accept-edits"`, `toolPermission: "always-proceed"`, `artifactReviewPolicy: "always-proceed"`, `title: {type: "command", command: "bash .devcontainer/scripts/window-title.sh --print"}`, preserves credential/`rm -rf` denies and `command(sudo)` ask, removes `command(git push)` and `command(gh)` from `ask`, never overwrites existing user settings.
  - Step `3c'''`: installs idempotent interactive `agy()` `--remote-control` shell wrapper in `~/.config/codeo/agy-rc.sh` sourced from `~/.bashrc` (in `agy` mode only; passes through subcommands, print/prompt/version/help/remote-control flags, non-TTY, and `CODEO_AGY_REMOTE_CONTROL=0`).
  - Step `3d'`: mirrors step `3d` for `agy` mode by safely merging the clone path into `trustedWorkspaces` in `~/.gemini/antigravity-cli/settings.json` with malformed-JSON / non-array guards.
- Extended `.devcontainer/scripts/session-title.sh` with Antigravity `SessionStart`/`PreInvocation` support calling `ConversationService/GetConversation` and `ConversationService/UpdateConversation` (preserving manual renames, sharing `<git dir>/codeo/session-seq`, refreshing `window-title.sh`, exiting 0 silently on unavailability).
- Added `hooks/session-title.sh` and registered it in root `hooks.json` under `codeo.SessionStart` and `codeo.PreInvocation`.
- Stamped and synced templates via `scripts/containers.sh --stamp && --force`, updated `.devcontainer/README.md`, added `tests/agy-container-parity.test.sh` and `changelog.d/749.md`.

## Outcome

Implemented all planned tasks for `#749`. Ready for `/codeo:qc`.

## Log

- 2026-12-31 — implemented #749 agy container parity (Turbo defaults, Remote Control wrapper, session naming, trustedWorkspaces, docs, tests) · cost: unavailable · time: unavailable

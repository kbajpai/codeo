# Plan: Antigravity (`agy`) container parity (#749)

## Goal

Bring `agy`-mode dev containers to full UX parity with Claude Code: Turbo / auto-accept defaults (with credential/`rm -rf` denies and `sudo` ask preserved), terminal `title` command, `trustedWorkspaces` pre-seeding, per-session `--remote-control` for interactive `agy` shells, and `<codename> [home|#N] · <NN>-<convId8>` conversation naming via `ConversationService`.

## Design

1. **Turbo / auto-accept defaults & terminal title (`.devcontainer/scripts/devcontainer-start.sh`, step `3c''`):**
   - When `~/.gemini/antigravity-cli/settings.json` does not exist, seed:
     - `"agentMode": "accept-edits"`
     - `"toolPermission": "always-proceed"`
     - `"artifactReviewPolicy": "always-proceed"`
     - `"title": {"type": "command", "command": "bash .devcontainer/scripts/window-title.sh --print"}`
     - `"permissions.deny"` preserving `/home/dev/.config/gh`, `/home/dev/.config/gh/**`, `/home/dev/.gemini/antigravity-cli/antigravity-oauth-token*`, and `command(rm -rf)`
     - `"permissions.ask"` keeping `command(sudo)` only (omitting `command(git push)` and `command(gh)`).
   - Never overwrite an existing user `settings.json`.
2. **Per-session Remote Control wrapper in `agy`-mode containers (`.devcontainer/scripts/devcontainer-start.sh`, step `3c'''`):**
   - Only when `mode == agy`, write `$HOME/.config/codeo/agy-rc.sh` defining an `agy()` bash function and wire a single idempotent source line into `$HOME/.bashrc` (under `# codeo: agy-remote-control` marker).
   - `agy()` passes through directly to `command agy "$@"` when:
     - `${CODEO_AGY_REMOTE_CONTROL:-1}` is `0`, OR
     - stdin or stdout is not a TTY (`! -t 0 || ! -t 1`), OR
     - `$1` matches any `agy` subcommand (`usage`, `login`, `logout`, `plugin`, `plugins`, `remote-control`, `server`, `update`, `mcp`, `models`, `conversations`, `agent`, `agents`, `agentview`, `acp`, `changelog`, `install`, `mic-serve`, `help`), OR
     - any argument is `-p`, `--print`, `--print=*`, `--prompt`, `--prompt=*`, `-v`, `--version`, `-h`, `--help`, `--remote-control`, or `--no-remote-control`.
   - Otherwise calls `command agy --remote-control "$@"`.
3. **Workspace trust pre-seeding (`.devcontainer/scripts/devcontainer-start.sh`, step `3d'`):**
   - Mirror step `3d` for `mode == agy`: safely merge `${top:-$clone}` into `.trustedWorkspaces` (deduplicated array) in `$HOME/.gemini/antigravity-cli/settings.json`, preserving all existing user keys and file mode, with atomic temp-file replacement and the same malformed-JSON / non-object / non-array `trustedWorkspaces` TODO guards as step `3d`.
4. **Session & terminal titling parity (`.devcontainer/scripts/session-title.sh`, `hooks/session-title.sh`, `hooks.json`):**
   - Extend `.devcontainer/scripts/session-title.sh` to support both Claude Code (`hook_event_name` in `SessionStart|UserPromptSubmit` with `session_id` and without `hookEventName`/`conversationId`) and Antigravity (`agy` `SessionStart|PreInvocation`):
     - Under `agy` inside a container or sandbox: refresh VS Code window title via `window-title.sh`, resolve `cid` from `.conversationId // .conversation_id // ""` (falling back to `$ANTIGRAVITY_CONVERSATION_ID`), derive `<codename> [home|#N] · <NN>-<convId8>` using the shared `<git dir>/codeo/session-seq` ledger, query `ConversationService/GetConversation` (`http://$ANTIGRAVITY_LS_ADDRESS/product.v1.ConversationService/GetConversation` with `Content-Type: application/json`, `Connect-Protocol-Version: 1`, `x-antigravity-csrf-token: $ANTIGRAVITY_CSRF_TOKEN`), skip manual renames (anything not matching this hook's `<codename> [home|#N] · [<NN>-]<id8>` shape), skip redundant updates when already equal, and update via `ConversationService/UpdateConversation`.
     - Exit 0 with empty stdout and empty stderr on every `agy` path (including missing env vars, missing `curl`, or unreachable server).
   - Add `hooks/session-title.sh` (thin plugin hook that resolves the project root from `.cwd // .workspacePaths[0] // .` and delegates stdin to `$root/.devcontainer/scripts/session-title.sh` if present, exiting 0 silently).
   - Register `hooks/session-title.sh` in root `hooks.json` under `codeo.SessionStart` and `codeo.PreInvocation` alongside existing hooks; verify `agy plugin validate . --json`.
5. **Templates, docs, tests & changelog:**
   - Stamp and sync `.devcontainer/scripts/{devcontainer-start.sh,session-title.sh}` via `scripts/containers.sh --stamp && scripts/containers.sh --force`.
   - Update `.devcontainer/README.md` (documenting `agy` Turbo defaults, `trustedWorkspaces`, `agy --remote-control` wrapper and `CODEO_AGY_REMOTE_CONTROL`, and `agy` session titling).
   - Add `tests/agy-container-parity.test.sh` covering all four pillars and edge cases.
   - Add `changelog.d/749.md`.

## Tasks

1. Update `.devcontainer/scripts/devcontainer-start.sh` (steps `3c''`, `3c'''`, `3d'`).
2. Extend `.devcontainer/scripts/session-title.sh`, add `hooks/session-title.sh`, and update `hooks.json`.
3. Stamp and verify container templates (`scripts/containers.sh --stamp && scripts/containers.sh --force && scripts/containers.sh --check`).
4. Update `.devcontainer/README.md`, add `tests/agy-container-parity.test.sh`, and add `changelog.d/749.md`.
5. Verify with targeted tests, `agy plugin validate`, `tools/shellcheck.sh`, and `/codeo:qc`.

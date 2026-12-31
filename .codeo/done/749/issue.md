# Issue #749 — issue

| | |
|---|---|
| Issue | `#749` |
| URL | https://github.com/kbajpai/codeo/issues/749 |
| Updated | 2026-12-30 |

## Where this stands

Filed as [#749](https://github.com/kbajpai/codeo/issues/749) and moved to Backlog on the project board.

## Questions

### Q1 — Should Turbo / auto-accept mode be the default for `agy` inside dev containers, or opt-in?

**Why it matters:** Today `devcontainer-start.sh` seeds `~/.gemini/antigravity-cli/settings.json` without `toolPermission` / `agentMode` / `artifactReviewPolicy` (so `agy` prompts with `request-review`) and puts `command(git push)` and `command(gh)` into `"ask"`. Setting `"toolPermission": "always-proceed"`, `"agentMode": "accept-edits"`, and `"artifactReviewPolicy": "always-proceed"` while removing `git push` and `gh` from `"ask"` (keeping credential `deny` rules, `command(rm -rf)` deny, `command(sudo)` ask, and `hooks/home-guard.sh`) gives Turbo UX safely inside containers.
**Options:**
- **Default in dev containers (recommended):** seed Turbo (`always-proceed` + `accept-edits`) with credential/destructive `deny` rules and `sudo` in `ask` whenever `devcontainer-start.sh` seeds `settings.json` (while still respecting any existing user `settings.json` unless opted in).
- **Opt-in only:** keep `request-review` by default and enable Turbo only when a config/env flag (e.g., `CODEO_AGY_TURBO=1` or `.codeo/config.json`) is set.

**Answer:** Default in dev containers (recommended).

### Q2 — How should `agy` Remote Control start in containers?

**Why it matters:** Unlike Claude (`remoteControlAtStartup: true` in `settings.json`), `agy` has no `settings.json` key for Remote Control at startup; it provides per-session `agy --remote-control` (interactive tunnel for that CLI session) and `agy remote-control start` (an always-on headless daemon).
**Options:**
- **Per-session `agy --remote-control` wrapper in container shell (recommended):** an `agy()` shell wrapper (or shim) injects `--remote-control` on interactive launches while passing subcommands (`usage`, `login`, `plugin`, `remote-control`, `--print`/`-p`, `--version`, `--help`) straight through. Closest match to Claude's `remoteControlAtStartup: true`.
- **Headless daemon (`agy remote-control start`) on container start:** one always-on Remote Control endpoint per container, started by `devcontainer-start.sh`.
- **Both:** per-session `--remote-control` wrapper when running interactive `agy`, plus optional daemon.

**Answer:** Per-session `agy --remote-control` wrapper in container shell (recommended).

### Q3 — Should `agy` session titling cover both the conversation title and the terminal window title?

**Why it matters:** Claude's `session-title.sh` sets `<codename> [home|#N] · <NN>-<id8>` using `.git/codeo/session-seq` and refreshes VS Code's window title via `window-title.sh`. For `agy`, conversation titles are set via the local `ConversationService/UpdateConversation` API (called from a `SessionStart` / `PreInvocation` hook in `hooks.json`), and terminal tab titles via `settings.json`'s `"title": {"command": ...}`.
**Options:**
- **Yes, both (recommended):** set the exact same `<codename> [home|#N] · <NN>-<convId8>` conversation title via `ConversationService/UpdateConversation` (leaving manually renamed conversations alone, matching Claude) AND configure `settings.json`'s `title` command + `window-title.sh` refresh.
- **Conversation title only:** skip the `settings.json` terminal `title` command.

**Answer:** Yes, both (recommended).

### Q4 — Should `devcontainer-start.sh` also pre-trust the workspace folder in `agy` (`trustedWorkspaces`)?

**Why it matters:** Step `3d` in `devcontainer-start.sh` already pre-trusts the clone path for Claude (`hasTrustDialogAccepted: true` in `~/.claude.json`) so the trust prompt never interrupts container sessions. Mirroring that in `agy`'s `trustedWorkspaces` avoids the equivalent trust prompt on first launch.
**Options:**
- **Yes, pre-seed `trustedWorkspaces` for the container clone path (recommended).**
- **No, keep the interactive trust prompt for `agy`.**

**Answer:** Yes, pre-seed `trustedWorkspaces` for the container clone path (recommended).

## Draft

- **Title:** `feat(agy): container parity — Turbo defaults, Remote Control, session naming, and trustedWorkspaces`
- **Issue Type:** none (user-owned repository has no Issue Types)
- **Labels:** `enhancement`, `agy`, `priority: medium`
- **Priority:** `medium` — worth doing; manual `settings.json` edits, passing `--remote-control`, and `/rename` are current workarounds.

## Outcome

Filed on `kbajpai/codeo` as [#749](https://github.com/kbajpai/codeo/issues/749) with labels `enhancement`, `agy`, `priority: medium`, start section filled with `#749`, and placed in Backlog on the project board.

## Log

- 2026-12-30 — Q1–Q4 raised in intake draft `new-agy-container-parity.kbajpai` · cost: unavailable · time: unavailable
- 2026-12-30 — Q1–Q4 answered (all recommended); full draft recorded for review gate · cost: unavailable · time: unavailable
- 2026-12-30 — Approved by engineer; filed as #749 (https://github.com/kbajpai/codeo/issues/749), start section patched, intake dossier renamed to 749 · cost: unavailable · time: unavailable

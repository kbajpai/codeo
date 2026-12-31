# Issue draft — agy-container-parity

| | |
|---|---|
| Draft | `new-agy-container-parity.kbajpai` |
| Updated | 2026-12-30 |

## Where this stands

Q1–Q4 answered ("All Suggested"). Full draft recorded below and presented at the review gate; awaiting explicit engineer approval. Nothing has been filed on GitHub yet.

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

### Description

In `codeo` dev containers, `agy` does not yet match the out-of-the-box session experience provided for Claude Code:

1. **No Turbo / auto-accept default:** `.devcontainer/scripts/devcontainer-start.sh` (step `3c''`) seeds `~/.gemini/antigravity-cli/settings.json` without `agentMode`, `toolPermission`, or `artifactReviewPolicy` (leaving `agy` on `request-review` and `asks-for-review`) and places `command(git push)` and `command(gh)` under `"ask"`, causing repeated approval prompts during normal `codeo` workflows.
2. **No Remote Control on startup:** Step `3c` enables `remoteControlAtStartup: true` only when `mode == claude`; interactive `agy` sessions inside containers start without `--remote-control`.
3. **No session or terminal naming parity:** `.claude/settings.json` registers `.devcontainer/scripts/session-title.sh` for Claude Code (`<codename> [home|#N] · <NN>-<id8>`), but `agy` does not read `.claude/settings.json` and has no equivalent hook or `settings.json` terminal `title` configuration.
4. **No workspace trust pre-seeding:** Step `3d` records `hasTrustDialogAccepted: true` only for Claude Code, leaving `agy` to prompt for workspace trust on first launch in `/workspaces/<folder>`.

### Motivation / Context

When engineers select `codeo engine agy` (or `CODEO_HOST_MODE=agy`), dev containers should open directly into a ready-to-work session—auto-approving routine development actions within existing safety guardrails, reachable via Remote Control, free of redundant folder-trust prompts, and consistently named `<codename> [home|#N] · <NN>-<id8>` across conversation pickers, Remote Control, and terminal titles—matching the UX already implemented for Claude Code.

### Key Requirements

- **Turbo / auto-accept defaults (with guardrails preserved):** When `devcontainer-start.sh` seeds `~/.gemini/antigravity-cli/settings.json` (only when absent, never overwriting existing user settings), configure `"agentMode": "accept-edits"`, `"toolPermission": "always-proceed"`, and `"artifactReviewPolicy": "always-proceed"`, keep the credential-file and `command(rm -rf)` `"deny"` rules and `command(sudo)` in `"ask"`, and remove `command(git push)` and `command(gh)` from `"ask"` (relying on `hooks/home-guard.sh` for agent merge/base-push/home-edit blocks).
- **Per-session Remote Control for interactive `agy`:** In `agy`-mode dev containers, provide a shell wrapper/shim so bare interactive `agy` invocations automatically include `--remote-control`, while passing non-interactive invocations and subcommands (`--print`/`-p`, `--prompt`, `--version`, `--help`, `usage`, `login`, `logout`, `plugin`, `plugins`, `remote-control`, `server`, `update`, `mcp`, `models`, `conversations`, `agent`, `agents`, `agentview`, `acp`, `changelog`, `install`, `mic-serve`, `help`) through without injecting `--remote-control`, and without duplicating `--remote-control` if already passed.
- **Session & terminal titling parity:**
  - Extend `.devcontainer/scripts/session-title.sh` (and register it in `hooks.json` on `SessionStart` and `PreInvocation`) so under `agy` inside a dev container or sandbox it derives the exact same `<codename> [home|#N] · <NN>-<convId8>` title using the shared `<git dir>/codeo/session-seq` ledger, preserves manually renamed conversation titles (checking via `ConversationService/GetConversation`), updates the conversation title via `ConversationService/UpdateConversation` (`http://$ANTIGRAVITY_LS_ADDRESS/product.v1.ConversationService/UpdateConversation` with `x-antigravity-csrf-token: $ANTIGRAVITY_CSRF_TOKEN`), and refreshes VS Code's window title via `window-title.sh`. Failures (e.g., missing `ANTIGRAVITY_LS_ADDRESS` or unreachable server) must fail silently with exit 0 and empty stderr, matching Claude's contract.
  - Seed `"title": {"type": "command", "command": "bash .devcontainer/scripts/window-title.sh --print"}` in `~/.gemini/antigravity-cli/settings.json` so the terminal window/tab title reflects `<codename> [home|#N]`.
- **Workspace trust pre-seeding:** Mirror step `3d` for `agy` by merging the container clone's absolute path into `"trustedWorkspaces"` in `~/.gemini/antigravity-cli/settings.json` (preserving any existing keys and entries, with the same malformed-JSON safety checks as step `3d`).
- **Template & documentation sync:** Update both `templates/containers/` and checked-in `.devcontainer/` copies (`scripts/containers.sh --stamp` and `--force`), and update relevant documentation (`.devcontainer/README.md`, `docs/quickstart.md` / `docs/review-engine.md` as applicable).

### Acceptance Criteria

- [ ] On a fresh `agy`-mode container start, `~/.gemini/antigravity-cli/settings.json` sets `"agentMode": "accept-edits"`, `"toolPermission": "always-proceed"`, `"artifactReviewPolicy": "always-proceed"`, preserves the credential/`rm -rf` deny list and `command(sudo)` ask rule, omits `command(git push)` and `command(gh)` from `ask`, includes the container workspace path in `trustedWorkspaces`, and configures `title.command` to run `window-title.sh --print`.
- [ ] An existing user `~/.gemini/antigravity-cli/settings.json` is not clobbered; only `trustedWorkspaces` is safely merged (and invalid JSON is left untouched with a TODO, matching Claude's trust step).
- [ ] In an `agy`-mode container shell, invoking interactive `agy` (including flags like `--model` or `--resume`) passes `--remote-control` automatically, while subcommands (`agy usage`, `agy plugin list`, `agy remote-control status`, etc.) and print mode (`agy -p` / `agy --print`) do not receive `--remote-control`.
- [ ] Under `agy`, `session-title.sh` titles a new container conversation `<codename> [home|#N] · <NN>-<convId8>` via `ConversationService/UpdateConversation` using the same `.git/codeo/session-seq` ledger as Claude, leaves manually renamed conversations untouched, refreshes `window-title.sh`, and exits 0 silently when `ConversationService` is unavailable.
- [ ] `hooks.json` registers the `agy` session-title hook alongside existing `PreToolUse`/`PreInvocation`/`PostToolUse`/`Stop` hooks without breaking `home-guard.sh`, `subagent-model.sh`, or `live-signal.sh`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, and `bash tests/run.sh` pass with new unit tests covering the settings seeding, `trustedWorkspaces` merge, `agy` Remote Control wrapper, and `agy` `session-title.sh` paths.

### Out of Scope

- Changing `agy` host-level (non-container) user settings automatically.
- Running a background `agy remote-control start` daemon in addition to per-session `--remote-control`.
- Weakening `hooks/home-guard.sh` or removing Docker's default seccomp profile.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.devcontainer/scripts/devcontainer-start.sh` (steps `3c`, `3c''`, `3d`)
- `.devcontainer/scripts/session-title.sh` and `.devcontainer/scripts/window-title.sh`
- `.claude/settings.json` and `hooks.json`
- `templates/containers/.devcontainer/scripts/devcontainer-start.sh` and `templates/containers/.devcontainer/scripts/session-title.sh`

## Outcome

_Pending — awaiting review gate approval._

## Log

- 2026-12-30 — Q1–Q4 raised in intake draft `new-agy-container-parity.kbajpai` · cost: unavailable · time: unavailable
- 2026-12-30 — Q1–Q4 answered (all recommended); full draft recorded for review gate · cost: unavailable · time: unavailable

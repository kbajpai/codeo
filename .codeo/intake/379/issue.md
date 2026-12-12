# Issue #379 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | none |
| Updated | 2026-12-12 |

## Where this stands

Source: the engineer's brief (container_attach_automation_issue_brief.md). Working title: "Automate VS Code dev container attach, extension setup, and per-owner Claude/agy authentication". Questions below block drafting; nothing is filed.

Problem as understood: a fresh `codeo-container.sh` container needs ~10 manual steps (~2m40s) before `/codeo:plan`. Steps 1–8 (attach at the workspace folder, Workspace Trust, terminal, `claude` login, `agy` login, re-running devcontainer-start.sh, installing Claude Code and Antigravity extensions) should be automated; opening the sidebar and `/codeo:plan` stay manual.

Code check: `cmd_open` in `.devcontainer/codeo` (line 1646) does reject containers ("open works on sandboxes only"); `devcontainer-start.sh` line 308 skips `window-title.sh` under `CODEO_CMD_MODE`; both match the brief. **Overlap found:** open issue #358 already covers persisting `~/.gemini` on a per-owner volume (`codeo-gemini-<owner>`) and conflicts with this brief's "share only the OAuth token" requirement.

## Questions

### Q1 — How does this relate to #358 (persist agy sign-in on a per-owner volume)?

**Why it matters:** #358 shares the whole `~/.gemini` per owner and explicitly leaves the `brain/` and `conversations/` race to #342. The brief wants only `antigravity-oauth-token` shared and the rest per container. Filing both as written gives two issues that mount the same path differently.
**Options:** (a) leave agy persistence to #358; this issue covers only attach/extensions/Claude auth/start-script, and notes the dependency · (b) this issue supersedes #358's design (token-only sharing); file it and comment on or amend #358 · (c) keep both as written and let `/codeo:plan` reconcile.

**Answer:**
(a) Leave agy persistence to #358 and note the dependency; this work covers attach, extensions and window title only.

### Q2 — One issue or two? (brief's open question 3)

**Why it matters:** (a) VS Code attach, `devcontainer.metadata`, window title, and (b) per-owner Claude and agy credential persistence are separable; (b) touches trust boundaries and OAuth concurrency, (a) does not.
**Options:** one issue · two issues (a) and (b), where (b) also depends on the answer to Q1.

**Answer:**
Two issues. This one is Issue A (VS Code attach via `codeo open`, `devcontainer.metadata` with extensions/settings/workspaceFolder, `window-title.sh`). The engineer files Issue B (per-owner Claude auth + zero-touch `devcontainer-start.sh`) separately.

### Q3 — Workspace Trust (brief's open question 1)

**Why it matters:** decides whether step 3 stays a manual click. The brief's requirements say host-wide trust is never weakened.
**Options:** keep the one-click prompt per new container (recommended, nothing to build) · add an explicit opt-in, container-scoped override.

**Answer:**
Keep the one-click Workspace Trust prompt per new container.

### Q4 — `.vscode-server` cache volume (brief's open question 2)

**Why it matters:** per-owner cache saves ~20s per new container but is a writable binary cache shared across containers.
**Options:** no cache volume, rely on metadata auto-install (recommended for v1, stricter isolation) · per-owner cache volume.

**Answer:**
No `.vscode-server` cache volume in v1; rely on `devcontainer.metadata` auto-install.

### Q5 — Pool hosts (brief's open question 4)

**Why it matters:** `codeo open <N>` on a container living on a remote pool host needs Remote-SSH plus attach, which is a larger scope.
**Options:** local Docker daemon only in v1, with a clear message for pool containers (recommended) · include pool hosts.

**Answer:**
Local Docker daemon only in v1, including from a VS Code Remote-SSH terminal on that host; a clear message for remote pool containers.

### Q6 — Concurrent OAuth refresh (brief's open question 5)

**Why it matters:** whether a lock or guard is an acceptance criterion changes the size of the work.
**Options:** investigate in `/codeo:plan` and document if a tool cannot refresh safely concurrently (recommended; goes in as an open question) · hard acceptance criterion with an explicit lock.

**Answer:**
Investigate in `/codeo:plan` and document if unsafe; belongs to Issue B, so not in this issue.

### Q7 — Claude credentials: which file is shared?

**Why it matters:** `CLAUDE_CONFIG_DIR` is `/workspaces/.claude` on the per-issue volume. The brief says to share credentials per owner but keep sessions, trust and plugin state per issue. Which file(s) hold the credential is a plan detail, so it is not asked here. The question is only about scope: should sharing cover both the Claude login and the `agy` token, or Claude only?
**Options:** both · Claude only (agy left to #358).

**Answer:**
Claude only (agy left to #358); belongs to Issue B, so not in this issue.

## Notes

Proposed so far: no Issue Type (issue-types printed none); labels `enhancement`; `priority: medium` per the brief (a manual workaround exists). No agy review requested.

## Draft

Title: Make `codeo open` attach VS Code to dev containers with extensions, settings and window title
Type: none. Labels: enhancement, priority: medium (a manual workaround exists). Body: awaiting engineer approval at the review gate; scratch copy only.

## Outcome

Filed as #379 with labels enhancement, priority: medium, no Issue Type. Engineer asked for one change at the gate: Remote-SSH made explicit in the first acceptance criterion. No agy review requested. Issue B (Claude auth, zero-touch start) is filed separately by the engineer.

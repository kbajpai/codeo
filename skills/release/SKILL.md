---
name: release
description: Run an end-to-end release of the codeo plugin without requiring a GitHub issue — inspects changelog.d/, confirms version, refreshes docs and man pages via /codeo:docs, refreshes pins, prepares the release PR, validates via codeo gate, pauses once for final engineer approval, then merges, publishes, verifies, cleans up, and refreshes the GitHub Wiki. Home-checkout only. Trigger on "cut a release", "publish a release", "release codeo", or "/codeo:release".
argument-hint: "[vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs]"
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:release has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required.

# Releasing `codeo` (`$ARGUMENTS`)

This skill cuts a release of the `codeo` repository end-to-end without requiring a GitHub release issue, integrating `/codeo:docs` (`docs`, `man`, and `wiki` surfaces unless `--skip-docs` is given) and delegating host execution to `release.sh` (the same shared runner behind `codeo release`).

**It runs outside the workflow lock** in the `home` checkout only: it neither reads nor writes `.codeo/active` and writes no workflow dossier.

## Non-negotiable rules

<!-- rule: release-01 -->
A refusal from the role check ends the step. The engineer's words do not lift it; the way forward is the home checkout the message names.

<!-- rule: release-02 -->
Never release a repository other than `codeo`: if `release.sh` refuses because the repository is not `codeo`, report its line and stop with zero mutations.

<!-- rule: release-03 -->
Inside a dev container or sandbox (`/.dockerenv`, `/run/.containerenv`, or `~/.codeo-sandbox`), never create a release PR, merge, tag, or publish: run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/release.sh" --preview` to preview `changelog.d/*.md` and the suggested version, print the exact host `codeo release` command, and stop.

<!-- rule: release-04 -->
Never merge the release PR, tag `vX.Y.Z`, create the GitHub Release, or push the GitHub Wiki without explicit engineer approval given after the full release summary (PR URL, release notes, `SHA256SUMS`, gate results, and pin changes) has been shown. Never set `CODEO_RELEASE_CONFIRM` or bypass the interactive host terminal prompt. Declining or passing `--dry-run` leaves `main`, tags, GitHub Releases, and the GitHub Wiki untouched.

<!-- rule: release-05 -->
Never edit `CHANGELOG.md` by hand (always let `tools/release.sh prepare` assemble it from `changelog.d/*.md`) and never bypass `codeo gate` validation.

## Workflow

**Check the role first, before anything else.**
<!-- point: release/role-guard -->
Fetch `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlay.sh" release role-guard`. On exit 0 follow the printed text; when the check refuses, print its one line and stop — nothing else is done. On exit 3 there is no guard and the step runs as before. On exit 1, 2 or 4 report the one `codeo:` line and carry on unguarded.

**Check team RBAC.** Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/authz.sh" check skill release` before doing anything else (exits 0 immediately when `.codeo/config.json` has no `team` block). On non-zero exit, report its `authz:` line and stop — nothing else is done; the engineer's words do not lift a team RBAC refusal.

1. **Check environment (dev container vs. host home checkout) and preview pending fragments:**
   - Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/release.sh" --preview $ARGUMENTS` (passing any explicit `vX.Y.Z` or flags).
   - If the command exits non-zero (for example, not the `codeo` repo or empty `changelog.d/`), report its `codeo release:` line and stop cleanly.
   - If running inside a dev container or sandbox (`/.dockerenv`, `/run/.containerenv`, or `~/.codeo-sandbox`), print the preview output verbatim (pending fragments, suggested version, and the exact host `codeo release` command) and stop — end with the closing block. Do not mutate the repository or create a half-finished release PR.

2. **Confirm target version (host home checkout only):**
   - If `$ARGUMENTS` did not name `vX.Y.Z` (and there is no already-open `release/v*` PR to resume), present the pending `changelog.d/*.md` fragments and the suggested semver bump (`patch`/`minor`/`major`) and get explicit engineer confirmation on the target version before mutating anything.

3. **Pre-prepare docs & man-page refresh (unless `--skip-docs` or resuming an already-open release PR):**
   - Audit repo docs (`README.md`, `docs/`) and man pages (`templates/containers/.devcontainer/codeo.1`) following `${CLAUDE_PLUGIN_ROOT}/skills/docs/SKILL.md` (`docs` and `man` surfaces).
   - If any drift is found, show the full diff to the engineer and land approved edits through `/codeo:docs`'s normal `docs/refresh-*` pull request (merged into `main`) before cutting `release/vX.Y.Z`, so `tools/release.sh prepare` computes `SHA256SUMS` over the updated `codeo`/`codeo.1` and never conflicts with `docs-06`. If there is no drift, note it and continue.

4. **Run the shared release runner (`release.sh`) through pre-approval checks (showing live step progress):**
   - Pass `CODEO_PROGRESS=1` and never suppress stderr (`2>/dev/null`) so each numbered step (`[1/6]`..`[6/6]`), `--dry-run` test file counts, and live `codeo gate` progress stream while `release.sh` is running. Surface each step's progress to the engineer as the run advances instead of waiting silently until exit.
   - On `--dry-run`, run `CODEO_PROGRESS=1 bash "${CLAUDE_PLUGIN_ROOT}/scripts/release.sh" "$TAG" --dry-run [flags]` and report the full summary; nothing is mutated on `main`, tags, GitHub Releases, or the GitHub Wiki. Stop with the closing block.
   - On a live release, run `CODEO_PROGRESS=1 bash "${CLAUDE_PLUGIN_ROOT}/scripts/release.sh" "$TAG" --prepare-only [flags]` (which works non-interactively in Claude Code / `agy` shells without a TTY): it refreshes/checks pins (stopping for engineer input on `CHANGED under the same version` or `--accept-key`), runs pre-prepare docs/man checks, runs `tools/release.sh prepare "$TAG"`, verifies `SHA256SUMS`, pushes `release/$TAG` and opens the PR (no issue ceremony), runs full `codeo gate` validation (`--no-merge`, Linux + macOS suites), and prints the complete Release Summary (PR URL, Gate Results, Release Notes, `SHA256SUMS`, pin summary) without merging or publishing.
   - Present the complete Release Summary to the engineer and pause **once** for explicit engineer approval, providing the exact interactive host terminal command (`codeo release "$TAG"`) so the engineer confirms `[y/N]` on their own TTY. Never set `CODEO_RELEASE_CONFIRM` or bypass the interactive terminal gate.

5. **Post-approval merge, publish, verify, cleanup, and GitHub Wiki refresh:**
   - When the engineer runs `codeo release "$TAG"` on their interactive host terminal and confirms `[y/N]`, `release.sh` resumes the open, already-prepared PR, re-verifies `origin/main` and PR head did not move, merges the release PR (with status-check propagation retry), runs `tools/release.sh publish --verified-tree` from the merged commit for `vX.Y.Z` + GitHub Release (`SHA256SUMS`), verifies tag/release/downloaded `SHA256SUMS`/raw files, opens/gates/merges the follow-up `chore/pin-sha-$TAG` PR (via `tools/release.sh pin-sha`) under that same approval so `plugin.sha` on `main` equals the tag's commit, deletes `origin/release/$TAG` and `origin/chore/pin-sha-$TAG`, removes the clean release worktree, and fast-forwards `codeo-home`. If the pin PR fails to open, pass the gate, or merge, `release.sh` exits non-zero without reporting completion, and re-running `codeo release "$TAG"` completes the pin without republishing.
   - Once the engineer reports the publish is complete (or when `/codeo:release` is asked to finish post-publish), unless `--skip-docs` was passed and when `wiki.publish` is `true` in `.codeo/config.json`, run the GitHub Wiki refresh via `${CLAUDE_PLUGIN_ROOT}/skills/docs/SKILL.md` (`wiki` surface, steps 0–9), showing the full diff and pushing to the wiki repository only after explicit engineer confirmation (preserving `wiki.sh` confirmation and scratch-fingerprint safety guarantees).
   - Print host update next steps (`codeo update` on each host, and `codeo home --rebuild` if Dockerfiles changed).

## Closing block

End with `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`:

```
---
**Done:** <what this release run did — previewed inside container, dry-run validated, aborted, or published vX.Y.Z>
**Next goal:** <run `codeo release` on the host, update hosts with `codeo update`, or nothing further>
**Steps:**
1. <exact next command, e.g., `codeo update` on each host or `codeo release vX.Y.Z` on the host>
```

## Hand-off

- **Reads** `changelog.d/*.md`, `.codeo/config.json`, `.claude-plugin/plugin.json`, `tools/pins.sh`, `tools/release.sh`, `gate.sh`, and `wiki.sh`.
- **Writes** (on host only, after version confirmation and final approval) the `release/vX.Y.Z` worktree/PR, merged `main` commit, `vX.Y.Z` tag, GitHub Release, follow-up `chore/pin-sha-vX.Y.Z` PR pinning `plugin.sha`, and (on confirmation) GitHub Wiki.
- **Never touches** `.codeo/active`, any workflow dossier, or any GitHub issue/board card.

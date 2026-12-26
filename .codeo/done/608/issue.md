# Issue #608 — issue

## Outcome

Filed as #608 (https://github.com/kbajpai/codeo/issues/608) and updated to integrate `/codeo:docs` (#607) with every release.

- **Title:** Add `/codeo:release` skill and `codeo release` command for end-to-end releases with a single final approval
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: medium` — worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits.

## Questions Answered

- **Q1 (Target scope):** `codeo` repository only (refuse clearly elsewhere; generic project hooks out of scope).
- **Q2 (Final approval gate):** Single final approval before PR merge + tag + GitHub Release publish; all checks (pins, prepare, full `codeo gate --no-merge` Linux + macOS, `SHA256SUMS`) run first with zero mutation to `main` or tags.
- **Q3 (CLI vs. skill & container behavior):** Shared host-side runner invoked by both `codeo release` and `/codeo:release`; `/codeo:release` restricted strictly to the `home` role (via `role.sh` and `release.md` overlay); inside a dev container, preview `changelog.d/` + suggested version and print the host `codeo release` command without mutating the repo.
- **Q4 (Version & no-issue flow):** Inspect `changelog.d/*.md`, suggest semver, require engineer approval on version before preparing (refuse when empty); drop release-tracking issue ceremony completely.
- **Q5 (Post-publish & docs integration):** Auto-clean release worktree/branch and fast-forward `codeo-home`; integrate `/codeo:docs` (#607) on every release (docs & man-page refresh before checksums + GitHub Wiki refresh after publish with diff review & explicit confirmation, plus `--skip-docs` opt-out); keep `codeo update` on hosts out of scope (printed as next steps).

## Draft Body

### Description

Add a first-class `/codeo:release` plugin skill (for both Claude Code and `agy`, replacing the repo-local `.claude/skills/release/SKILL.md`) and a matching `codeo release` host CLI command that run the full `codeo` release workflow end-to-end without requiring a GitHub issue, integrating documentation/man-page/wiki refresh via `/codeo:docs` (`#607`) with every release and pausing for version confirmation and a single final engineer approval before merging and publishing the release.

### Motivation / Context

Cutting a release of `codeo` today requires jumping between a repo-local Claude-only skill (`.claude/skills/release/SKILL.md`), manual `tools/release.sh` invocations, manual `codeo gate` runs, separate wiki/doc refreshes, and optional release-tracking GitHub issues. Unifying the flow behind a shared host-side runner exposed via both `codeo release` and `/codeo:release` — with `/codeo:docs` (`#607`) integrated on every release — eliminates manual hand-offs while keeping every existing safety check (`pins.sh`, `release.sh prepare`, `SHA256SUMS`, full Linux + macOS `codeo gate`, and post-publish verification) and preserving explicit engineer approval before any mutation to `main`, tags, GitHub Releases, or the GitHub Wiki.

### Key Requirements

1. **Shared host-side release runner & `codeo release` CLI command:**
   - Add `codeo release` to `.devcontainer/codeo` (and its template, man page `codeo.1`, shell completions, and `--help`), delegating to a shared host-side release runner (mirroring `codeo gate` → `scripts/gate.sh`) with live `lib/ui.sh` progress.
   - Scoped to releasing the `codeo` repository itself; refuses clearly when invoked against another repository that does not publish codeo releases.
   - **No GitHub issue required:** drops the release-tracking issue ceremony (`Refs #<N>`, release issue comments/closing, board card moves).
   - **Version selection with approval:** inspects `changelog.d/*.md` (refusing when empty), recommends the next semver bump (`patch`/`minor`/`major`), and gets explicit engineer approval on the target version before preparing.
   - **Full pre-approval checks with zero mutation to `main` or tags:** cuts/uses a clean `release/vX.Y.Z` worktree off `origin/main`, runs `tools/pins.sh refresh && check` (stopping for engineer input on `CHANGED under the same version` or apt key fingerprint changes), runs `tools/release.sh prepare vX.Y.Z`, verifies `SHA256SUMS`, pushes and opens the `release/vX.Y.Z` PR, and runs full `codeo gate` validation without merging (`--no-merge`, Linux + macOS suites, `qc-verdict`, `containers`, `shellcheck`) plus release-notes verification.
   - **Single final engineer approval gate:** prints the complete release summary (PR URL, changelog notes, `SHA256SUMS`, gate results, any pin changes) and pauses **once** for explicit engineer approval (`[y/N]`). Declining leaves `main`, tags, and GitHub Releases untouched.
   - **Post-approval merge, publish, verify, and cleanup:** on approval, merges the release PR, tags `vX.Y.Z`, pushes the tag, creates the GitHub Release with `SHA256SUMS`, verifies the tag, release view, downloaded `SHA256SUMS`, and raw published files, then automatically deletes `origin/release/vX.Y.Z`, removes the clean release worktree, fast-forwards the host home checkout (`codeo-home`), and prints host update next steps (`codeo update`).
   - **Resumable & `--dry-run`:** re-running against an already-open `release/vX.Y.Z` PR (for example after fixing a failed test) resumes cleanly; `--dry-run` runs all checks and prints the summary without prompting or mutating `main`, tags, or GitHub Releases.

2. **Integrated documentation update via `/codeo:docs` (`#607`) on every release:**
   - Integrate the `/codeo:docs` workflow from `#607` into every release so docs (`docs/`, `README.md`), man pages (`codeo.1`), and the GitHub Wiki stay in sync with every shipped version (depends on `#607`).
   - **Docs & man pages:** check/refresh repo docs and man pages before preparing the release commit (or as part of the release prep before `SHA256SUMS` is computed), with engineer review of any drafted doc edits.
   - **GitHub Wiki:** after the release is published and verified (when `wiki.publish` is `true`), run the wiki refresh via `#607`, showing the full diff and pushing to `<repo>.wiki.git` only after explicit engineer confirmation (preserving `wiki.sh`'s confirmation and scratch-fingerprint safety guarantees).
   - Provide a clean opt-out (e.g., `--skip-docs`) when needed.

3. **First-class `/codeo:release` skill (`skills/release/SKILL.md`), restricted to `home`:**
   - Ship `/codeo:release` under `skills/release/SKILL.md` for both Claude Code and `agy`, replacing `.claude/skills/release/SKILL.md`.
   - **Home-only role guard:** restrict `/codeo:release` strictly to the `home` role via `.devcontainer/scripts/role.sh` and `.codeo/overlays/release.md` / `templates/containers/.codeo/overlays/release.md` (`role-guard` point). Runs outside the workflow lock (never reads or writes `.codeo/active`).
   - **Host home checkout vs. dev container:** on the host home checkout, drives the full end-to-end flow conversationally (version confirmation → docs/man-page check → prepare & gate checks → single final approval → merge/publish/verify/cleanup → wiki refresh). Inside a dev container (`/.dockerenv` or `/run/.containerenv`), previews `changelog.d/*.md` and the suggested version, stops cleanly without creating a half-finished release PR, and prints the exact host `codeo release` command.

4. **Docs, templates, and tests:**
   - Update `README.md`, `docs/release-checklist.md`, `docs/skills.md`, `docs/skills-inventory.md`, `docs/home-checkout.md`, `docs/extension-points.md`, `docs/handoff.md`, and `.devcontainer/README.md`; re-stamp and render container templates (`scripts/containers.sh --stamp && --force && --check`).
   - Add tests covering `codeo release` dispatch/help/completion, the release runner (no-issue flow, empty `changelog.d/` refusal, version confirmation, `--dry-run`, resumability, final approval abort vs. approve, non-codeo repo refusal, `#607` docs/wiki integration and `--skip-docs`, post-publish cleanup), `home`-only role guard, and inside-container hand-off.

### Acceptance Criteria

- [ ] `codeo release` runs end-to-end on the host with live progress without requiring a GitHub issue, executing pins refresh/check, `release.sh prepare`, PR creation, full `codeo gate` validation (`--no-merge`), a single final approval prompt, and (on approval) PR merge, tag/GitHub Release publish, verification, and worktree/branch/`codeo-home` cleanup.
- [ ] Every release integrates `/codeo:docs` (`#607`) to check/refresh repo docs and man pages before checksums and to refresh the GitHub Wiki (when `wiki.publish` is `true`, with full diff review and explicit push confirmation) after publishing, with an opt-out flag (e.g., `--skip-docs`).
- [ ] Declining the final approval (or passing `--dry-run`) leaves `main`, tags, GitHub Releases, and the GitHub Wiki untouched.
- [ ] Re-running `codeo release` or `/codeo:release` with an open `release/vX.Y.Z` PR resumes cleanly without duplicating work.
- [ ] Invoking `codeo release` in a repository that is not `codeo` fails cleanly with an explanatory error and touches nothing.
- [ ] `skills/release/SKILL.md` replaces `.claude/skills/release/SKILL.md` for both Claude Code and `agy`, is restricted to the `home` role by `role.sh` (refused in issue/stale/stray checkouts), and inside a dev container previews pending fragments and prints the host `codeo release` command without mutating the repo.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Generic release support for arbitrary adopter projects via `.codeo/config.json` `release.*` hooks (future follow-up).
- Automatically running `codeo update` on local or pool hosts after publishing (printed as next steps).
- Pushing GitHub Wiki updates or modifying repository docs without engineer review and explicit confirmation.
- Bypassing `codeo gate` checks or publishing without explicit engineer approval.

### Open Questions

For `/codeo:plan`:
- **Sequencing `/codeo:docs` (`#607`) inside releases:** Should repo-file doc/man-page updates land as a commit on `release/vX.Y.Z` before `tools/release.sh prepare` (so `SHA256SUMS` covers any updated `codeo.1` / `codeo`) or as a separate PR before the release branch, and how should plain-terminal `codeo release` vs. conversational `/codeo:release` invoke the docs/wiki refresh steps (including non-interactive/headless handling)?
- **Avoiding redundant full-suite runs:** `codeo gate run --no-merge` runs the full Linux + macOS test suites before the final approval prompt, while `tools/release.sh publish` today runs `tests/run.sh` a second time in a clean clone. How should `/codeo:plan` avoid running the ~15-minute suite twice while preserving proof that the exact merged commit on `origin/main` matches the gated tree and `SHA256SUMS`?
- **Post-approval merge under `codeo-gate` ruleset:** How should the post-approval merge step verify `origin/main` and the PR head did not move since validation and merge cleanly with the `codeo/gate` commit status?
- **Exact CLI flag surface:** Finalize the exact flags for `codeo release` (e.g., `[vX.Y.Z]`, `--dry-run`, `--date YYYY-MM-DD`, `--skip-pins`, `--skip-docs`) and whether non-interactive publish without a TTY is refused or gated on an explicit flag.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #608`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 608` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #608`. It prints the commands to run on the host. Run them there, then `codeo shell 608`.
3. **One command from the host.** Run `codeo go 608`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 608`, then `codeo shell 608`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 608 --sandbox`, then `codeo shell 608 --sandbox`. `codeo open 608` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #608` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.claude/skills/release/SKILL.md` (repo-local predecessor from `#537`)
- `tools/release.sh`, `tools/pins.sh`, `scripts/gate.sh`
- `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`
- `.devcontainer/scripts/role.sh`, `templates/containers/.codeo/overlays/`
- `docs/release-checklist.md`, `tests/release.test.sh`
- Depends on: `#607`
- Related: `#537`, `#598`, `#606`, `#607`

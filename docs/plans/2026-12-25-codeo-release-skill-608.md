# Implementation Plan: `/codeo:release` Skill & `codeo release` Command (`#608`)

## Decisions (Q1–Q4 Approved)

- **Q1 (`/codeo:docs` integration):** Conversational `/codeo:release` audits/refreshes repo docs and man pages via `/codeo:docs` (`docs man` surfaces) before `tools/release.sh prepare` (landing approved edits on `release/vX.Y.Z` so `SHA256SUMS` covers updated `codeo`/`codeo.1`) and runs `/codeo:docs wiki` after publish when `wiki.publish` is `true` (showing full diff + explicit publish confirmation). Plain-terminal `codeo release` checks docs/man hygiene (`tools/man-embed.sh --check`, `scripts/containers.sh --check`) before `prepare` and offers/prints `/codeo:docs wiki` after publish. `--skip-docs` skips both pre-prepare and post-publish docs/wiki steps.
- **Q2 (Avoiding duplicate ~15-min suite runs):** Add `--verified-tree <40-hex-sha>` to `tools/release.sh publish`. After `codeo gate run <PR> --no-merge` validates the release PR, `scripts/release.sh` computes the verified trial-merge tree SHA, merges on approval, verifies the merged commit's `HEAD^{tree}` equals that exact tree SHA, and invokes `tools/release.sh publish "$TAG" --commit "$MERGED_SHA" --verified-tree "$VERIFIED_TREE" --yes` (which fails closed if the tree differs, still verifies versions, `SHA256SUMS`, release notes, tag, and downloaded assets, and skips only the redundant `tests/run.sh`). Standalone `tools/release.sh publish vX.Y.Z` continues running full `tests/run.sh` by default.
- **Q3 (Post-approval merge under `codeo-gate`):** Re-fetch `origin`, confirm `origin/<base>` and `origin/release/vX.Y.Z` have not moved since validation, post `codeo/gate=success` commit status when effective `gate.mode == local`, squash-merge via REST API (`PUT repos/<owner>/<repo>/pulls/<PR>/merge` with `sha=<head_sha>`), fast-forward `codeo-home`, and delete `origin/release/vX.Y.Z`.
- **Q4 (CLI flags & non-TTY safety):** `codeo release [vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]`. Refuse to mutate/publish without an interactive TTY unless `--dry-run` or `--preview` (or test-only `CODEO_RELEASE_CONFIRM=1`) is given; never expose `--yes` on `codeo release` so final publish always requires live engineer approval.

## Changes

1. **`tools/release.sh`:**
   - Add `--verified-tree <40-hex-sha>` option to `publish` (validated as `^[0-9a-f]{40}$`), checking `git -C "$clone" rev-parse HEAD^{tree}` equals the passed SHA before skipping step 3 (`tests/run.sh`); fail closed with exit 1 on mismatch.
   - Add tests in `tests/release.test.sh` covering `--verified-tree` match, mismatch refusal, and invalid SHA usage error.
2. **`scripts/release.sh` (NEW shared host-side release runner):**
   - Repo-scoped guard: verifies `tools/release.sh`, `tools/pins.sh`, `.claude-plugin/plugin.json`, and `templates/containers.manifest` exist at project root (exits 1 cleanly in non-codeo repos without touching anything).
   - `--preview` mode & inside-container guard (`/.dockerenv`, `/run/.containerenv`, `~/.codeo-sandbox`): reads `changelog.d/*.md`, computes recommended next semver (`patch`/`minor`/`major`), prints pending fragments + suggested version + exact host `codeo release` command, and touches nothing.
   - Full host flow with `lib/ui.sh` live progress:
     1. Preflight (`git`, `gh`, `jq`, `curl`, `gh auth status`, `git fetch origin --tags`, repo guard, TTY check).
     2. Detect open `release/v*` PR for clean resumability OR inspect `changelog.d/*.md` (refuse when empty), recommend semver bump, confirm target version with engineer, verify tag absent locally and on `origin`.
     3. Create/attach release worktree `../codeo-release-$TAG` on `release/$TAG` off `origin/$base`.
     4. Run `tools/pins.sh refresh && check` (unless `--skip-pins` or resuming open PR), stopping clearly on `CHANGED under the same version` or apt key fingerprint change; commit Dockerfile updates if any.
     5. Pre-prepare docs/man check (unless `--skip-docs` or resuming open PR).
     6. Run `tools/release.sh prepare "$TAG" --date "$DATE"`, verify `SHA256SUMS`, commit `release $TAG`, push `release/$TAG`, and open release PR via GitHub REST API (no issue ceremony).
     7. Run `scripts/gate.sh run "$PR" --no-merge` (or `--dry-run` when `--dry-run` is set) and record validated `BASE_SHA`, `PR_HEAD_SHA`, and trial-merge `VERIFIED_TREE`.
     8. Print complete release summary (tag, PR URL, changelog notes, `SHA256SUMS`, gate result, pin summary). On `--dry-run`, exit 0 touching nothing. Otherwise prompt **once** (`[y/N]`) for final engineer approval.
     9. On approval: re-check `origin/$base` and `origin/release/$TAG` unchanged, post `codeo/gate=success` (when `gate.mode == local`), squash-merge PR pinning `sha=$PR_HEAD_SHA`, fetch `origin/$base`, verify merged tree matches `$VERIFIED_TREE`, invoke `tools/release.sh publish "$TAG" --commit "$MERGED_SHA" --verified-tree "$VERIFIED_TREE" --yes`, delete `origin/release/$TAG` if still present, fast-forward host home checkout, offer/print post-publish GitHub Wiki refresh (`wiki.publish == true`, unless `--skip-docs`), and print host update next steps (`codeo update`).
3. **Host CLI (`templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, completions, templates):**
   - Add `cmd_release` mirroring `cmd_gate`, `help_text release`, dispatch in `main`, bash/zsh completions, and `codeo.1` documentation under `.SS Maintenance`.
   - Embed via `bash tools/man-embed.sh` and sync via `bash scripts/containers.sh --stamp && --force && --check`.
4. **First-class `/codeo:release` skill & `home`-only role guard:**
   - Add `skills/release/SKILL.md` (Claude Code + `agy`, `release-01`..`release-05`, `<!-- point: release/role-guard -->`, home-only guard, inside-container preview hand-off, pre-prepare `/codeo:docs docs man` + post-publish `/codeo:docs wiki` integration with `--skip-docs`, single final approval gate).
   - Remove repo-local `.claude/skills/release/SKILL.md`.
   - Add `release` to `home` skills in `templates/containers/.devcontainer/scripts/role.sh` (and rendered `.devcontainer/scripts/role.sh`).
   - Add `.codeo/overlays/release.md` and `templates/containers/.codeo/overlays/release.md` (`## role-guard` with `role.sh --check release` + `home-sync.sh`).
   - Register `release	role-guard` in `lib/extension-points.tsv` and `docs/extension-points.md`.
5. **Docs, Inventories & Tests:**
   - Update `README.md`, `docs/release-checklist.md`, `docs/skills.md`, `docs/skills-inventory.md` (+ `tests/fixtures/skills-inventory.rules.sha256`), `docs/home-checkout.md`, `docs/handoff.md`, `docs/extension-points.md`, `.devcontainer/README.md`.
   - Update test pins (`tests/inventory.test.sh`, `tests/role.test.sh`, `tests/role-guard.test.sh`, `tests/home-sync-overlays.test.sh`, `tests/agy-cue.test.sh`, `tests/codeo-help.test.sh`, `tests/completion.test.sh`, `tests/manpage.test.sh`).
   - Add `tests/release-runner.test.sh` and `tests/release-skill.test.sh`, plus `--verified-tree` tests in `tests/release.test.sh` and `changelog.d/608.md`.

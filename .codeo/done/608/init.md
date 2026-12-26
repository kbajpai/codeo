# Issue #608 — init

| | |
|---|---|
| Issue | [#608](https://github.com/kbajpai/codeo/issues/608) — Add `/codeo:release` skill and `codeo release` command for end-to-end releases with a single final approval |
| Step | init |
| Branch | `feat/608-add-codeo-release-skill-codeo` |
| Owner | `kbajpai` |
| Base | `main` at `b72b9ea7802563f5dda1a2bc66a450dd525aee36` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/608-add-codeo-release-skill-codeo` off `main` at `b72b9ea7802563f5dda1a2bc66a450dd525aee36`.

## Questions

None.

## Outcome

- **Problem:** Cutting a `codeo` release currently spans a repo-local Claude-only skill (`.claude/skills/release/SKILL.md`), manual `tools/release.sh` calls, manual `codeo gate` runs, separate docs/wiki refreshes, and release-tracking issue ceremony. We want a unified, resumable, single-final-approval release workflow exposed as both `codeo release` (host CLI) and `/codeo:release` (home-only skill for Claude Code and `agy`), integrated with `/codeo:docs` (`#607`) on every release.
- **Acceptance Criteria:**
  - `codeo release` runs end-to-end on the host with live `lib/ui.sh` progress and no GitHub issue required: inspects `changelog.d/*.md` (refusing empty), gets version confirmation, runs `tools/pins.sh refresh && check`, integrates `/codeo:docs` (`#607`, opt-out via `--skip-docs`), prepares `release/vX.Y.Z` PR + `SHA256SUMS`, runs full `codeo gate` validation (`--no-merge`), pauses once for final approval, then merges, tags/publishes GitHub Release, verifies artifacts, cleans up worktree/branch/`codeo-home`, and offers GitHub Wiki refresh when `wiki.publish` is `true`.
  - Declining final approval or passing `--dry-run` leaves `main`, tags, GitHub Releases, and the GitHub Wiki untouched; re-running with an open `release/vX.Y.Z` PR resumes cleanly; invoking in a non-codeo repo fails cleanly and touches nothing.
  - `skills/release/SKILL.md` replaces `.claude/skills/release/SKILL.md` for Claude Code and `agy`, is restricted to the `home` role by `role.sh` (outside `.codeo/active`), and inside a dev container previews pending fragments + prints the exact host `codeo release` command without mutating the repo.
  - `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** Generic adopter-project `release.*` hooks; automatically running `codeo update` on hosts; mutating docs/wiki or publishing without explicit engineer confirmation; bypassing `codeo gate`.
- **Unresolved Questions (for `/codeo:plan`):**
  1. Sequencing `/codeo:docs` (`#607`) inside `release/vX.Y.Z` vs. separate pre-release PR and CLI vs. conversational skill handling.
  2. Avoiding redundant full ~15-min `tests/run.sh` runs between `codeo gate --no-merge` and `tools/release.sh publish` while preserving merged-tree integrity proof.
  3. Post-approval merge under `codeo-gate` ruleset (re-checking `origin/main` + PR head + `codeo/gate` commit status).
  4. Exact CLI flag surface and non-TTY behavior.
- **Branch:** `feat/608-add-codeo-release-skill-codeo` off `origin/main` (`b72b9ea7802563f5dda1a2bc66a450dd525aee36`).
- **Adopted Intake Dossier:** `.codeo/608/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch feat/608-add-codeo-release-skill-codeo off main at b72b9ea7802563f5dda1a2bc66a450dd525aee36 · cost: unavailable · time: unavailable

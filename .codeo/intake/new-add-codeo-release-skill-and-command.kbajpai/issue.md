# Issue Draft — issue

## Problem Statement

Cutting a release of `codeo` today requires jumping between a repo-local Claude-only skill (`.claude/skills/release/SKILL.md`), manual `tools/release.sh` invocations, manual `codeo gate` runs, and optional release-tracking GitHub issues. We want a first-class `/codeo:release` skill and matching `codeo release` host command that runs all existing release checks end-to-end without requiring a GitHub issue, stopping for version confirmation and a single final engineer approval before merging and publishing the release.

## Questions

### Q1 — Target scope: `codeo` itself vs. arbitrary adopted projects (ANSWERED)
- **Answer:** Scoped to the `codeo` repository itself (replaces `.claude/skills/release/SKILL.md`, refuses clearly in other repos that do not publish codeo releases). Generic adopter project release hooks are out of scope / follow-up.

### Q2 — Exact placement of the final engineer approval gate (ANSWERED)
- **Answer:** **(a) Single final approval before merge + publish.** Refresh/check pins → prepare release branch & PR → run full `codeo gate` validation (`--no-merge`, Linux + macOS, plus `SHA256SUMS` & changelog verification) → present complete release summary (PR, diff/changelog notes, checksums, gate results) → pause once for explicit engineer approval → on approval, merge PR → tag → push → create GitHub Release → verify → clean up. Zero mutation to `main` or tags before approval.

### Q3 — Split between `codeo release` (host CLI) and `/codeo:release` (skill) (OPEN — discussing recommendation)
- **Recommended architecture:**
  - One shared host-side release runner (mirroring how `codeo gate` wraps `scripts/gate.sh`) so both interfaces execute the exact same checks, progress UI, and resumable state machine with zero drift.
  - **`codeo release`** runs directly in a host terminal (interactive version confirmation + full checks + single final `[y/N]` approval + merge/publish/verify/cleanup, plus `--dry-run`).
  - **`/codeo:release`** (`skills/release/SKILL.md`, shipped for both Claude Code and `agy`, replacing `.claude/skills/release/SKILL.md`) runs outside the workflow lock from the **host home checkout**, driving the exact same flow conversationally (version confirmation in chat → checks → final approval in chat → merge/publish/verify/cleanup).
  - **Inside a dev container** (which lacks host gatekeeper SSH/Docker): Option 1 (recommended) previews `changelog.d/`, recommends the version, and prints the exact `codeo release` host command without half-starting a PR; Option 2 prepares/opens the PR and hands off to `codeo release` on the host to gate & publish.
  - Both resume cleanly if re-run after fixing a failed gate check on an existing `release/vX.Y.Z` PR.

### Q4 — Version selection and no-issue flow (ANSWERED)
- **Answer:** Inspect `changelog.d/*.md`, suggest the semver bump (`patch`/`minor`/`major`), and **get engineer approval on the version** before preparing (refuse when `changelog.d/` has no fragments). No GitHub issue required (drop release-tracking issue ceremony / `Refs #<N>`).

### Q5 — Post-publish actions and out-of-scope boundaries (ANSWERED)
- **Answer:** Automatically clean up the release worktree/branch and fast-forward `codeo-home` after publish verification succeeds. Running `codeo update` on hosts and refreshing docs/wiki (`/codeo:docs`, `#607`) stay out of scope and are printed as next steps.

## Notes

- Checked existing issues: no open duplicate (`#606`, `#607`, `#339` are open; `#537` was the closed predecessor that introduced repo-local `.claude/skills/release/SKILL.md`).
- Existing files: `.claude/skills/release/SKILL.md`, `tools/release.sh`, `tools/pins.sh`, `docs/release-checklist.md`.

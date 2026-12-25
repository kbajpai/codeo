# Issue Draft — issue

## Problem Statement

Cutting a release of `codeo` today requires jumping between a repo-local Claude-only skill (`.claude/skills/release/SKILL.md`), manual `tools/release.sh` invocations, manual `codeo gate` runs, and optional release-tracking GitHub issues. We want a first-class `/codeo:release` skill and matching `codeo release` host command that runs all existing release checks end-to-end without requiring a GitHub issue, stopping for a final engineer approval before publishing the release.

## Questions

### Q1 — Target scope: `codeo` itself vs. arbitrary adopted projects
Should `/codeo:release` and `codeo release` be scoped to releasing the `codeo` plugin/CLI repository itself (replacing `.claude/skills/release/SKILL.md` and wrapping `tools/pins.sh`, `tools/release.sh`, and `codeo gate`), or should it also support releasing arbitrary adopted projects via `.codeo/config.json` hooks?

### Q2 — Exact placement of the final engineer approval gate
Today a release has two mutating GitHub steps: (1) merging the `release/vX.Y.Z` PR onto `main` via `codeo gate`, and (2) tagging `vX.Y.Z`, pushing the tag, and creating the GitHub Release (`tools/release.sh publish`). Which approval shape do you want?
- **(a) Single approval before both merge & publish:** prepare PR, run full `codeo gate` validation (Linux + macOS, without merging yet), show the summary/diff/checksums, ask once `[y/N]`, and on yes merge PR → tag → push → create GitHub Release → verify.
- **(b) Single approval before publish only:** prepare PR, run `codeo gate` (which merges the release PR once all checks pass), run publish verification, show summary/checksums, ask once `[y/N]`, and on yes tag → push → create GitHub Release → verify.
- **(c) Something else?**

### Q3 — Split between `codeo release` (host CLI) and `/codeo:release` (skill)
Should `codeo release` be the primary host-side engine (usable directly in a terminal with live progress, `--dry-run`, and `[y/N]` approval), with `/codeo:release` (shipped in `skills/release/SKILL.md` for both Claude Code and `agy`, replacing `.claude/skills/release/SKILL.md`) driving the same workflow conversationally from the home checkout?

### Q4 — Version selection and optional issue link
When invoked bare (`codeo release` / `/codeo:release`), should it inspect `changelog.d/*.md`, suggest the semver bump (`patch`/`minor`/`major`), and refuse when `changelog.d/` has no fragments? Should release-tracking issues be dropped completely (never required), or allowed as an optional `--issue <N>`?

### Q5 — Post-publish actions and out-of-scope boundaries
After verifying the published tag, GitHub Release, and `SHA256SUMS`:
- Should it automatically clean up the release worktree/branch and fast-forward `codeo-home`?
- Should updating local/pool hosts (`codeo update`) and refreshing docs/wiki (`/codeo:docs`, #607) stay **out of scope** (printed as next steps) or be offered/run as part of `release`?

## Notes

- Checked existing issues: no open duplicate (`#606`, `#607`, `#339` are open; `#537` was the closed predecessor that introduced repo-local `.claude/skills/release/SKILL.md`).
- Existing files: `.claude/skills/release/SKILL.md`, `tools/release.sh`, `tools/pins.sh`, `docs/release-checklist.md`.

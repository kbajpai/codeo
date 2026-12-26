# Issue #608 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/608 |
| Branch | `feat/608-add-codeo-release-skill-codeo` |
| Plan | `docs/plans/2026-12-25-codeo-release-skill-608.md` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete (including QC Round 1 fixes B1–B7 and N1–N5) and verified against all targeted suites, `scripts/containers.sh --check`, and `tools/shellcheck.sh`. Next: full Linux suite, macOS Bash 3.2 suite on `studio.lan`, and QC Round 2 verification.

## Questions

None.

## Summary of changes

- **`tools/release.sh`**: added `--verified-tree <40-char-hex>` to `publish` so an upstream gated run can skip redundant `tests/run.sh` only when `HEAD^{tree}` in the clean clone matches that exact SHA (failing closed on mismatch; standalone `publish` still runs the full test suite).
- **`scripts/release.sh`** (new): shared host-side end-to-end release runner powering both `codeo release` and `/codeo:release` — checks `codeo` repo identity, supports `--preview` and read-only inside-container preview hand-off, inspects `changelog.d/` and suggests semver bump, resumes open `release/v*` PRs, refreshes/checks pins (`--skip-pins` skips), runs pre-prepare docs/man checks (`--skip-docs` skips), runs `tools/release.sh prepare`, verifies `SHA256SUMS`, pushes `release/vX.Y.Z` and opens the PR without requiring a release issue, runs `scripts/gate.sh run <PR> --no-merge`, displays the full release summary and pauses once for interactive `[y/N]` approval (no `--yes` flag; non-TTY refused unless `--dry-run`/`--preview`), then re-verifies refs (exit 3 on move), posts `codeo/gate=success` under local gate mode, squash-merges pinning `sha`, verifies merged tree matches gated tree, invokes `tools/release.sh publish --verified-tree`, cleans up remote branch/worktree/home checkout, hands off post-publish wiki refresh (`--skip-docs` skips), and prints host update commands.
- **`skills/release/SKILL.md`** (new) & **`.claude/skills/release/SKILL.md`** (removed): promoted `/codeo:release` to a first-class dual-engine (Claude + `agy`) home-only plugin skill with `release-01`..`release-05` rules, `<!-- point: release/role-guard -->`, pre-prepare `/codeo:docs` (`docs` & `man`) and post-publish `/codeo:docs wiki` integration, and container preview rule.
- **Role guard & overlays**: updated `.devcontainer/scripts/role.sh` (home-only `release`), added `.codeo/overlays/release.md` and `templates/containers/.codeo/overlays/release.md`, and registered `release/role-guard` in `lib/extension-points.tsv`.
- **Host CLI & man page**: added `codeo release` (`cmd_release`, `help_text release`, overview entry, `--date` in bash/zsh completions) to `templates/containers/.devcontainer/codeo` and `.SS Maintenance` / `.SH OPTIONS` / `CODEO_ROOT` entries to `templates/containers/.devcontainer/codeo.1`; embedded man page and stamped/rendered container templates via `tools/man-embed.sh` and `scripts/containers.sh --stamp && --force`.
- **Docs & inventories**: updated `README.md`, `.devcontainer/README.md`, `docs/release-checklist.md`, `docs/skills.md`, `docs/skills-inventory.md` (+ `tests/fixtures/skills-inventory.rules.sha256`), `docs/home-checkout.md`, `docs/handoff.md`, `docs/extension-points.md`, and added `changelog.d/608.md`.
- **Tests**: added `tests/release-runner.test.sh` (14 end-to-end cases) and `tests/release-skill.test.sh`, added `--verified-tree` and legacy-removal cases in `tests/release.test.sh`, and updated skill/CLI test pins (`tests/inventory.test.sh`, `tests/role.test.sh`, `tests/role-guard.test.sh`, `tests/home-sync-overlays.test.sh`, `tests/agy-cue.test.sh`, `tests/codeo-help.test.sh`, `tests/completion.test.sh`, `tests/manpage.test.sh`).

## Deviations from plan

None.

## Outcome

All tasks in `docs/plans/2026-12-25-codeo-release-skill-608.md` implemented and passing targeted verification (`containers.sh --check`, `tools/shellcheck.sh`, and all 17 targeted suites). Ready for `/codeo:qc`.

## Log

- 2026-12-26 — implemented: all tasks in docs/plans/2026-12-25-codeo-release-skill-608.md; targeted tests, shellcheck, and containers check passed · cost: unavailable · time: unavailable

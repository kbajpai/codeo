# Issue #609 — plan

| | |
|---|---|
| Issue | [#609](https://github.com/kbajpai/codeo/issues/609) — Bundle host CLI scripts in verified releases and read executable config/overlays from base branch |
| Branch | `feat/609-bundle-host-cli-scripts-verified` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-bundle-host-scripts-base-overlays-609.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-bundle-host-scripts-base-overlays-609.md`.

Decisions:

- Include `.devcontainer/codeo-worktree.sh` in `tools/release.sh` (`COVERED`), `install.sh` (`cli_paths`), and `templates/containers/.devcontainer/codeo` (`cmd_update`), with checksum verification against `SHA256SUMS` and graceful skip on older releases that omit it from `SHA256SUMS`.
- Parameterize `codeo-container.sh` (`CODEO_PROJECT_CODENAME`, `CODEO_BASE_BRANCH`, `CODEO_REPO_URL`) and `codeo-sandbox.sh` (`CODEO_PROJECT_CODENAME`, `CODEO_REPO_URL`) so `codeo` and `codeo-serve.sh` always execute the verified release-bundled scripts rather than downloading per-project copies from external repositories; remove `ensure_project_scripts` from `codeo-serve.sh`.
- Require explicit registration in `projects.json` (`codeo project add`) before CWD auto-detection triggers host script execution, reading `codename`/`repo`/`baseBranch` from `projects.json` (never trusting working-tree PR edits) while still permitting the built-in `codeo` repository checkout when its config and origin match.
- Read `.codeo/overlays/<skill>.md` in `scripts/overlay.sh` and `.environment.hooks.*`/`.hooks.onLeaseChange` in `scripts/intake.sh` from committed `origin/<baseBranch>` by default (resolving base branch via `origin/HEAD` first), with explicit developer opt-ins (`--allow-working-tree` / `CODEO_ALLOW_WORKING_TREE_OVERLAYS=1` and `CODEO_ALLOW_WORKING_TREE_HOOKS=1`).
- Make `scripts/doctor.sh` read-only by default (skipping `.suites[].preflight` unless `--run-probes` is passed, and skipping working-tree `.devcontainer/scripts/{home-launch,image-check}.sh` unless `--run-probes` is passed or their blob matches `origin/<baseBranch>`).
- Forbid `/` in `review.*.command` across `scripts/review.sh`, `scripts/doctor.sh`, and `scripts/gate.sh` (requiring bare executable names on `PATH`), and require user-local opt-in (`CODEO_CROSS_ENGINE` or `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/review.json`) instead of working-tree `review.crossEngine: true` in `lib/engine.sh`.

Documentation pages changed under `docs/`: `docs/configuration.md`, `docs/extension-points.md`, `docs/review-engine.md`, `docs/updating.md`, `docs/installing.md`.

### Footprint

```
files:      install.sh, tools/release.sh, templates/containers.manifest, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-worktree.sh, templates/containers/.sbx/codeo-sandbox.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo-container.sh, .devcontainer/codeo-serve.sh, .devcontainer/codeo-worktree.sh, .sbx/codeo-sandbox.sh, lib/engine.sh, scripts/overlay.sh, scripts/intake.sh, scripts/doctor.sh, scripts/review.sh, scripts/gate.sh, docs/configuration.md, docs/extension-points.md, docs/review-engine.md, docs/updating.md, docs/installing.md, docs/plans/2026-12-25-bundle-host-scripts-base-overlays-609.md, changelog.d/609.md, tests/env-allow.tsv, tests/install.test.sh, tests/release.test.sh, tests/containers.test.sh, tests/codeo-command.test.sh, tests/codeo-command-check.test.sh, tests/codeo-command-project.test.sh, tests/codeo-command-update.test.sh, tests/codeo-command-update-2.test.sh, tests/serve-multiproject.test.sh, tests/overlay.test.sh, tests/intake-lease.test.sh, tests/doctor.test.sh, tests/doctor-2.test.sh, tests/doctor-3.test.sh, tests/review.test.sh, tests/review-claude.test.sh, tests/review-pr.test.sh, tests/review-wiki.test.sh, tests/review-boundary.test.sh, tests/review-redact.test.sh, tests/review-security.test.sh, tests/agy-host-mode.test.sh, tests/agy-roles.test.sh, tests/agy-usage.test.sh, tests/owner.test.sh, tests/gate.test.sh, tests/wiki.test.sh, tests/cleanup.test.sh, tests/cleanup-skill.test.sh, tests/issue-start.test.sh, tests/devcontainer.test.sh, tests/script-progress.test.sh, tests/manpage.test.sh, tests/fixtures/codeo-command-lib.sh, tests/fixtures/doctor-lib.sh, tests/fixtures/gate-lib.sh, tests/fixtures/wiki-lib.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/2026-12-25-bundle-host-scripts-base-overlays-609.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

# Issue #608 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/608 |
| Branch | `feat/608-add-codeo-release-skill-codeo` |
| Updated | 2026-12-25 |

## Where this stands

Planned under approved defaults (`Q1–Q4`) and `/goal` execution. Plan saved at `docs/plans/2026-12-25-codeo-release-skill-608.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-codeo-release-skill-608.md`.

Decisions:

- **Q1:** Conversational `/codeo:release` integrates `/codeo:docs docs man` pre-prepare (on `release/vX.Y.Z` before `SHA256SUMS`) and `/codeo:docs wiki` post-publish; CLI `codeo release` runs docs/man checks pre-prepare and offers/prints `/codeo:docs wiki` post-publish (`--skip-docs` opts out).
- **Q2:** `tools/release.sh publish` gains `--verified-tree <40-hex-sha>` to skip redundant `tests/run.sh` only when the clean clone's `HEAD^{tree}` matches the gated trial-merge tree; standalone `publish` still runs full `tests/run.sh`.
- **Q3:** Post-approval merge re-verifies `origin/<base>` and PR head unchanged, posts `codeo/gate=success` when `gate.mode == local`, squash-merges pinning `sha`, then publishes and cleans up.
- **Q4:** `codeo release [vX.Y.Z] [--dry-run] [--date YYYY-MM-DD] [--skip-pins] [--skip-docs] [--preview]`; refuses non-TTY mutations unless `--dry-run`/`--preview`; no `--yes` flag on `codeo release`.

Documentation pages changed under `docs/`: `docs/release-checklist.md`, `docs/skills.md`, `docs/skills-inventory.md`, `docs/home-checkout.md`, `docs/handoff.md`, `docs/extension-points.md`.

### Footprint

```
files:      tools/release.sh, scripts/release.sh, skills/release/SKILL.md, .claude/skills/release/SKILL.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/scripts/role.sh, templates/containers/.codeo/overlays/release.md, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/scripts/role.sh, .codeo/overlays/release.md, templates/containers.manifest, lib/extension-points.tsv, README.md, .devcontainer/README.md, docs/release-checklist.md, docs/skills.md, docs/skills-inventory.md, docs/home-checkout.md, docs/handoff.md, docs/extension-points.md, docs/plans/2026-12-25-codeo-release-skill-608.md, tests/fixtures/skills-inventory.rules.sha256, tests/release.test.sh, tests/release-runner.test.sh, tests/release-skill.test.sh, tests/gnu-free.test.sh, tests/inventory.test.sh, tests/role.test.sh, tests/role-guard.test.sh, tests/home-sync-overlays.test.sh, tests/agy-cue.test.sh, tests/agy-host-mode.test.sh, tests/review-docs.test.sh, tests/env-allow.tsv, tests/codeo-help.test.sh, tests/completion.test.sh, tests/manpage.test.sh, changelog.d/608.md
wiki:       none
exclusive:  skill:release
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-codeo-release-skill-608.md (Q1–Q4 approved; lease skill:release held) · cost: unavailable · time: unavailable

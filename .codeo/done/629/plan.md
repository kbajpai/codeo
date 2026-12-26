# Issue #629 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/629 |
| Branch | `fix/629-codeo-rm-sandbox-hint-says` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-rm-sandbox-force-hint-629.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-rm-sandbox-force-hint-629.md`.

Decisions:

- Update the sandbox work-refusal `--force` hint in `cmd_rm()` (`templates/containers/.devcontainer/codeo`) to state that commits on its branches are kept in `$(home_dir)/$proj_codename-$n` and that uncommitted work, stashes and commits only on a detached HEAD are not — matching `codeo help rm` and `codeo.1` (already updated in `#606`).
- Re-stamp and render managed container templates via `scripts/containers.sh` so `.devcontainer/codeo` and `templates/containers.manifest` stay in sync.
- Update the verbatim quotes of the hint in `.devcontainer/README.md` and `.sbx/README.md` to match.
- Update existing sandbox hint assertions in `tests/codeo-command-rm.test.sh` (pinning the exact wording, stashes, and detached-HEAD commits) and add a README wording pin in `tests/readme.test.sh`.

Documentation pages changed under `docs/`: none (`.devcontainer/README.md` and `.sbx/README.md` updated).

### Footprint

```
files:      templates/containers/.devcontainer/codeo, .devcontainer/codeo, templates/containers.manifest, .devcontainer/README.md, .sbx/README.md, tests/codeo-command-rm.test.sh, tests/readme.test.sh, changelog.d/629.md, docs/plans/2026-12-25-rm-sandbox-force-hint-629.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-rm-sandbox-force-hint-629.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

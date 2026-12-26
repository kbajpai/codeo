# Issue #632 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/632 |
| Branch | `docs/632-man-page-help-tab-completion` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-manpage-help-completion-632.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-manpage-help-completion-632.md`.

Decisions:

- Fix `comp_values()` in `templates/containers/.devcontainer/codeo` to allow an optional single-spaced argument placeholder before the two-space description column, and add `gate` to `comp_single_value()`, so `codeo gate <Tab>` offers all eight `scripts/gate.sh` subcommands (`run`, `next`, `watch`, `queue`, `unqueue`, `status`, `settings`, `config`) in both bash and zsh.
- Address every #606 `qc.md` gap (F25–F30) in `templates/containers/.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo`: add `DOCKER_HOST`, document `serve hosts` `STATUS` values and `CODEO_POOL_TIMEOUT`'s `timeout` status, remove the stray `)` in `EXIT STATUS` `4`, add preflight and Docker infrastructure causes to `EXIT STATUS` `4`, note another registered project's codename in the `CODEO_HOME` default, and restore `"otherwise"` in `home` and `issue` `CODEO_CONTEXT` help texts.
- Add `sync` to the controller-only verbs in `.devcontainer/README.md` (preserving the shared roles sentence checked by `tests/codeo-help.test.sh`) and `docs/troubleshooting.md`.
- Install `mandoc` in `.github/workflows/ci.yml` (`shard` job) and make `tests/manpage.test.sh` fail instead of skipping when `CI` is set and `mandoc` is absent, while failing on any `mandoc -T lint` warning.
- Re-embed the man page via `tools/man-embed.sh`, re-stamp and render container templates via `scripts/containers.sh`, add regression tests across `tests/completion.test.sh`, `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, and `tests/ci-workflow.test.sh`, and add `changelog.d/632.md`.

Documentation pages changed under `docs/`: `docs/troubleshooting.md`, `docs/plans/2026-12-25-manpage-help-completion-632.md`.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers.manifest, .devcontainer/README.md, docs/troubleshooting.md, .github/workflows/ci.yml, tests/completion.test.sh, tests/manpage.test.sh, tests/codeo-help.test.sh, tests/ci-workflow.test.sh, changelog.d/632.md, docs/plans/2026-12-25-manpage-help-completion-632.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-manpage-help-completion-632.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

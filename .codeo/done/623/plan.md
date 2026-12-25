# Issue #623 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/623 |
| Branch | `fix/623-codeo-rm-container-removes-pool` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-pool-kind-flag-623.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-pool-kind-flag-623.md`.

Decisions:

- Gate the `holder_kind == worktree` fallback on `-z "$kind_flag"` in both `pool_run()` and `cmd_open()` inside `templates/containers/.devcontainer/codeo`, so explicit `--container` / `--runtime container` is preserved for `rm`, `shell`, `open`, and `done` while unflagged and `--worktree` keep existing behavior.
- Update `shell`, `open`, `rm`, and `done` help texts and `templates/containers/.devcontainer/codeo.1`, embed via `tools/man-embed.sh`, and re-stamp/render via `scripts/containers.sh`.
- Add end-to-end pool tests in `tests/worktree-pool.test.sh` (also exercised on macOS via `tests/mac-check.sh`) covering only-worktree, both-container-and-worktree, `rm` (with/without `--force`, `--runtime container`), `shell`, `open`, `done`, unflagged, and `--worktree`.

Documentation pages changed under `docs/`: none.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers.manifest, tests/worktree-pool.test.sh, changelog.d/623.md, docs/plans/2026-12-25-pool-kind-flag-623.md
wiki:       none
exclusive:  none
sequenced:  beside #607 — templates/containers.manifest (re-stamp if #607 merges first)
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-pool-kind-flag-623.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

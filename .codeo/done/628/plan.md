# Issue #628 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/628 |
| Branch | `fix/628-codeo-list-silently-drops-worktree` |
| Updated | 2026-12-25 |

## Where this stands

Planned. Plan saved at `docs/plans/2026-12-25-list-worktree-failure-628.md`. Next: implement with TDD. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-list-worktree-failure-628.md`.

Decisions:

- Capture `codeo-worktree.sh` stderr separately via `mktemp` (with signal-safe cleanup restoring `prog_trap_default` and a `2>&1` fallback if `mktemp` is unavailable) in `cmd_list()` inside `templates/containers/.devcontainer/codeo`, so successful stdout rows are never polluted by stray stderr while failures report the script's own reason via `warn_listing "worktrees"` and set `failed=1`.
- Treat `wt_failed=1` as active for the missing-programs check (`((wt_active || wt_failed))`) so worktree listing errors are reported rather than masked by `"neither docker nor sbx is installed"` when neither is present, while preserving that error when `codeo-worktree.sh` succeeds with no worktrees.
- Emit `warn_listing "worktrees"` and set `failed=1` before `--pool-rows` returns and before `sbx` listing, so container, volume, sandbox, and pool rows still print and both normal and `--pool-rows` modes exit 1 on failure.
- Update `help_text list`, `cmd_list` comments, and `templates/containers/.devcontainer/codeo.1` to remove the old `"a failure to list worktrees is silent"` text and include worktrees in `EXIT STATUS`, embed via `tools/man-embed.sh`, and stamp/render via `scripts/containers.sh`.
- Add unit tests in `tests/codeo-command.test.sh` and end-to-end real-script tests in `tests/worktree-pool.test.sh`, plus `changelog.d/628.md`.

Documentation pages changed under `docs/`: none (only plan doc in `docs/plans/`; CLI help and `codeo.1` updated).

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers.manifest, tests/codeo-command.test.sh, tests/worktree-pool.test.sh, changelog.d/628.md, docs/plans/2026-12-25-list-worktree-failure-628.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-list-worktree-failure-628.md · cost: unavailable · time: unavailable

# Issue (new) — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Drafting. Reproduced on `main` 08abfd8 with a stub `codeo-pool.sh` whose holder lookup answers `spark worktree`:

- `codeo rm 5 --container` runs `run --runtime worktree spark rm 5`
- `codeo rm 5 --container --force` runs `run --runtime worktree spark rm 5 --force`
- `codeo shell 5 --container` runs `run --runtime worktree spark shell 5`

Cause: `pool_run` in `.devcontainer/codeo` passes `--runtime worktree` when the kind flag is `worktree` or the holder's kind is `worktree`, so an explicit `--container` is overridden. Not tried against a real pool host. From triage 2026-12-25 Q1 (#606 `implement.md`). No open issue covers it.

## Questions

### Q1 — What should `rm <N> --container` do when the pool holder reports a worktree?

**Why it matters:** decides the main acceptance criterion.
**Options:** send `--container` to the pool host, so it removes only a container there, and fails with "nothing to remove" when it has none (recommended) · refuse on the controller, remove nothing, and name `--worktree`.

**Answer:**

### Q2 — Does the issue cover `shell` and `open` too?

**Why it matters:** `shell --container` is overridden the same way; it opens the wrong workspace but deletes nothing.
**Options:** every command that takes the kind flag (recommended) · `rm` only.

**Answer:**

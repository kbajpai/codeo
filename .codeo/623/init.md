# Issue #623 — init

| Field | Value |
|---|---|
| Issue | [#623](https://github.com/kbajpai/codeo/issues/623) — `` `codeo rm --container` removes a pool host's worktree, unsaved work too with `--force` `` |
| Step | init |
| Branch | `fix/623-codeo-rm-container-removes-pool` |
| Owner | `kbajpai` |
| Base | `main` at `08abfd8396627898cfddc80a59ba39d6b3cc0d70` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/623-codeo-rm-container-removes-pool` off `main` at `08abfd8396627898cfddc80a59ba39d6b3cc0d70`.

## Questions

None.

## Outcome

- **Problem:** When a pool host holds an issue's worktree, `codeo` overrides an explicit `--container` / `--runtime container` flag and acts on the worktree instead — so `codeo rm <N> --container` (and `--force`) deletes a worktree and unsaved work, and `codeo shell`/`open <N> --container` similarly take the worktree path.
- **Acceptance Criteria:**
  - Explicit `--container` / `--runtime container` is honored across `rm`, `shell`, and `open` regardless of what kind the pool holder lookup reports.
  - With only a worktree on the pool host, `codeo rm <N> --container` (with or without `--force`) fails without removing the worktree; with both a container and a worktree, it removes only the container.
  - `codeo shell <N> --container` never opens a worktree shell, and `codeo open <N> --container` never opens a pool host's worktree (reports that the container cannot be opened there).
  - Unflagged and `--worktree` invocations behave as before; tests cover the flag against a holder of the opposite kind; `codeo(1)` man page and help texts reflect the corrected behavior.
- **Out of Scope:** Adding `open` support for containers on pool hosts; fixing other flags dropped on remote pool `start` (`--rebuild`, `--allow-privileged`, `--engine`, `--verbose`).
- **Unresolved Questions:** None.
- **Branch:** `fix/623-codeo-rm-container-removes-pool` off `origin/main` (`08abfd8396627898cfddc80a59ba39d6b3cc0d70`).
- **Adopted Intake Dossier:** `.codeo/623/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/623-codeo-rm-container-removes-pool off main at 08abfd8396627898cfddc80a59ba39d6b3cc0d70 · cost: codeo 1.9.0 · 6m · gemini-4-neon-high 31k in + 1.5M cached / 8k out · · time: model 0m27s · tools 0m31s · network 0m23s · engineer 4m13s · idle 0m00s · wall 5m34s · on unrecorded

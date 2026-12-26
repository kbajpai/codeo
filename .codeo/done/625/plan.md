# Issue #625 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/625 |
| Branch | `fix/625-starting-pool-host-silently-drops` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-pool-start-flags-625.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-pool-start-flags-625.md`.

Decisions:

- Over direct SSH (`codeo issue` -> `codeo-pool.sh start`), forward `--engine <engine>` (the resolved engine in effect), `--rebuild`, `--allow-privileged`, and `--verbose` (including `CODEO_VERBOSE=1`) to the pool worker's `codeo issue` command; detect exit status 2 from an older worker `codeo` and fail with a clear message naming the host and advising `codeo update`.
- Over the host service (`.devcontainer/scripts/home-launch.sh` -> `codeo-serve.sh request`), extend `start` and `start-worktree` to accept optional `[--engine claude|agy]` and `[--verbose]` after `<N> <branch> [<project>]`, passing `CODEO_HOST_MODE` and `CODEO_VERBOSE=1` into `codeo-container.sh` / `codeo-worktree.sh` while preserving backward compatibility for older clients and refusing `--rebuild` and `--allow-privileged` (no loosening of privileged opt-in, #610).
- In `home-launch.sh`, resolve the effective engine (`--engine` > `CODEO_HOST_MODE` > `ANTIGRAVITY_AGENT`/`ANTIGRAVITY_CONVERSATION_ID` > `claude`), forward `--engine` and `--verbose`, refuse `--allow-privileged` and `--rebuild` explicitly, and report a clear host-named refusal when an older `codeo-serve.sh` rejects the start flags.
- In `codeo go` (`go_start_container`), pass `--engine "$engine"` and `--verbose` (when `verbose_on`) to `home-launch.sh start`, and when `--allow-privileged` is set for a container, probe `home-launch.sh ping` so local fallback still works without a service while an active host service refuses clearly naming the host(s).
- Update help texts, `codeo.1`, `.devcontainer/README.md`, and `docs/quickstart.md`; re-embed `codeo.1` and stamp/render templates.

Documentation pages changed under `docs/`: `docs/quickstart.md` (and `docs/plans/2026-12-25-pool-start-flags-625.md`).

### Footprint

```
files:      templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo.1, .devcontainer/scripts/home-launch.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo, .devcontainer/codeo-serve.sh, .devcontainer/codeo.1, .devcontainer/README.md, docs/quickstart.md, templates/containers.manifest, tests/codeo-pool.test.sh, tests/home-launch.test.sh, tests/serve.test.sh, tests/serve-multiproject.test.sh, tests/worktree-pool.test.sh, tests/codeo-command-go-done-serve.test.sh, changelog.d/625.md, docs/plans/2026-12-25-pool-start-flags-625.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-pool-start-flags-625.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

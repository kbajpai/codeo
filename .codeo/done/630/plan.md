# Issue #630 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/630 |
| Branch | `fix/630-leftovers-container-runtime-work-sidecars` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-container-runtime-leftovers-630.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-container-runtime-leftovers-630.md`.

Decisions:

- Add an idempotent `cleanup_started_compose` helper in `templates/containers/.devcontainer/codeo-container.sh` invoked on `ensure_clone` failures (clone failure and branch mismatch), `docker_step`, `docker run` failure, `run_start` failure, and non-zero `EXIT` trap so no newly started Compose sidecar container or network survives a failed start (detaching/removing the newly created issue container first so Compose can remove `${name}_default`), while keeping non-Compose behavior unchanged.
- Use case-insensitive `owner_matches "$cv_owner" "$owner"` in `apply_container_runtime` cache volume reuse so `--rebuild --override` on another owner's container reuses `$override_owner`'s cache volume consistently with `check_volume` and image reuse, while still refusing unlabelled, third-owner, or wrong-repo cache volumes.
- Replace the Compose v2 `^${name}-` name-prefix guess in `templates/containers/.devcontainer/codeo` (`cmd_rm` / `rm_compose_sidecars`) with a pure-Bash check for other containers in `resolve_ps_out` followed by a `label=com.docker.compose.project=$name` query when no cached compose file exists, and teach `rm_stubs` in `tests/fixtures/codeo-command-lib.sh` to honor that filter.
- Re-stamp and render container templates via `scripts/containers.sh`, add test coverage for all three fixes in `tests/container-runtime.test.sh`, and add `changelog.d/630.md`.

Documentation pages changed under `docs/`: none.

### Footprint

```
files:      templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo, templates/containers.manifest, tests/container-runtime.test.sh, tests/fixtures/codeo-command-lib.sh, changelog.d/630.md, docs/plans/2026-12-25-container-runtime-leftovers-630.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-container-runtime-leftovers-630.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

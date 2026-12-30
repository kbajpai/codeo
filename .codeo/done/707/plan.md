# Issue #707 — plan

| | |
|---|---|
| Issue | [#707](https://github.com/kbajpai/codeo/issues/707) |
| Branch | `feat/707-feat-pool-gate-surface-codeo` |
| Updated | 2026-12-29 |

## Where this stands

Plan written, footprint verified with zero overlaps, and ready for `/codeo:implement`.

## Questions

None.

## Outcome

- **Plan file:** `docs/plans/2026-12-29-707-pool-rotation-and-gate-host-visibility.md`
- **Shape:** Scoped executable implementation plan under `docs/plans/`.
- **Key decisions:**
  1. Surface `home-launch: spilling over to local...` and `pool: spilling over to local...` in `go_notices` (gated on `go_host == local`) so non-`--verbose` `codeo go` prints spillover reasons on stderr without duplicating `--verbose` output or leaking notices when a primary worker is picked.
  2. Persist `codeo-pool.sh pick` round-robin cursor atomically in `$(serve_home)/pool-pick.cursor` (no new undocumented env var), breaking `(cover, cprio, cscore)` ties in rotated index order for both single pick and `--all` while keeping `--host` untouched.
  3. Extend `gate.run` with optional single-line `linux_host=`, `linux_fallback=`, and `mac_host=` fields and display `codeo gate: active linux host: ...` / `codeo gate: active mac host: ...` lines in `cmd_status` without altering the existing `codeo gate: lock: busy: ...` or `first failure:` formats; append `on <lhost>` to live Linux progress lines alongside `[done/total]`; add sanitized/redacted `- linux host:` and `- mac host:` bullets to `proof_comment`.
- **Documentation updated:** `docs/gate.md`, `templates/containers/.devcontainer/codeo.1` (and embedded man page/help texts in `codeo` and `codeo-pool.sh`).

### Footprint

```
files: templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo-pool.sh, .devcontainer/codeo.1, scripts/gate.sh, docs/gate.md, tests/codeo-command-go-done-serve.test.sh, tests/pool-scheduling.test.sh, tests/gate-linux.test.sh, tests/gate.test.sh, changelog.d/707.md, docs/plans/2026-12-29-707-pool-rotation-and-gate-host-visibility.md
wiki: none
exclusive: none
sequenced: none
```

## Log

- 2026-12-29 — planned: docs/plans/2026-12-29-707-pool-rotation-and-gate-host-visibility.md (engineering optional skills unavailable) · cost: unavailable · time: unavailable

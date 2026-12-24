# Issue #591 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/591 |
| Branch | `feat/591-phase-1-make-codeo-host` |
| Updated | 2026-12-24 |

## Where this stands

Plan written and committed to `docs/plans/591-multi-project-host-cli.md`. Proceeding directly to implementation under `/goal`.

## Questions

None — all scope and architectural decisions were settled during `/codeo:issue` (Q1–Q3) and confirmed by the engineer.

## Notes

- Footprint checked via `inflight.sh`: no other workflows in flight, no active leases.
- Files touched: `scripts/codeo-init.sh`, `templates/containers/.devcontainer/{codeo,codeo.1,codeo-serve.sh,codeo-pool.sh}`, `.devcontainer/scripts/home-launch.sh`, `templates/containers.manifest`, rendered `.devcontainer/*`, `tests/*`, `docs/*`, `changelog.d/591-multi-project-host-cli.md`.

## Outcome

- **Plan:** `docs/plans/591-multi-project-host-cli.md`
- **Footprint:** host CLI, host service/pool templates, `home-launch.sh`, `codeo-init.sh`, tests, and docs.
- **Leases required:** none.

## Log

- 2026-12-24 — plan drafted and committed for #591 · cost: codeo 1.8.0 · time: unavailable

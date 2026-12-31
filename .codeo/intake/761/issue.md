# Issue #761 — issue

| | |
|---|---|
| Issue | `#761` |
| URL | https://github.com/kbajpai/codeo/issues/761 |
| Updated | 2026-12-31 |

## Where this stands

Filed as [#761](https://github.com/kbajpai/codeo/issues/761) and moved to Backlog on the project board.

## Questions

No open questions — both defects were confirmed against `.devcontainer/codeo` (`home_pick`, `resolve_name`, `go_start_container`) and live `codeo list` state on `linux.lan` (`codeo 1.15.0`).

## Notes

- **Title:** `fix(go): home_pick misses legacy owner-slug home containers and go fallback reports host: local`
- **Issue Type:** none (user-owned repository has no Issue Types)
- **Labels:** `bug`, `priority: medium`
- **Priority:** `medium` — worth doing; `codeo go --host <worker>` still starts the container on the requested worker (`codeo shell <N>` connects to it) and rebuilding the home container avoids the fallback, so there is a workaround.

## Outcome

Filed on `kbajpai/codeo` as [#761](https://github.com/kbajpai/codeo/issues/761) with labels `bug`, `priority: medium`, start section filled with `#761`, and placed in Backlog on the project board.

## Log

- 2026-12-31 — Phase 1 root-cause investigation confirmed `home_pick` skips `legacy_owner_slug` and `go_start_container` fallback leaves `go_host=local`; full draft recorded for review gate · cost: unavailable · time: unavailable
- 2026-12-31 — Approved by engineer; filed as #761 (https://github.com/kbajpai/codeo/issues/761), start section patched, intake dossier renamed to 761 · cost: unavailable · time: unavailable

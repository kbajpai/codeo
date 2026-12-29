# Issue #705 — plan

| | |
|---|---|
| Issue | [#705](https://github.com/kbajpai/codeo/issues/705) — fix(gate): the Mac worker discards standard error after the first suite |
| Branch | `fix/705-fix-gate-mac-worker-discards` |
| Updated | 2026-12-29 |

## Where this stands

Plan written and committed at `docs/plans/705-gate-mac-stderr.md`. Ready for `/codeo:implement`.

## Questions

None.

## Notes

- No overlap with other in-flight workflows.

## Outcome

- **Plan file:** `docs/plans/705-gate-mac-stderr.md`
- **Shape:** Scoped implementation plan under `docs/plans/`.
- **Decision:** Replace all seven `exec 8>&- 2> /dev/null || true` statements in `scripts/gate-mac.sh` with `exec 8>&- || true` so closing FD 8 never redirects FD 2 to `/dev/null`. Rejected wrapping in `{ exec 8>&-; } 2>/dev/null` as unnecessary since bash 4.3+ silently closes already-closed FDs with exit 0.
- **Documentation pages moved:** None (restores expected diagnostic output).

### Footprint

```
files: scripts/gate-mac.sh, tests/gate-mac.test.sh, changelog.d/705.md, docs/plans/705-gate-mac-stderr.md
wiki: none
exclusive: none
sequenced: none
```

## Log

- 2026-12-29 — planned: docs/plans/705-gate-mac-stderr.md · cost: unavailable · time: unavailable

# Issue #718 — plan

| | |
|---|---|
| Issue | [#718](https://github.com/kbajpai/codeo/issues/718) |
| Branch | `fix/718-fix-gate-shellcheck-suite-no` |
| Updated | 2026-12-29 |

## Where this stands

Plan written, footprint verified with zero overlaps, and ready for `/codeo:implement`.

## Questions

None.

## Outcome

- **Plan file:** `docs/plans/2026-12-29-718-enforce-shellcheck-pin.md`
- **Shape:** Scoped executable implementation plan under `docs/plans/`.
- **Key decisions:** Enforce the pinned `shellcheck` version inside `.codeo/config.json`'s `shellcheck` container suite `.test` command via `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` (keeping `"runner": "container"`, `"build": "true"`, no host `"preflight"`, and no change to shipped templates or the pinned version `0.11.0`). Cover with a behavioral test in `tests/shellcheck.test.sh` that fails on current `main`, update `CONTRIBUTING.md`, and verify on both x86_64 and aarch64.
- **Documentation updated:** `CONTRIBUTING.md`.

### Footprint

```
files: .codeo/config.json, tests/shellcheck.test.sh, CONTRIBUTING.md, changelog.d/718.md, docs/plans/2026-12-29-718-enforce-shellcheck-pin.md
wiki: none
exclusive: none
sequenced: none
```

## Log

- 2026-12-29 — planned: docs/plans/2026-12-29-718-enforce-shellcheck-pin.md (engineering optional skills unavailable) · cost: unavailable · time: unavailable

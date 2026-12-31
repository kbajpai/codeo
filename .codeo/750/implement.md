# Issue #750 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/750 |
| Branch | `feat/750-chore-workflow-single-pass-hardening` |
| Updated | 2026-12-31 |

## Where this stands

All tasks implemented and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- Added concise root `AGENTS.md` and `CLAUDE.md` Pass-1 guides aligned with `CONTRIBUTING.md`.
- Added step `6a` fast mechanical pre-flight (`dossier-check.sh`, `overlap.sh --outside`, conditional `containers.sh --check`) in `skills/implement/SKILL.md` while preserving `implement-09`.
- Added explicit full-suite contention guard for independent reviewers in `skills/qc/SKILL.md` step 7.
- Updated `docs/skills.md`, added assertions to `tests/implement-skill.test.sh` and `tests/qc-skill.test.sh`, and added `changelog.d/750.md`.

## Outcome

Implemented all planned tasks for `#750`. Ready for `/codeo:qc`.

## Log

- 2026-12-31 — implemented #750 AGENTS.md, CLAUDE.md, implement pre-flight, qc reviewer guard, docs, and tests · cost: unavailable · time: unavailable

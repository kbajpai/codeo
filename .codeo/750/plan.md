# Issue #750 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/750 |
| Branch | `feat/750-chore-workflow-single-pass-hardening` |
| Updated | 2026-12-31 |

## Where this stands

Plan written and ready for `/codeo:implement`. Exclusive leases `skill:implement` and `skill:qc` are held.

## Questions

None. All scope choices were answered during `/codeo:issue` intake (Q1–Q3).

## Notes

- No `<!-- rule: ... -->` markers are added or modified, so `docs/skills-inventory.md` and `tests/fixtures/skills-inventory.rules.sha256` remain unchanged.

## Outcome

Plan: `docs/plans/2026-12-31-750-single-pass-workflow-hardening.md` (one pull request, four tasks).

**Decided.** Add concise root `AGENTS.md` and `CLAUDE.md` for `kbajpai/codeo` only; add step `6a` fast mechanical pre-flight (`dossier-check.sh`, `overlap.sh --outside`, conditional `containers.sh --check`) in `skills/implement/SKILL.md` while preserving `implement-09`; add explicit full-suite contention guard to `skills/qc/SKILL.md` step 7; update `docs/skills.md`, `tests/implement-skill.test.sh`, `tests/qc-skill.test.sh`, and `changelog.d/750.md`.

**Documentation.** Update `docs/skills.md` (`## implement` and `## qc`) and add `changelog.d/750.md`.

### Footprint

```
files:      AGENTS.md, CLAUDE.md, skills/implement/SKILL.md, skills/qc/SKILL.md, docs/skills.md, tests/implement-skill.test.sh, tests/qc-skill.test.sh, changelog.d/750.md, docs/plans/2026-12-31-750-single-pass-workflow-hardening.md
wiki:       none
exclusive:  skill:implement, skill:qc
sequenced:  none
```

## Log

- 2026-12-31 — planned: docs/plans/2026-12-31-750-single-pass-workflow-hardening.md · cost: unavailable · time: unavailable

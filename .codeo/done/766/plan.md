# Issue #766 — plan

| | |
|---|---|
| Issue | #766 |
| Branch | `feat/766-feat-meta-improve-host-agy-diagnostics` |
| Step | plan |
| Status | complete |

## Where this stands

Plan written to `docs/plans/2027-01-02-766-meta-host-agy-diagnostics-and-cli.md` and footprint checked against in-flight workflows (none).

## Questions

None.

## Notes

- Checked `inflight.sh --except 766`: no other workflow in flight.
- Declares `exclusive: skill:meta` because this change edits `skills/meta/SKILL.md` and `tests/meta-skill.test.sh`.

## Outcome

Plan: `docs/plans/2027-01-02-766-meta-host-agy-diagnostics-and-cli.md` (four tasks: `scripts/meta.sh` host/agy diagnostics; `skills/meta/SKILL.md` + `docs/skills.md`; `codeo meta` CLI subcommand + `codeo.1` + template sync; tests and `changelog.d/766.md`).

### Footprint

```
files:      scripts/meta.sh, skills/meta/SKILL.md, docs/skills.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, tests/env-allow.tsv, tests/meta.test.sh, tests/meta-skill.test.sh, tests/codeo-meta-cli.test.sh, tests/codeo-help.test.sh, tests/manpage.test.sh, changelog.d/766.md, docs/plans/2027-01-02-766-meta-host-agy-diagnostics-and-cli.md
wiki:       none
exclusive:  skill:meta
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-766-meta-host-agy-diagnostics-and-cli.md · cost: codeo 1.15.0 · 3m · gemini-4-neon-high 25k in + 1.5M cached / 4k out · time: model 0m35s · tools 0m10s · network 0m20s · engineer 0m00s · idle 1m55s · wall 3m00s · on unrecorded

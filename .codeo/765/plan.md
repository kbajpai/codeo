# Issue #765 — plan

| | |
|---|---|
| Issue | #765 |
| Branch | `feat/765-feat-doctor-add-host-readiness` |
| Step | plan |
| Status | complete |

## Where this stands

Plan written to `docs/plans/2027-01-02-765-doctor-host-readiness-and-cli.md` and footprint checked against in-flight workflows (none).

## Questions

None.

## Notes

- Checked `inflight.sh --except 765`: no other workflow in flight.
- Documentation updates included for `docs/skills.md`, `docs/troubleshooting.md`, and `templates/containers/.devcontainer/codeo.1`.

## Outcome

Plan: `docs/plans/2027-01-02-765-doctor-host-readiness-and-cli.md` (three tasks: four host readiness checks in `scripts/doctor.sh`; `codeo doctor` CLI subcommand + `codeo.1` + template sync; docs, tests, and `changelog.d/765.md`).

### Footprint

```
files:      scripts/doctor.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, docs/skills.md, docs/troubleshooting.md, tests/fixtures/doctor-lib.sh, tests/doctor.test.sh, tests/doctor-3.test.sh, tests/codeo-doctor-cli.test.sh, tests/codeo-help.test.sh, tests/manpage.test.sh, tests/readme.test.sh, changelog.d/765.md, docs/plans/2027-01-02-765-doctor-host-readiness-and-cli.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-765-doctor-host-readiness-and-cli.md · cost: codeo 1.15.0 · 97m · gemini-4-neon-high 515k in + 45.8M cached / 133k out · gemini-helium-tiered-xhigh 386k in + 5.6M cached / 97k out ·  · time: model 13m45s · tools 12m15s · network 4m30s · engineer 0m00s · idle 66m44s · wall 97m14s · on unrecorded

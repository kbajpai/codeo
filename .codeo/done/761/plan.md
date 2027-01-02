# Issue #761 — plan

| | |
|---|---|
| Issue | #761 |
| Branch | `fix/761-fix-go-home-pick-misses` |
| Step | plan |
| Status | complete |

## Where this stands

Plan written to `docs/plans/2027-01-02-761-go-home-pick-and-fallback-host.md` and footprint checked against in-flight workflows (none).

## Questions

None.

## Notes

- Checked `inflight.sh --except 761`: no other workflow in flight.
- No documentation pages under `docs/` move (`templates/containers/.devcontainer/codeo.1` internal env list and `changelog.d/761.md` updated).

## Outcome

Plan: `docs/plans/2027-01-02-761-go-home-pick-and-fallback-host.md` (two tasks: update `home_pick`, `cmd_issue`, `go_start_container`, `cmd_go`, and `codeo.1` + sync container templates; add regression tests in `tests/codeo-command-go-done-serve.test.sh` and `changelog.d/761.md`).

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, tests/codeo-command-go-done-serve.test.sh, tests/codeo-help.test.sh, changelog.d/761.md, docs/plans/2027-01-02-761-go-home-pick-and-fallback-host.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-761-go-home-pick-and-fallback-host.md · cost: codeo 1.15.0 · 38m · gemini-4-neon-high 268k in + 15.9M cached / 70k out · gemini-helium-tiered-xhigh 144k in + 2.2M cached / 49k out ·  · time: model 6m55s · tools 6m28s · network 2m01s · engineer 0m00s · idle 22m35s · wall 37m59s · on unrecorded

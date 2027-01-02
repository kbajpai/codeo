# Issue #787 — plan

| | |
|---|---|
| Issue | #787 |
| Branch | `fix/787-fix-doctor-codeo-doctor-codeo` |
| Owner | kbajpai |
| Step | plan |
| Status | complete |

## Where this stands

Plan written to `docs/plans/2027-01-02-787-doctor-meta-edge-cases.md` and footprint checked against in-flight workflows. Ready for `/codeo:implement`.

## Questions

None.

## Notes

- Checked `scripts/inflight.sh --except 787`:
  - Overlap with `#785` (`fix/785-fix-pool-callers-worker-s`) on `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo`, and `templates/containers.manifest`. Proceeding in parallel and coordinating at merge time — whichever PR merges second will sync/re-stamp against `origin/main` before merging.
  - `#786` (init) and `#788` (close, `scripts/release.sh`) have no file overlap.

## Outcome

Plan: `docs/plans/2027-01-02-787-doctor-meta-edge-cases.md` (four tasks: `scripts/doctor.sh` `tools`/`codeo-cli` fixes; `abs_path_env CODEO_ROOT always` in `templates/containers/.devcontainer/codeo` + template sync; `scripts/meta.sh` `ANTIGRAVITY_*`, `jq`-less JSON parser, and invalid `CODEO_HOST_MODE` reporting; automated test coverage and `changelog.d/787.md`).

### Footprint

```
files:      scripts/doctor.sh, scripts/meta.sh, templates/containers/.devcontainer/codeo, templates/containers.manifest, .devcontainer/codeo, tests/doctor-3.test.sh, tests/meta.test.sh, tests/codeo-doctor-cli.test.sh, tests/codeo-meta-cli.test.sh, tests/release-runner.test.sh, changelog.d/787.md, docs/plans/2027-01-02-787-doctor-meta-edge-cases.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-787-doctor-meta-edge-cases.md · cost: codeo 1.16.0 · 5m · time: model 1m30s · tools 0m45s · network 0m20s · engineer 0m00s · idle 0m00s · wall 2m35s · on linux-x86_64

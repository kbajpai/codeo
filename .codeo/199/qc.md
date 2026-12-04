# Issue #199 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` |
| Updated | 2026-12-04 |

## Where this stands

Done: role check (allowed), lock verified, sync with `main` (the branch already contains `origin/main` at `160e4b7`), overlap check. Waiting on Q1 before the build, the suites, the criteria and the review run. Next: answer Q1, then re-run `/codeo:qc`.

## Questions

### Q1 — New overlap with #267 since the plan step

**Why it matters:** `overlap.sh 199` reports pairs with #267 (`feat/267-host-service-that-starts-issue`, assignee kbajpai, step: plan (working)) that no dossier names yet. #267's branch now also changes these files that this branch's footprint covers:

```
267	templates/containers/.codeo/overlays/cleanup.md
267	templates/containers/.devcontainer/Dockerfile
267	templates/containers/.devcontainer/codeo
267	templates/containers/.devcontainer/codeo-container.sh
267	templates/containers/.devcontainer/codeo-serve.sh
267	templates/containers/.devcontainer/codeo.1
267	templates/containers/.sbx/codeo-sandbox.sh
267	tests/cmd-mode.test.sh
267	tests/containers.test.sh
267	tests/host-launch.test.sh
```

Plan Q7 already settled *proceed and coordinate* with #267 for `templates/containers/**`, `tests/codeo-command.test.sh` and the rendered copies. Of these files, this branch changes `codeo`, `codeo-container.sh`, `codeo.1`, `codeo-sandbox.sh`, `cleanup.md` and the three tests. It does not change `Dockerfile` or `codeo-serve.sh`, which only fall under its `templates/containers/.devcontainer/**` glob.

**Options:**
- (a) proceed and coordinate: the same as Q7. Whoever merges second merges the base branch, resolves the conflicts in the launcher, the CLI and the three tests, and re-runs `bash scripts/containers.sh --stamp`.
- (b) sequence after #267
- (c) re-scope

**Recommendation:** (a). #267 is still at the plan step, this branch is built, and Q7 already chose to proceed for the same workflow.

**Answer:**

## Notes

- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths). No shared environment, no invariants file, no wiki module, and no overlay rules (`invariants-extra` and `wiki-rules` exit 3).
- `overlap.sh --outside 199` prints `tests/cleanup-skill.test.sh`, `tests/containers.test.sh` and `tests/host-launch.test.sh`: files outside the plan's footprint. This is a first-round plan, so the gap is not blocking by rule. It will be classified in the round.

## Outcome

_Pending_

## Log

- 2026-12-04 — Q1 raised (overlap with #267) · cost: codeo 1.0.14 · 1m · opus-5-5 174k in + 790k cached / 4k out

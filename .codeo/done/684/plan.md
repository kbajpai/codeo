# Issue #684 — plan

| | |
|---|---|
| Issue | [#684](https://github.com/kbajpai/codeo/issues/684) — fix(serve): codeo issue ignores the pool's implicit fallback default for the controller |
| Branch | `fix/684-fix-serve-codeo-issue-ignores` |
| Updated | 2026-12-27 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Existing pools with workers in `pool.conf` and no `controller_role` or `priority` in `serve.conf` will now auto-dispatch `codeo issue <N>` to pool workers without requiring any config edit; docs (`.devcontainer/README.md`, `codeo.1`, `codeo issue --help`) and `changelog.d/684.md` explicitly note this change and how to opt out (`codeo serve set local --active`, `controller_role=active`, `priority <= 10`, or `--host local`).
- `CODEO_ISSUE_QUIET_POOL_NOTE` (passed by `codeo go`'s local fallback after `home-launch.sh` fails) continues to keep `cmd_issue` local so `codeo go` does not re-enter the pool.

## Outcome

Plan: `docs/plans/684-codeo-issue-controller-fallback-default.md`.

**Decisions.**
- Add `pool_has_workers` and `controller_is_fallback` helpers in `templates/containers/.devcontainer/codeo` matching `codeo-pool.sh`'s `pool_lines`, `conf_value` (first-match), `effective_priority`, and `tier_label` so `codeo issue` and `codeo serve hosts` always agree.
- Treat `local` as fallback whenever `serve_role == controller` and `pool_has_workers` is true unless `serve.conf` sets `controller_role=active` (without `priority > 10`) or `priority <= 10` (without `controller_role=fallback`), or `--host local` / `CODEO_ISSUE_QUIET_POOL_NOTE` is supplied.
- Keep the local-start pool note (`codeo: note: starting on this machine; codeo go <N> or /codeo:init starts it on a pool host`) only when the controller is explicitly kept active (`controller_role=active` or `priority <= 10`) with workers in `pool.conf` and no `--host`/`--caps`.
- Replace the legacy `#405` local-start default test in `tests/codeo-command.test.sh` and expand `tests/pool-scheduling.test.sh` to verify all acceptance criteria and end-to-end agreement between `codeo serve hosts` and `codeo issue`.

**Rejected.** Writing `controller_role=fallback` in `codeo serve add` instead of aligning `codeo issue`'s default (rejected in Q1 of `.codeo/684/issue.md`); adding a `/codeo:doctor` hint for `gate.linuxMode=off` (out of scope per Q2 of `.codeo/684/issue.md`); changing `codeo-pool.sh` scheduling logic (already implements the right default).

**Documentation.** `templates/containers/.devcontainer/codeo` (`issue` help text), `templates/containers/.devcontainer/codeo.1` (rendered to `.devcontainer/codeo.1`), `.devcontainer/README.md`, `changelog.d/684.md`, and `docs/plans/684-codeo-issue-controller-fallback-default.md`.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/fixtures/codeo-command-lib.sh, tests/codeo-command.test.sh, tests/pool-scheduling.test.sh, changelog.d/684.md, docs/plans/684-codeo-issue-controller-fallback-default.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/684-codeo-issue-controller-fallback-default.md · cost: unavailable

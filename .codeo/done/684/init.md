# Issue #684 — init

| | |
|---|---|
| Issue | [#684](https://github.com/kbajpai/codeo/issues/684) — fix(serve): codeo issue ignores the pool's implicit fallback default for the controller |
| Step | init |
| Branch | `fix/684-fix-serve-codeo-issue-ignores` |
| Owner | `kbajpai` |
| Base | `main` at `84f8ef83e7469888e673a23967f58b8d83e92085` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/684-fix-serve-codeo-issue-ignores` off `main` at `84f8ef83e7469888e673a23967f58b8d83e92085`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** On a controller with workers in `pool.conf` and no `controller_role` in `serve.conf`, the pool treats the controller as a fallback host, but `codeo issue <N>` starts the issue on the controller anyway. The two read the default differently:  - `.devcontainer/codeo-pool.sh` (`effective_priority`) gives `local` priority 100, tier `fallback`, whenever the pool has workers. - `.devcontainer/codeo` (`cmd_issue`) goes to the pool only when `serve.conf` has `controller_role=fallback` or a priority above 10.
- **Acceptance Criteria:**
  - [ ] With workers and no `controller_role` or priority, `codeo issue <N>` dispatches to a worker.
  - [ ] With `controller_role=active`, or with `--host local`, it starts on the controller.
  - [ ] With no workers, it starts on the controller.
  - [ ] `codeo serve hosts` and `codeo issue` agree on the controller's role in each case above.
  - [ ] Tests cover these cases, replacing the one that expects a local start by default, and the docs describe the default.
- **Out of Scope:** - A `/codeo:doctor` hint about Linux workers with `gate.linuxMode` off. - Changing how auto-dispatch ranks workers.
- **Unresolved Questions:** None.
- **Branch:** `fix/684-fix-serve-codeo-issue-ignores` off `origin/main` (`84f8ef83e7469888e673a23967f58b8d83e92085`).
- **Adopted Intake Dossier:** `.codeo/684/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch fix/684-fix-serve-codeo-issue-ignores off main at 84f8ef83e7469888e673a23967f58b8d83e92085 · cost: unavailable · time: unavailable

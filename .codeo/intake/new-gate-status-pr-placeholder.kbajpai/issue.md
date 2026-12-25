# Issue — gate status shows PR #- for a next/watch run

## Notes

- Evidence: the engineer's `codeo gate status` output (`PR #-`) and `pstree` (`gate.sh next`, trial-633) on 2026-12-25; code read in `scripts/gate.sh`.
- No duplicate found by issue search.

## Draft (awaiting approval)

Title: `codeo gate status` shows `PR #-` for a `gate next` or `watch` run
Labels: bug, priority: low (display only; the number can be read from the running terminal)

### Description

`codeo gate status` shows `PR #-` for a run started by `codeo gate next` (or `watch`), in place of the PR number being validated:

```
codeo gate: lock: busy: PR #-, phase: tests (164/165) + mac (27/27), pid 2036754, since 2026-12-25T22:04:55Z
```

`cmd_next` takes the lock with `-` as a placeholder. Once it has picked a PR it writes the number to `gate.run`, but the run's own PR variable stays `-`, so the next phase update writes `-` back. `gate_lock_take`'s busy message reads the same file.

### Motivation / Context

When a run is slow or stuck, the status line does not say which PR it is on. It has to be worked out from the running terminal or the process tree.

### Key Requirements

- Once a run has picked its PR, `gate status` and the busy message name that PR for the rest of the run.
- Before a PR is picked, the output does not look like a PR number.

### Acceptance Criteria

- [ ] While `gate next` validates PR N, `gate status` shows `PR #N` in every phase.
- [ ] A second gate command refused during that run reports `busy: PR #N`.
- [ ] A test covers the status of a `next` run after at least one phase update.

### Out of Scope

- The hung `tests/script-progress.test.sh` run in which this was noticed.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `scripts/gate.sh`: `cmd_next`, `gate_lock_take`, `gate_run_write`, `cmd_status`.

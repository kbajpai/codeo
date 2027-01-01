# Issue #758 — issue

## Questions

None open. Filing was chosen at triage 2026-12-31 (second run), "as suggested".

## Draft

**Title:** fix(update): --check can refresh a git index, and an interrupted run loses cleanup errors

**Labels:** bug, priority: low (polish)

### Description

Two small faults in `codeo update`:

- The controller's own `--check` runs `git status` in the home checkout without `GIT_OPTIONAL_LOCKS=0`, so git may refresh that index, although `codeo help update` says `--check` writes nothing.
- When INT or TERM arrives during a worker call, stderr is still redirected to `/dev/null` as the run exits, so anything the EXIT trap reports is lost.

Both were found in #745 QC.

### Motivation / Context

The help promises more than the code does, and a failed cleanup after Ctrl-C goes unseen.

### Key Requirements

- `--check` takes no optional git lock in any checkout it reads.
- Errors from cleanup after an interrupt reach stderr.

### Acceptance Criteria

- [ ] After `codeo update --check`, the home checkout's `.git/index` is unchanged.
- [ ] A cleanup error written during an INT or TERM exit appears on stderr.

### Out of Scope

- Worker result reporting (filed separately).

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

- #745; `.codeo/done/745/qc.md` F34, F36
- `.devcontainer/codeo`: `upd_sync_homes`, `upd_remote`

Filed 2026-12-31 as #758; approved by the engineer.

# Issue #757 — issue

## Questions

None open. Filing was chosen at triage 2026-12-31 (second run), "as suggested".

## Draft

**Title:** fix(update): a pool update can report a worker updated when it was not

**Labels:** bug, priority: medium (limited effect; the worker can be updated by hand)

### Description

A pool update from the controller can report a worker as updated when it was not fully updated:

- The controller runs the worker's `codeo update` with `-q`, which drops the notes for a failed home checkout sync and for completions that were not updated. The run exits 0, so the worker counts as updated.
- The new version is assumed from exit 0 and never read back. If the first version check prints no version, the line reads `codeo v? → <tag>` and counts as updated.
- The remote command puts `~/.local/bin` and the Homebrew paths ahead of the login `PATH`, so on a worker with two installs it can update a different `codeo` from the one in use.

`docs/updating.md` also says a worker's error output follows its line after a success unless `-q` is given, but the silenced notes never reach it.

Found by reading the code and by the #745 QC reviews; not tried on a real worker.

### Motivation / Context

A pool can be left partly stale while the summary says it is up to date.

### Key Requirements

- A worker's failed update step is visible on the controller, under `-q` too.
- A worker is reported updated only when the version it then reports is the requested one.
- The `codeo` that is updated is the one the worker's pool scripts run.
- The documentation says what the controller actually shows.
- Workers on older releases keep working; what they cannot report is documented.

### Acceptance Criteria

- [ ] A failed home checkout sync or completion update on a worker is shown on the controller.
- [ ] A worker whose version after the update is not the requested tag is not counted as updated.
- [ ] On a worker with two installs, the one the pool scripts use is updated.
- [ ] `docs/updating.md` matches the behaviour, including for older workers.

### Out of Scope

- `--check` and interrupt handling (filed separately).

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

- #745; `.codeo/done/745/qc.md` F26, F28, F29, F33
- `.devcontainer/codeo`: `upd_worker`, `upd_remote`, `upd_note`

Filed 2026-12-31 as #757; approved by the engineer.

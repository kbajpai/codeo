# Issue #746 — issue

## Questions

None open. Scope was answered in triage 2026-12-31 (Q1, Q2, Q6: "as suggested").

## Draft

Title: fix(ui): remaining spinner stops can hang and ticks can busy-loop
Labels: bug, priority: medium

### Description

Two patterns that #733 dealt with in `lib/ui.sh` remain elsewhere.

1. Four spinner stops send `SIGTERM` and then block in `wait`: `inst_spin_stop` (`install.sh`), `prog_spin_stop` (`.devcontainer/codeo`), `pool_spin_stop` (`.devcontainer/codeo-pool.sh`) and `cap_spin_stop` (`.devcontainer/codeo-container.sh`), with their copies under `templates/containers/`. Their scripts trap `TERM`, so a signal that arrives while the spinner subshell is starting may be dropped and the command would hang. Not reproduced.
2. Spinner ticks use `read -t <tick> <> <(:)` without checking that the read waited: `scripts/gate.sh` (lines 453 and 713), `scripts/release.sh` (185 and 262), `install.sh` (488) and `.devcontainer/codeo` (413). Where reopening `<(:)` is refused (macOS/BSD) the loop may spin. Not reproduced; only the line matches were checked, and some of these are fallbacks (`install.sh:488` runs only without `sleep`).

The comment at `lib/ui.sh:93` also names only Bash 5.2, while the review of #733 reported the hang on 5.3.9 and 4.4.12 too.

### Key Requirements

- Stopping a spinner always returns and leaves no child process behind.
- A tick waits for its interval even when the timed read is refused.

### Acceptance Criteria

- [ ] Each of the four spinner stops returns when its spinner does not respond to `SIGTERM`, shown by a test.
- [ ] After each stop, the spinner and its children are gone.
- [ ] No listed tick can busy-loop when reopening `<(:)` is refused; a site that cannot reach that state is recorded as such.
- [ ] The `lib/ui.sh` comment does not limit the hang to Bash 5.2.
- [ ] The existing test suites pass.

### Out of Scope

- `ui_spin_stop` (#733) and `gate_prog_spin_stop` (#711), already fixed.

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

- #733, its dossier under `.codeo/done/733/`

## Outcome

Filed as #746 (https://github.com/kbajpai/codeo/issues/746), approved by the engineer.

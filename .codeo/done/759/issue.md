# Issue #759 — issue

## Questions

None open. Filing was chosen at triage 2026-12-31 (second run), "as suggested".

## Draft

**Title:** test(update): run and record the pool update on real workers and macOS

**Labels:** chore, priority: medium (worth doing; limited effect)

### Description

Updating pool workers from the controller (#745) has only been tested with `ssh` stubbed. It has not been run and recorded against a real worker, or under macOS Bash 3.2.

### Motivation / Context

The feature shipped in v1.15.0 and changes other machines.

### Key Requirements

- Run it on the real pool, with a macOS worker included, and record what was seen.
- Run it from a macOS controller, where the time limit may fall back to the Bash watchdog.

### Acceptance Criteria

- [ ] `codeo update --check` and `codeo update` across the pool are recorded on this issue with their output.
- [ ] `codeo update --host <worker>` is recorded on this issue.
- [ ] A run from a macOS controller under `/bin/bash` 3.2 is recorded, or the reason it does not apply.
- [ ] Each failure found has its own issue.

### Out of Scope

- The pool rotation and VS Code checks in #339.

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

- #745; `.codeo/done/745/implement.md`

Filed 2026-12-31 as #759; approved by the engineer.

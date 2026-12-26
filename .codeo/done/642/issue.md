# Issue #642 — issue

## Questions

None: the failure reproduces.

## Notes

- 2026-12-26 — filed on the engineer's words "Go ahead & file them". The container-runtime failure on PR #640 got no issue: commit 70811d7d in that PR appears to fix it.

## Draft

### Description

`tests/init.test.sh` fails whenever the caller's environment selects the `agy` engine. `an_unattended_run_adopts_another_project` expects `doctor` to fail exactly `plugin-pin`, `plugin-allow` and five `ruleset` rows. In agy mode there is also `fail superpowers`, because the test's scratch `HOME` holds no agy plugin.

**Steps to reproduce** (main at ab7bce75):

1. `bash tests/init.test.sh` passes.
2. `CODEO_HOST_MODE=agy bash tests/init.test.sh` fails.
3. `ANTIGRAVITY_AGENT=1 bash tests/init.test.sh` fails the same way.

**Seen at the gate:** the first `codeo gate next` run on PR #639 failed on this case, with `doctor` printing the agy install command. A second run of the same base and head passed.

**Open question:** what selected agy in that first gate run has not been established.

### Motivation / Context

A false failure can block a `codeo gate` run.

### Acceptance Criteria
- [ ] `tests/init.test.sh` passes with `CODEO_HOST_MODE=agy` set by the caller.
- [ ] `tests/init.test.sh` passes with `ANTIGRAVITY_AGENT=1` set by the caller.

### Out of Scope

- The same kind of leak through git configuration variables, covered by #624.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #642`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 642` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #642`. It prints the commands to run on the host. Run them there, then `codeo shell 642`.
3. **One command from the host.** Run `codeo go 642`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 642`, then `codeo shell 642`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 642 --sandbox`, then `codeo shell 642 --sandbox`. `codeo open 642` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #642` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `tests/init.test.sh:77-92`
- `lib/engine.sh` (`codeo_host_mode`)
- `scripts/doctor.sh:1379-1395`
- PR #639

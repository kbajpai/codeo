# Issue #570 — issue

## Questions

None: the engineer's triage answers (2026-12-23) settle the scope.

## Draft

Title: Quiet output can hide the real reason a start failed

### Description

Two places where quiet output (#556) leaves the user without the real reason for a failure.

1. In `.devcontainer/codeo-container.sh`, `docker rm -f`, `docker volume create` and `docker exec … chown` run after a build has filled the captured log, with no `die` of their own. When one fails, its error prints first and the captured build log is dumped after it, so the last line is a BuildKit line and a host-service start reports it as the reason (`serve: failed: #12 …`).
2. In `.devcontainer/scripts/devcontainer-start.sh`, the TODO after `plugins.sh` (line 184) says "fix what it printed". Under a launcher that output is captured, and when `plugins.sh` fails without a `plugins:` line (a `set -e` abort, a raw `claude plugin` or `jq` error) the message it refers to is not shown. Line 308 (`window-title.sh`) has the same wording; it runs only when `CODEO_CMD_MODE` is unset, where no launcher captures the output.

Found by reading the code; neither failure has been reproduced.

### Key Requirements

- A failure of any of the three docker commands ends with its own reason as the last line, as the troubleshooting page says.
- A "did not finish" TODO never points the user at output that was hidden. Lines 184 and 308 are both checked.
- Templates under `templates/containers/` stay in step with the installed files.

### Acceptance Criteria

- [ ] With `docker rm -f`, `docker volume create` or the `chown` exec stubbed to fail after a build, the last stderr line names that step, not a BuildKit line.
- [ ] A quiet launcher start where `plugins.sh` fails without a `plugins:` line shows its error, or the TODO says how to see it.
- [ ] The `window-title.sh` TODO is accurate wherever it can print.

### Out of Scope

- The other quiet-output polish notes from #556.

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

- #556, `qc.md` findings H7 and H4.

## Log

- 2026-12-23 — drafted from triage, at the review gate
- 2026-12-23 — approved and filed as #570

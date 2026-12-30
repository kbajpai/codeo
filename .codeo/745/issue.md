# Issue #745 — issue

## Questions

### Q1 — Does a plain `codeo update` on the controller update the workers?

**Why it matters:** it changes what an existing command does on every controller. **Options:** (a) yes, by default · (b) only with a new flag, such as `--all`. **Suggested:** (a), as the request reads; `--host local` (Q2) is then the way to update only this machine.

**Answer:**
(a) yes, by default.

### Q2 — What does `--host <name>` update?

**Why it matters:** it decides whether the controller changes too. **Options:** (a) only the named host, with `local` meaning this machine · (b) the named host and the controller. **Suggested:** (a), matching how `codeo go --host` names one target.

**Answer:**
(a) only the named host; `local` means this machine. Without `--version`, `--host <worker>` installs the controller's current version.

### Q3 — Which version do the workers get?

**Why it matters:** a worker can be ahead of the controller, or a release can land mid-run. **Options:** (a) the release the controller is updated to, or the one `--version` names, even if that moves a worker back · (b) each worker takes the latest release itself. **Suggested:** (a), so the pool ends on one version.

**Answer:**
(a) the controller's release, or the one `--version` names.

### Q4 — What happens when a worker is unreachable or its update fails?

**Why it matters:** it sets the exit status scripts see. **Options:** (a) carry on with the others, keep the controller's update, name each failed worker and exit non-zero · (b) the same, but only a warning and exit 0. **Suggested:** (a).

**Answer:**
(a) carry on, name each failure, exit non-zero.

## Notes

Request (engineer's words): "Can enhance the codeo update command so that when it is run on controller, all workers also get update with one command? Or if host paramter is provided that that host is updated?"

- Today `codeo update` acts on one machine. On a controller, `upd_drift_summary` (`.devcontainer/codeo`) reads each worker's version over the engineer's own SSH login and prints "pool worker(s) behind ...; run codeo update on each".
- `codeo update` has no `--host` option.
- No duplicate found. #406 (closed) put updating remote workers out of scope as a possible follow-up.
- Assumed unless the engineer objects: `--check` covers the workers and stays read-only; `-q` and `--cli-only` apply to them too; running it on a worker updates only that worker.

- Engineer accepted the assumptions and added: reject `--host <unknown>` anywhere and `--host <remote>` on a worker or unconfigured host; `--check` reports update-available if any targeted host is behind.

## Draft

Title: feat(update): update pool workers from the controller, or one host with --host
Labels: enhancement, priority: medium (worth doing; running codeo update on each worker is the workaround)

    ### Description
    
    `codeo update` updates only the machine it runs on. On a pool controller it already reads each worker's version and prints "run codeo update on each", leaving the engineer to do that by hand. Make `codeo update` on the controller update the workers too, and add `--host <name>` to update one machine.
    
    ### Motivation / Context
    
    Keeping a pool on one version means logging in to every worker after each release. Workers left behind cause version skew. #406 made `codeo update` the single updater and left updating remote workers as a possible follow-up.
    
    ### Key Requirements
    
    - On a controller, a plain `codeo update` updates the controller and every configured worker.
    - `--host <name>` updates only the named machine. `--host local` means the machine the command runs on.
    - Workers get the same release as the controller, or the one `--version` names, even if that moves a worker back.
    - `--host <worker>` without `--version` installs the controller's current version on that worker and leaves the controller unchanged.
    - If a worker is unreachable or its update fails, the other workers are still updated and the controller stays updated. Each failed worker is named and the command exits non-zero.
    - `--check` / `--dry-run` covers every targeted machine, changes nothing on any of them, and reports an update as available if any targeted machine is not at the version it would get.
    - `-q` and `--cli-only` apply to the workers too.
    - An unknown host name is rejected with a clear error. So is a remote host name on a worker or an unconfigured machine.
    - On a worker or an unconfigured machine, `codeo update` without `--host` updates only that machine, as today.
    - Workers are reached over the engineer's own SSH login without prompting, as the version check does today. The controller's GitHub token is not sent to them.
    
    ### Acceptance Criteria
    
    - [ ] On a controller with two reachable workers on an older release, one `codeo update` leaves all three on the same release.
    - [ ] `codeo update --version <tag>` on a controller puts every machine on `<tag>`, including a worker that was on a newer release.
    - [ ] `codeo update --host <worker>` updates only that worker, to the controller's current version; the controller and other workers are unchanged.
    - [ ] `codeo update --host local` updates only the current machine.
    - [ ] With one worker unreachable, the others are updated, the unreachable one is named, and the exit status is non-zero.
    - [ ] `codeo update --check` writes nothing on any machine and exits `100` when any targeted machine would change, `0` when none would.
    - [ ] `--host <unknown>` anywhere, and `--host <worker>` on a worker or unconfigured machine, exit non-zero with an error naming the problem, and change nothing.
    - [ ] The help text, `.devcontainer/codeo.1`, the completions, `docs/updating.md` and the tests cover the new behaviour.
    
    ### Out of Scope
    
    - Running `codeo home --rebuild` on any machine.
    - Installing codeo on a machine that does not have it, or enrolling hosts in the pool.
    - Updating several named hosts in one `--host` option.
    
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
    
    - `.devcontainer/codeo` (`cmd_update`, `upd_drift_summary`)
    - `.devcontainer/codeo-pool.sh` (`pool.conf`, worker SSH)
    - #406

## Outcome

Filed as #745 (enhancement, priority: medium), approved by the engineer at the review gate.

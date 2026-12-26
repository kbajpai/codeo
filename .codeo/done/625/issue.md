# Issue #625 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/625 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #625, approved by the engineer. From triage 2026-12-25 Q3.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** Starting on a pool host silently drops `--engine`, `--rebuild`, `--allow-privileged` and `--verbose`
**Labels:** bug, priority: medium · **Priority reason:** there is a workaround (run the command on the host itself) · **Type:** none

    ### Description

    A start sent to a pool host passes only the issue, branch, project and kind. `codeo-pool.sh` `start` accepts no other flag, and `codeo` sends none. Read from the code on `main` (08abfd8); not run against a real pool.

    ### Motivation / Context

    A flag the engineer typed has no effect and nothing says so. With `--engine`, the issue container can come up for a different engine from the session that ran init (#568 planned this as later work).

    ### Key Requirements

    - Each of the four flags either takes effect on the pool host or is refused with a message naming the host. None is silently ignored.
    - The engine in effect reaches the host for a start over SSH and through the host service.
    - A host running an older codeo fails with a clear message rather than dropping the flag.

    ### Acceptance Criteria

    - [ ] `codeo issue <N> --engine agy` placed on a pool host starts an `agy` container there, or fails saying why.
    - [ ] The same holds for `--rebuild`, `--allow-privileged` and `--verbose`.
    - [ ] Tests cover each flag on the pool path.

    ### Out of Scope

    - Loosening the privileged opt-in on any host (see #610).
    - Pool scheduling (#622).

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

    - `.devcontainer/codeo-pool.sh` `cmd_start`, `.devcontainer/codeo`, `.devcontainer/scripts/home-launch.sh`, `codeo-serve.sh`
    - #606 `implement.md`, #568 `plan.md`; triage 2026-12-25 Q3

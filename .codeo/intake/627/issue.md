# Issue #627 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/627 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #627, approved by the engineer. From triage 2026-12-25 Q5.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** Three tests fail when suite runs overlap or the machine is loaded
**Labels:** bug, priority: medium · **Priority reason:** a rerun passes · **Type:** none

    ### Description

    - `tests/gate.test.sh` `t_term_kills_the_gates_grandchildren` matches `pgrep -f 'sleep 61.457'`, which also matches the same process from another run.
    - `tests/agy-boundary-real.test.sh` failed when two full suite runs overlapped on one machine. The suspected cause, one run's `reap` removing the other's test user, has not been traced.
    - `tests/cmd-mode.test.sh` `build_adds_the_devcontainer_metadata_label` failed twice in full runs and passed alone. Cause unknown.

    ### Motivation / Context

    A false failure can block a `codeo gate` run.

    ### Key Requirements

    - Each of the three gives the same result alone, in a full run, and with a second full run beside it.
    - Causes that are only suspected are confirmed before being fixed.

    ### Acceptance Criteria

    - [ ] Each test passes 20 consecutive runs with a second full suite run looping beside it.
    - [ ] No test matches a process belonging to another run.

    ### Out of Scope

    - The concurrent-DB cleanup in `lib/agy-boundary.sh` covered by #617.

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

    - #571 `plan.md`, #606 `implement.md`; triage 2026-12-25 Q5

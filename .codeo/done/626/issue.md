# Issue #626 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/626 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #626, approved by the engineer. From triage 2026-12-25 Q4.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** With both engines installed, a Claude failure stops the `agy` install or update
**Labels:** bug, priority: medium · **Priority reason:** there is a workaround (`--engine agy`) · **Type:** none

    ### Description

    In `install.sh` and `codeo update`, a failure in the Claude half exits before `agy` is tried. If `agy` fails after Claude updated, `codeo update` does not say Claude was updated. From #568's review, by reading; not reproduced.

    ### Motivation / Context

    One engine stays on the old version and the output does not say which one changed.

    ### Key Requirements

    - A failure for one engine does not stop the attempt for the other.
    - The output names which engine was updated and which was not.
    - The exit status is non-zero when either failed.

    ### Acceptance Criteria

    - [ ] With a failing Claude half, the `agy` plugin is still installed or updated.
    - [ ] With a failing `agy` half, the output says Claude was updated.
    - [ ] Both cases are tested with stubs.

    ### Out of Scope

    - Single-engine hosts, which behave as before.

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

    - `install.sh`, `.devcontainer/codeo` `upd_sync_plugin`
    - #568 `plan.md` (Q7), `qc.md` F7; triage 2026-12-25 Q4

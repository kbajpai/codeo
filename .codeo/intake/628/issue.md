# Issue #628 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/628 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #628, approved by the engineer. From triage 2026-12-25 Q6.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** `codeo list` silently drops worktree rows when the worktree script fails
**Labels:** bug, priority: medium · **Priority reason:** the worktrees are still on disk · **Type:** none

    ### Description

    `codeo list` runs `codeo-worktree.sh` with its errors discarded and treats a failure as an empty list. Read from the code on `main` (08abfd8).

    ### Motivation / Context

    A workspace holding unsaved work looks as if it does not exist.

    ### Key Requirements

    - A failure to list worktrees is reported, with the script's own reason.
    - Rows from other kinds still print.

    ### Acceptance Criteria

    - [ ] When the worktree listing fails, `codeo list` prints a warning and exits non-zero.
    - [ ] Container and sandbox rows still appear.
    - [ ] A test covers it.

    ### Out of Scope

    - Changing the output when the listing succeeds.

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

    - `.devcontainer/codeo` `cmd_list`
    - #606 `implement.md`; triage 2026-12-25 Q6

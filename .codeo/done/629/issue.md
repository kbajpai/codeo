# Issue #629 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/629 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #629, approved by the engineer. From triage 2026-12-25 Q7.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** The `codeo rm` sandbox hint says unpushed commits are kept when some are lost
**Labels:** bug, priority: medium · **Priority reason:** a wrong hint can lead to lost stashes · **Type:** none

    ### Description

    When `codeo rm <N>` refuses a sandbox over unsaved work, it says `--force` removes it and "its unpushed commits are kept". Only commits on branches are kept. Stashes and commits on a detached HEAD are not.

    ### Motivation / Context

    Someone may run `--force` trusting the hint.

    ### Key Requirements

    - The hint states exactly what `--force` keeps and what it discards.
    - The README text that quotes the hint matches.

    ### Acceptance Criteria

    - [ ] The hint names stashes and detached-HEAD commits as not kept.
    - [ ] A test pins the wording.

    ### Out of Scope

    - Changing what `--force` keeps.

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

    - `.devcontainer/codeo` `cmd_rm`, `.devcontainer/README.md`
    - #606 `implement.md`; triage 2026-12-25 Q7

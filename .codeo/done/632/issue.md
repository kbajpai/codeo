# Issue #632 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/632 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #632, approved by the engineer. From triage 2026-12-25 Q14.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** Man page, help and tab completion gaps left after the #606 overhaul
**Labels:** documentation, priority: low · **Priority reason:** polish · **Type:** none

    ### Description

    - `codeo gate <Tab>` offers neither `run` nor `config`.
    - `codeo(1)` has no `DOCKER_HOST` entry, does not explain the `serve hosts` `STATUS` values, and has small `EXIT STATUS` 4 and `CODEO_HOME` default gaps.
    - Two help texts omit "otherwise" in the `CODEO_CONTEXT` sentence.
    - `.devcontainer/README.md` and `docs/troubleshooting.md` leave `sync` out of the controller-only verbs.
    - CI installs no `mandoc`, so the man page lint case is skipped there.

    ### Motivation / Context

    Mostly polish; the skipped lint lets a later regression through.

    ### Key Requirements

    - The page, help and completion match the commands.
    - CI actually runs the man page lint.

    ### Acceptance Criteria

    - [ ] Tab completion offers `run` and `config` after `codeo gate`.
    - [ ] The listed page, help and docs gaps are fixed and `mandoc -T lint` stays silent.
    - [ ] CI fails on a lint warning rather than skipping.

    ### Out of Scope

    - Behaviour changes to any command.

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

    - `templates/containers/.devcontainer/codeo` and `codeo.1`, `tests/manpage.test.sh`, `.github/workflows/`
    - #606 `qc.md` F12, F25-F30 and notes; triage 2026-12-25 Q14

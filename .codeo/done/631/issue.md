# Issue #631 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/631 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #631, approved by the engineer. From triage 2026-12-25 Q12.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** Engine-mode leftovers: unreported user-scope install, `-q` notice, host service engine and docs
**Labels:** bug, priority: low · **Priority reason:** polish and edge cases · **Type:** none

    ### Description

    - `codeo update` with only the `agy` plugin stale runs the installer with no `--engine`, which can also add a project-scope Claude plugin at user scope without saying so.
    - On an `agy`-only host with no saved engine, `codeo update -q` still prints the engine notice.
    - A `CODEO_HOST_MODE` in the service host's session beats the saved engine; a service installed from another codeo home does not see it.
    - Docs: `docs/review-engine.md` says installed-plugin hooks under `agy` were not observed; the `codeo home` row in `.devcontainer/README.md` omits `--engine`; `docs/troubleshooting.md` `plugin-pin` does not mention `plugins.sh` for `agy` containers.

    ### Motivation / Context

    The first changes an install scope without telling the user.

    ### Key Requirements

    - An update touches only the engine and scope that are stale, or says what else it changed.
    - `-q` prints errors only.
    - A host service uses the engine saved on its machine.
    - The three docs statements are corrected.

    ### Acceptance Criteria

    - [ ] Updating a stale `agy` plugin adds no Claude plugin at a new scope unreported.
    - [ ] `codeo update -q` prints nothing on success.
    - [ ] A service start ignores a stray `CODEO_HOST_MODE`, or the docs say it wins.
    - [ ] The three pages are accurate.

    ### Out of Scope

    - Both-engine failure handling (its own issue from triage Q4).
    - The released changelog entry.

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

    - #568 `qc.md` F11, F12, F14, F15, F17, F18 and `implement.md`; triage 2026-12-25 Q12

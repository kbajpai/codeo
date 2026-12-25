# Issue #630 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/630 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #630, approved by the engineer. From triage 2026-12-25 Q11.

## Notes

- The engineer chose a batch: scope questions take the recommended answer and all drafts are approved together.

## Draft

**Title:** Leftovers from the container runtime work: sidecars after a failed clone, override and name hint
**Labels:** bug, priority: low · **Priority reason:** nobody is waiting on it · **Type:** none

    ### Description

    - If cloning fails after Compose sidecars start, the sidecars keep running until `codeo rm`.
    - Cache volume reuse ignores `--override`, so `--rebuild --override` on another owner's container is refused.
    - The sidecar name hint assumes Compose v2 naming when the cached compose file is absent.

    ### Motivation / Context

    Stray sidecars use resources; the other two are a refusal and a cosmetic guess.

    ### Key Requirements

    - A failed start does not leave newly started sidecars running.
    - `--override` is treated consistently for cache volumes, or the refusal says why not.

    ### Acceptance Criteria

    - [ ] A failed clone leaves no sidecar container or network from that start.
    - [ ] `--rebuild --override` either reuses the cache volume or names why it cannot.
    - [ ] The name hint is correct or omitted.

    ### Out of Scope

    - The wider runtime and isolation changes in #610 and #611.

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

    - `.devcontainer/codeo-container.sh` (`ensure_clone`, `apply_container_runtime`)
    - #592 `qc.md`; triage 2026-12-25 Q11

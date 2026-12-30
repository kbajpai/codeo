# Issue #733 — issue

## Questions

### Q1 — Fix only `ui_spin_stop`?

**Why it matters:** sets the scope. **Options:** `ui_spin_stop` only · also audit every other spinner stopped with SIGTERM. **Suggested:** `ui_spin_stop` only.

**Answer:**
Only `ui_spin_stop` (engineer approved the draft).

## Notes

From triage 2026-12-30 Q2 (qc:711:F1). Priority medium, chosen by the engineer. Not reproduced: this container has Bash 5.3.9.

## Draft

Title: fix(ui): ui_spin_stop can hang on Bash 5.2 when the caller traps TERM
Labels: bug, priority: medium

    ### Description
    
    `ui_spin_stop` in `lib/ui.sh` stops its spinner with `SIGTERM` and then blocks in `wait`. On Bash 5.2, a `SIGTERM` that arrives while the new subshell is still initializing can be dropped when the parent has a `TERM` trap installed. The spinner then loops forever and `wait` never returns.
    
    #711 fixed this in `gate_prog_spin_stop` (`scripts/gate.sh`), where it showed up as hangs on Ubuntu 24.04 aarch64 with Bash 5.2.21. `ui_spin_stop` follows the same pattern. The hang has not been reproduced in `ui_spin_stop` itself; this is inferred from the code.
    
    ### Motivation / Context
    
    The spinner runs only on an interactive terminal. Scripts that source `lib/ui.sh`, such as `scripts/wiki.sh`, `scripts/codeo-init.sh` and `scripts/release.sh`, install `TERM` traps, so a user's command could hang.
    
    ### Key Requirements
    
    - Stopping a spinner must return even if the spinner never acts on `SIGTERM`.
    - No `sleep` process started by the spinner is left behind.
    - The line erase and cursor restore behave as they do now.
    
    ### Acceptance Criteria
    - [ ] A test in which the spinner does not respond to `SIGTERM` shows `ui_spin_stop` returning; it fails on today's `lib/ui.sh`.
    - [ ] After `ui_spin_stop`, the spinner and its `sleep` child are gone.
    - [ ] The existing test suites pass.
    
    ### Out of Scope
    
    - `gate_prog_spin_stop`, fixed by #711.
    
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
    
    - `lib/ui.sh`, `ui_spin_start` and `ui_spin_stop`
    - `scripts/gate.sh`, `gate_prog_spin_stop`
    - #711 and its QC finding F1

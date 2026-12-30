# Issue draft — doctor core.sshCommand

## Questions

### Q1 — Approve the draft as scoped?

**Why it matters:** filing creates a public issue. **Options:** file · change · reject.

**Answer:**

## Notes

From triage 2026-12-30 Q1 (qc:725:F2). Priority low, chosen by the engineer. The git override was reproduced in a scratch repository.

## Draft

Title: fix(doctor): the plugin-allow lookup ignores core.sshCommand
Labels: bug, priority: low

    ### Description
    
    For the `plugin-allow` check, `/codeo:doctor` asks `origin` for its default branch when `origin/HEAD` is unset. When neither `GIT_SSH` nor `GIT_SSH_COMMAND` is set, it sets `GIT_SSH_COMMAND` to `ssh -o BatchMode=yes -o ConnectTimeout=10`. That variable overrides `git config core.sshCommand`, so a configured SSH command (another key, a wrapper) is ignored for this lookup.
    
    Steps to reproduce the override: set `core.sshCommand` in a repository and run `git ls-remote` against an SSH URL. The configured command runs. Set `GIT_SSH_COMMAND` for the same command, and the configured one does not run.
    
    Expected: the lookup uses the SSH command the user configured, and still cannot prompt. Observed in the code: it uses plain `ssh`.
    
    ### Motivation / Context
    
    Someone whose access depends on `core.sshCommand` could see `plugin-allow` marked ⚠️ although `git fetch` works for them.
    
    ### Key Requirements
    
    - The lookup honours `core.sshCommand` when neither environment variable is set.
    - The lookup stays bounded and non-interactive, as #725 made it.
    
    ### Acceptance Criteria
    - [ ] With `core.sshCommand` set and neither variable set, `doctor.sh` runs the configured command for the lookup. A test covers this and fails on today's script.
    - [ ] With an SSH command that reads from the terminal, `doctor.sh` still finishes within its limit and reports the lookup as not verified.
    - [ ] The existing test suites pass.
    
    ### Out of Scope
    
    - The other timeout handling added by #725.
    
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
    
    - `scripts/doctor.sh`, the `plugin-allow` remote lookup
    - #725 and its QC finding F2

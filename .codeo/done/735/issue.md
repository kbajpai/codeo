# Issue #735 — issue

## Questions

### Q1 — Approve the draft as scoped?

**Why it matters:** filing creates a public issue. **Options:** file · change · reject.

**Answer:**
file it

## Notes

From triage 2026-12-30 Q4 and Q5 (qc:706:doctor-warning-rows, qc:725:F4). Priority low, chosen by the engineer.

## Draft

Title: docs: complete the doctor warning rows and two related statements
Labels: documentation, priority: low

    ### Description
    
    A few statements about `/codeo:doctor` and test isolation in the docs are incomplete:
    
    - `docs/skills.md`, under `## doctor`, lists "the rows that can be ⚠️". `scripts/doctor.sh` also reports `ruleset`, `ruleset-base`, `ruleset-branches`, `ruleset-tags`, `commit-signing`, `secret-scanning`, `git-identity` and the `team-*` rows as unverified, and the list leaves them out.
    - The **plugin-allow** entry in `docs/troubleshooting.md` does not mention that the row is ⚠️ when the lookup of `origin`'s default branch times out or does not answer.
    - `CONTRIBUTING.md`, under `## Tests`, says tests never contact real SSH hosts unless a test overrides `GIT_SSH_COMMAND`. The export only covers SSH that `git` starts, not a direct `ssh` call.
    
    ### Motivation / Context
    
    A reader who sees ⚠️ on one of these rows finds it missing from the list, and a test author could rely on a guard that does not cover direct `ssh` calls.
    
    ### Acceptance Criteria
    - [ ] The ⚠️ list in `docs/skills.md` names every row `scripts/doctor.sh` can report as unverified.
    - [ ] The **plugin-allow** entry in `docs/troubleshooting.md` covers the timed-out or unanswered lookup.
    - [ ] The sentence in `CONTRIBUTING.md` says the guard covers SSH started by `git`.
    - [ ] The existing test suites pass.
    
    ### Out of Scope
    
    - Changing what `/codeo:doctor` checks or reports.
    - Changing what the test harness blocks.
    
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
    
    - #706 QC notes and #725 QC finding F4
    - `docs/skills.md`, `docs/troubleshooting.md`, `CONTRIBUTING.md`, `scripts/doctor.sh`

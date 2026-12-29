# Issue #717 — issue

## Questions

### Q1 — Approve the draft below, and leave it in the Backlog or mark it Ready?

Title: `docs: correct the doctor gate row and the release checklist's default-branch review settings`
Labels: `documentation`, `priority: low`.

**Answer:**
approved, Backlog (engineer: "Yes, go with it")

## Draft

### Description

Two documents describe checks or settings that no longer match the repository:

- `docs/skills.md`, the doctor section, says the `gate` row looks for `shellcheck` and fails when the installed version is not the one `tools/shellcheck.sh --pin` prints. `scripts/doctor.sh` has no such probe.
- `docs/release-checklist.md` creates the default-branch ruleset with 0 approvals and no code-owner review under `local`, both in the bootstrap command and in the ruleset description. `.github/rulesets/default-branch.json` and the live ruleset require 1 approval and code-owner review.

### Motivation / Context

Following the checklist's bootstrap command would create a weaker ruleset than the committed one. The `gate` row text sends a reader looking for a check that does not exist. #706 covers other stale ruleset and doctor text and lists neither of these.

### Acceptance Criteria

- [ ] The `gate` row description in `docs/skills.md` matches what `scripts/doctor.sh` checks.
- [ ] The bootstrap command and the ruleset description in `docs/release-checklist.md` agree with `.github/rulesets/default-branch.json` on required approvals and code-owner review.
- [ ] The repository's test and containers checks pass.

### Out of Scope

- Changing any ruleset, or what `/codeo:doctor` checks.
- The pages listed in #706.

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

- #701, `.codeo/done/701/qc.md`, `## Notes`.
- `docs/skills.md`, `docs/release-checklist.md`, `scripts/doctor.sh`, `.github/rulesets/default-branch.json`.

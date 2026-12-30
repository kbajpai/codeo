# Issue #706 — issue

| | |
|---|---|
| Draft | `new-ruleset-docs-out-of-date.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Filed as #706. No question is open.

## Questions

None: filing was chosen in triage (2026-12-27, Q2).

## Draft

**Title:** docs: correct the branch-ruleset and doctor descriptions that are out of date
**Labels:** documentation, priority: medium (misleading docs; no code is affected)

### Description

Several pages describe this repository's branch protection or `/codeo:doctor`'s ruleset rows as they no longer are, or leave out a case.

- `CONTRIBUTING.md`, the local merge queue paragraph, says `default branch` "requires 0 approvals and no code-owner review". `.github/rulesets/default-branch.json` requires one approving review and code-owner review, with an admin bypass for pull requests.
- The same paragraph says that under `local`, `/codeo:doctor` "reads the rulesets only for `ruleset-claims`". All the ruleset rows run under `local`.
- `docs/setting-up.md` says `ruleset-review` fails until the base branch requires a reviewed pull request, and does not mention the exception for a solo repository under the local gate.
- `docs/skills.md`, the doctor section, leaves `ruleset-review` out of "the rows that can be ⚠️". It can be, in the solo exception with code-owner review on.
- `docs/troubleshooting.md`, **ruleset-review**, offers `gate.requireApproval: false` as a fix without saying there that it only clears the row when one collaborator has push access.
- `docs/skills.md`, the `/codeo:docs` section, says `/codeo:docs wiki` is run after the merge, with no exception for an abandoned docs branch.

### Motivation / Context

A contributor reading `CONTRIBUTING.md` is told the opposite of how the branch is protected.

### Acceptance Criteria

- [ ] `CONTRIBUTING.md` states the review requirement and bypass that `.github/rulesets/default-branch.json` declares, and which doctor rows run under `local`.
- [ ] `docs/setting-up.md` mentions the solo exception or links to it where it says `ruleset-review` fails.
- [ ] `docs/skills.md` lists `ruleset-review` among the rows that can be ⚠️.
- [ ] `docs/troubleshooting.md` says when `gate.requireApproval: false` clears the `ruleset-review` row.
- [ ] `docs/skills.md` says what happens to the wiki step when the docs branch is abandoned.
- [ ] The repository's test and containers checks pass.

### Out of Scope

- Changing any ruleset, or what `/codeo:doctor` checks.
- The GitHub wiki, which is refreshed from the docs.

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

- `.codeo/done/676/` (`qc.md`, `implement.md`) and `.codeo/done/665/qc.md` (F14)
- Related: #665, #676, #677

## Outcome

Filed #706 with `documentation` and `priority: medium`, approved by the engineer.

## Log

- 2026-12-27 — draft prepared for the review gate · cost: unavailable
- 2026-12-27 — filed #706 · cost: unavailable

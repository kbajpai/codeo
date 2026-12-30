# Issue #740 — issue

| | |
|---|---|
| Draft | `.codeo/intake/new-docs-doctor-inventory-plugin-sha-warnings.kbajpai/issue.md` |
| Owner | `kbajpai` |
| Updated | 2026-12-30 |
| Source | `.codeo/intake/triage/2026-12-30.kbajpai.3.md` (Q3, Q4, Q5, Q6) |

## Where this stands

Draft ready for review gate (bundled from triage Q3–Q6 per engineer instruction). Awaiting explicit engineer approval before filing on GitHub.

## Notes

- Bundled triage items: `implement:735:plugin-sha-required-docs` (Q3), `implement:735:doctor-row-inventory` (Q4), `implement:735:troubleshooting-warning-cases` (Q5), and `qc:735:F1` (Q6).
- Duplicate check: no open issue covers these doctor documentation gaps (only open issues are `#339` and `#733`).
- Verified `.devcontainer/scripts/plugins.sh` and `scripts/doctor.sh:585-586` both require `plugin.sha` whenever `plugin.ref` is set; verified 42 distinct doctor row names and all `report unverified` cases in `scripts/doctor.sh`.
- Proposed labels: `documentation`, `priority: low` (rubric: polish, cleanup, or documentation follow-up nobody is waiting on). No Issue Type (user-owned repository).

## Draft

**Title:** docs: update doctor row inventory, required plugin.sha wording, and warning cases

**Labels:** `documentation`, `priority: low`

---

### Description

Several `/codeo:doctor` documentation passages (and one stale code comment in `scripts/doctor.sh`) are out of sync with the checks `scripts/doctor.sh` and `.devcontainer/scripts/plugins.sh` currently enforce:

1. **`plugin.sha` documented as optional instead of required.**
   Both `.devcontainer/scripts/plugins.sh` and `scripts/doctor.sh` (`scripts/doctor.sh:585-586`) require `plugin.sha` whenever `plugin.ref` is set, failing with `plugin.sha is required when plugin.ref is set`. However:
   - `docs/troubleshooting.md` (`**plugin-allow.**`) still states `plugin.sha`, "when set", "an empty `plugin.sha` counts as unset", and advises "or remove the key" / "or remove it".
   - `docs/troubleshooting.md` (`**plugin-pin.**` prose and quoted move-forward message) still says "when `plugin.sha` is set, set it to the commit ... or remove it", whereas `scripts/doctor.sh:530` now says "set `plugin.ref` to v$running and set `plugin.sha` to the commit v$running points at (not to the tag)".
   - `docs/troubleshooting.md` (`**plugins: refusing <repo>@<ref>: <reason>.**`) omits the `plugin.sha is required when plugin.ref is set` refusal reason.
   - `docs/skills.md` (`## doctor`, `plugin-allow` sentence) still says `plugin.sha`, "when set".
   - `scripts/doctor.sh:540-547` has a stale header comment for `plugin-allow` saying `plugin.sha (when set) ... an empty plugin.sha counts as unset, as in plugins.sh`.

2. **`docs/skills.md` `## doctor` row inventory and check counts are out of date.**
   `docs/skills.md` (`## doctor`) states "twenty-one checks ... plus twelve that print only in some places", omitting nine checks implemented in `scripts/doctor.sh`: `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members`, `team-token-scopes`, `team-codeowners`, `qc-config`, and `home-guard`.

3. **Incomplete ⚠️ warning cases in `docs/troubleshooting.md` and `docs/skills.md`.**
   - `docs/troubleshooting.md` omits ⚠️ (`unverified`) cases in its `**image.**` (working-tree `.devcontainer/scripts/image-check.sh` differs from base branch unless `--run-probes` is passed), `**host-service.**` (working-tree `.devcontainer/scripts/home-launch.sh` differs from base branch unless `--run-probes` is passed), `**git-identity.**` (`user.email` does not match a verified GitHub email / cannot verify email against GitHub), and `**commit-signing.**` (`gh` not installed, cannot verify on `<repo>@<base>`, and signing ruleset also covering `codeo-claim/**` or `codeo-live/**`) entries.
   - `docs/skills.md` (`## doctor`, `host-service` description paragraph) omits the working-tree-differs (`--run-probes`) ⚠️ case (it is only in the summary ⚠️ list).

4. **`docs/skills.md` `ruleset` ⚠️ entry omits gate-mode scope on two conditions.**
   In `docs/skills.md` (`## doctor`), the `ruleset` ⚠️ summary lists three conditions (`no integration id pinned on codeo/gate`, `strict_required_status_checks_policy disabled`, or `rulesets unavailable on the repository's GitHub plan under the local gate`), but only the third names its gate mode. In `scripts/doctor.sh:1017-1079`, the missing-integration-id warning occurs only under a local `gate.mode` with no `gate.appId`, and the `strict_required_status_checks_policy` disabled warning occurs only under a non-local `gate.mode`.

### Motivation / Context

These documentation gaps were surfaced while planning, implementing, and QC-reviewing `#735` (recorded in `.codeo/done/735/plan.md`, `.codeo/done/735/implement.md`, and `.codeo/done/735/qc.md`). In particular, telling users to omit or remove `plugin.sha` directly contradicts what `doctor.sh` and `plugins.sh` enforce, and omitting nine checks or ⚠️ warning cases leaves readers unable to look up real doctor output.

### Key Requirements

- Update `docs/troubleshooting.md`, `docs/skills.md`, and the stale `plugin-allow` comment in `scripts/doctor.sh` so all descriptions of `plugin.sha` accurately reflect that `plugin.sha` is required whenever `plugin.ref` is set (matching `.devcontainer/scripts/plugins.sh` and `scripts/doctor.sh`).
- Update the `## doctor` row inventory, check counts, and check descriptions in `docs/skills.md` so every check printed by `scripts/doctor.sh` (including `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members`, `team-token-scopes`, `team-codeowners`, `qc-config`, and `home-guard`) is accurately counted and described.
- Document the missing ⚠️ (`unverified`) cases in `docs/troubleshooting.md` (`image`, `host-service`, `git-identity`, `commit-signing`) and the `host-service` description paragraph in `docs/skills.md`.
- Clarify the gate-mode scope of each condition in the `ruleset` ⚠️ entry in `docs/skills.md` (`## doctor`) so it matches `scripts/doctor.sh:1017-1079`.

### Acceptance Criteria

- [ ] `docs/troubleshooting.md` (`**plugin-allow.**`, `**plugin-pin.**`, `**plugins: refusing ...**`), `docs/skills.md` (`## doctor`), and the `plugin-allow` comment in `scripts/doctor.sh` all state that `plugin.sha` is required when `plugin.ref` is set, with no remaining advice to omit or remove `plugin.sha`.
- [ ] `docs/skills.md` `## doctor` counts and describes every check emitted by `scripts/doctor.sh`, including `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members`, `team-token-scopes`, `team-codeowners`, `qc-config`, and `home-guard`.
- [ ] `docs/troubleshooting.md` covers all ⚠️ (`unverified`) outcomes emitted by `scripts/doctor.sh` for `image`, `host-service`, `git-identity`, and `commit-signing`, and `docs/skills.md` `## doctor` mentions the working-tree-differs (`--run-probes`) ⚠️ case in its `host-service` description.
- [ ] The `ruleset` ⚠️ entry in `docs/skills.md` states that the missing-integration-id warning applies under local `gate.mode` without `gate.appId` and the disabled `strict_required_status_checks_policy` warning applies under non-local `gate.mode`.
- [ ] All relevant tests (including `shellcheck` and any docs/doctor tests in `tests/run.sh`) pass.

### Out of Scope

- Changing any runtime check logic or exit codes in `scripts/doctor.sh` or `.devcontainer/scripts/plugins.sh`.
- Regenerating the GitHub Wiki (handled separately by `/codeo:docs wiki`).
- Changing `CONTRIBUTING.md`.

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

- `.codeo/done/735/plan.md` (`## Notes`, Q1), `.codeo/done/735/implement.md` (`## Notes`), `.codeo/done/735/qc.md` (Round 1, F1)
- `docs/troubleshooting.md` (`**plugin-pin.**`, `**plugin-allow.**`, `**git-identity.**`, `**commit-signing.**`, `**host-service.**`, `**image.**`, `**plugins: refusing ...**`)
- `docs/skills.md` (`## doctor`)
- `scripts/doctor.sh` (`plugin-pin` line 530, `plugin-allow` lines 540–596, `ruleset` lines 1017–1079, `commit-signing` lines 1280–1305, `git-identity` lines 1755–1767, `host-service` lines 1980–2025, `image` lines 2033–2043)
- `.devcontainer/scripts/plugins.sh`
- Triage run `.codeo/intake/triage/2026-12-30.kbajpai.3.md` (`implement:735:plugin-sha-required-docs`, `implement:735:doctor-row-inventory`, `implement:735:troubleshooting-warning-cases`, `qc:735:F1`)

## Outcome

Filed as #740 (https://github.com/kbajpai/codeo/issues/740).

## Log

- 2026-12-30 — drafted bundled docs issue from triage Q3–Q6; awaiting review gate approval · cost: unavailable · time: unavailable
- 2026-12-30 — filed as #740 (https://github.com/kbajpai/codeo/issues/740) · cost: unavailable · time: unavailable

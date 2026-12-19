# Issue #491 — issue

| | |
|---|---|
| Updated | 2026-12-19 |

## Where this stands

Delegated by `/codeo:triage` (run 2026-12-19.kbajpai.2, Q2; engineer answered *file it*). Draft below awaits approval at the review gate. No question is open.

## Questions

None.

## Notes

Proposed: title "Check ruleset-claims under gate.mode local and fix the plugin-pin miss on a direct doctor run"; no Issue Type; labels `bug`, `priority: medium` (rubric: medium, limited effect and the default). Cause of gap 2 not reproduced: stated as unknown in the draft. agy not asked for.

## Outcome

Filed as #491, approved by the engineer at the review gate.

## Log

- 2026-12-19 — draft written

## Draft body

### Description

Two gaps in `scripts/doctor.sh` that #487's plan promised to triage:

1. Under `gate.mode: local`, nothing checks `ruleset-claims`. `doctor` prints `ruleset` and the six `ruleset-*` rows as `ok … not checked, gate.mode is local` (`scripts/doctor.sh`, the `elif [[ $gate_mode == local ]]` branch), and `tools/rulesets.sh check` has no claims check. A branch ruleset that blocks `codeo-claim/**` or `codeo-live/**` therefore goes unnoticed on a project that runs local, such as this one.
2. The `plugin-pin` row can miss an older installed plugin when `doctor` is run directly as `bash scripts/doctor.sh` from a `codeo` checkout. Through `/codeo:doctor` the same row catches it.

### Motivation / Context

`ruleset-claims` guards `/codeo:init`'s claim branch and the live signal branches, which codeo uses in either gate mode. Skipping it with the base-branch rulesets (which `local` mode does not keep) is broader than needed, so a blocking ruleset would surface only as a failed `/codeo:init`. The `plugin-pin` gap is a false negative on a direct run only, so its effect is limited, but `doctor` is meant to report every failure.

The cause of the second gap is not shown: it comes from #487's plan notes and was not reproduced for this issue.

### Key Requirements

- `doctor` judges `ruleset-claims` under `gate.mode: local` as it does under `github`, or says plainly why that row is skipped and what checks it instead. It must not print `not checked` for a ruleset that still matters under `local`.
- The other six ruleset rows stay `not checked` under `local`; no base-branch ruleset is read there.
- Run directly as `bash scripts/doctor.sh` from a `codeo` checkout, the `plugin-pin` row reports the same result as through `/codeo:doctor` for an older installed plugin than `plugin.ref` pins.
- Both are covered by tests in the existing doctor test files.

### Acceptance Criteria

- [ ] With `gate.mode: local` and a live branch ruleset blocking `codeo-claim/**`, `doctor` prints `fail ruleset-claims` and exits non-zero.
- [ ] With `gate.mode: local` and no such ruleset, `doctor` prints `ok ruleset-claims` with a detail that is not `not checked`.
- [ ] With `gate.mode: local`, `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches` and `ruleset-tags` are still `ok … not checked, gate.mode is local`.
- [ ] A direct `bash scripts/doctor.sh` from a `codeo` checkout, with an older plugin installed than `plugin.ref` pins, prints the same `plugin-pin` result as `/codeo:doctor`.
- [ ] `docs/` pages that describe the `local`-mode rows (`docs/gate.md`, `docs/release-checklist.md` step 5, `CONTRIBUTING.md`) match the new behaviour.
- [ ] `bash tests/run.sh` shows no new failure.

### Out of Scope

- Moving the claim check into `tools/rulesets.sh`, or any other design choice; `/codeo:plan` decides.
- The documentation wording leftovers from #487 (#490).
- The `plugin-pin` doc note in #475.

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

- Surfaced in `.codeo/done/487/implement.md`, "Promises for `/codeo:triage`"; #487 merged as #488.
- Code: `scripts/doctor.sh` (`ruleset_rows`, the `gate.mode == local` branch, the `ruleset-claims` evaluation, the `plugin-pin` check).
- Found by `/codeo:triage`, run `2026-12-19.kbajpai.2`, Q2.
- 2026-12-19 — filed #491

# Draft — issue (gate-container-runner-ruleset)

| | |
|---|---|
| Draft | `new-gate-container-runner-ruleset.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Round 2 — Q1 and Q2 answered ("Go with your picks"). Full issue draft prepared with `issue-start.sh` section and ready at the step 6 review gate awaiting explicit engineer approval before creating on GitHub.

## Questions

### Q1 — What should happen to `shellcheck`'s `preflight` and any suite-runtime constraints when moving `containers`, `shellcheck`, and `tests` to `"runner": "container"`?

**Why it matters:** `shellcheck` in `.codeo/config.json` currently declares `"preflight": "bash tools/shellcheck.sh --check-host"`. `/codeo:doctor` only runs `preflight` for `runner: "host"` suites, and inside a container the pinned `shellcheck` comes from the devcontainer image rather than the host. Deciding whether to remove `preflight` (or keep it) and whether all three suites (`containers`, `shellcheck`, `tests`) must run cleanly under `codeo gate` with `runner: "container"` sets the acceptance criteria.
**Options:** drop `shellcheck.preflight` and require all 3 suites to pass under `runner: "container"` · keep `shellcheck.preflight` · other.

**Answer:**
Engineer said "Go with your picks": drop `shellcheck.preflight` and require all three suites (`containers`, `shellcheck`, `tests`) to run and pass under `"runner": "container"`.

### Q2 — For `.github/rulesets/default-branch.json`, should we only add `required_signatures` or also sync the other live ruleset fields?

**Why it matters:** Live ruleset `25344511` (`default branch: PR only, no force-push, no delete`) now has `{"type": "required_signatures"}`, plus `require_extra_approval_for_unattributed_changes: true` and `allowed_merge_methods: ["merge", "squash", "rebase"]` that are not yet in `.github/rulesets/default-branch.json`. Knowing whether this issue should only add `required_signatures` or bring the whole JSON file into parity with live ruleset `25344511` defines the exact scope.
**Options:** add `required_signatures` only · sync all live fields of ruleset `25344511` · split ruleset sync into a separate issue.

**Answer:**
Engineer said "Go with your picks": sync all live fields of ruleset `25344511` (`required_signatures`, `require_extra_approval_for_unattributed_changes: true`, and `allowed_merge_methods: ["merge", "squash", "rebase"]`) into `.github/rulesets/default-branch.json`.

## Notes

- Triggered while clearing `/codeo:doctor --run-probes` warnings on `spark.lan` after #698 set `gate.appId: 6418965`.
- Live GitHub ruleset `25344511` was updated to include `{"type": "required_signatures"}` on 2026-12-27; `commit-signing` now reports ✅.

### Draft (step 6 review gate)

- **Title:** `chore(gate): run Linux suites in container runner and sync default-branch ruleset`
- **Issue Type:** _(none — user-owned repo has no Issue Types)_
- **Labels:** `chore`, `priority: medium`
- **Priority rationale:** `priority: medium` — worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits.

```markdown
### Description

Switch the three Linux gate suites (`containers`, `shellcheck`, and `tests`) in `.codeo/config.json` from `"runner": "host"` to `"runner": "container"` (dropping the now-unused host `preflight` on `shellcheck`), and sync `.github/rulesets/default-branch.json` with the live `main` branch ruleset (`25344511`), including `required_signatures`.

### Motivation / Context

In #698, `.codeo/config.json` pinned `gate.appId: 6418965` so `codeo/gate` posts commit statuses as a GitHub App. Because `containers`, `shellcheck`, and `tests` still use `"runner": "host"`, `/codeo:doctor` warns that untrusted PR suite code runs as the same OS user that holds read access to the GitHub App private key.

Separately, `required_signatures` was enabled on the live GitHub `main` branch ruleset (`25344511`) to satisfy `/codeo:doctor`'s `commit-signing` check, while `.github/rulesets/default-branch.json` does not yet reflect `required_signatures` or the live ruleset's `require_extra_approval_for_unattributed_changes` and `allowed_merge_methods` parameters.

### Key Requirements

- Update `.codeo/config.json` so the `containers`, `shellcheck`, and `tests` suites run with `"runner": "container"` (leaving the `mac` suite on `"runner": "macos"`).
- Remove the `"preflight": "bash tools/shellcheck.sh --check-host"` entry from the `shellcheck` suite, since container suites use the toolchain baked into the devcontainer image rather than host `shellcheck`.
- Verify all three container-runner suites (`containers`, `shellcheck`, and `tests`) execute cleanly under `codeo gate` with `runner: "container"`.
- Update `.github/rulesets/default-branch.json` to match live ruleset `25344511` (`required_signatures`, `require_extra_approval_for_unattributed_changes: true`, and `allowed_merge_methods: ["merge", "squash", "rebase"]`), keeping `~DEFAULT_BRANCH` scoped so `refs/heads/codeo-claim/**` and `refs/heads/codeo-live/**` remain excluded.

### Acceptance Criteria

- [ ] `.codeo/config.json` sets `"runner": "container"` on `containers`, `shellcheck`, and `tests`, and no suite uses `"runner": "host"`.
- [ ] `shellcheck` in `.codeo/config.json` no longer declares a host `preflight` command.
- [ ] `/codeo:doctor --run-probes` reports `gate` as ✅ (no `gate.appId` + `runner: "host"` warning) and `commit-signing` as ✅.
- [ ] `codeo gate run --dry-run` (or equivalent container-runner execution) passes `containers`, `shellcheck`, and `tests` inside containers.
- [ ] `.github/rulesets/default-branch.json` matches the active GitHub `main` ruleset (`25344511`), including `{"type": "required_signatures"}`, `require_extra_approval_for_unattributed_changes: true`, and `allowed_merge_methods: ["merge", "squash", "rebase"]`.
- [ ] All existing repository tests (`tests/run.sh`, `tools/shellcheck.sh`, `scripts/containers.sh --check`) pass.

### Out of Scope

- Changing the `mac` suite runner (`"runner": "macos"`) or `gate.macMode`.
- Configuring remote Linux worker offloading (`gate.linuxHost` / `gate.linuxMode`) or modifying pool scheduling.
- Modifying any GitHub rulesets other than `default-branch.json` (the live GitHub ruleset `25344511` already has `required_signatures` enabled).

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

- `.codeo/config.json` (`suites[]`, `gate.appId`)
- `.github/rulesets/default-branch.json` (live GitHub ruleset `25344511`)
- `scripts/doctor.sh` (`gate` `gate_app_host_warn` check, `commit-signing` check)
- Related issues/PRs: #689, #698, #615
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-27 — Q1-Q2 raised · cost: codeo 1.13.0 · 1m · gemini-4-neon-high 21k in + 699k cached / 3k out
- 2026-12-27 — Q1-Q2 answered, draft prepared for review gate · cost: codeo 1.13.0 · 2m · gemini-4-neon-high 33k in + 1.3M cached / 7k out

# Issue #765 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/765 |
| Updated | 2027-01-01 |

## Where this stands

Filed as [#765](https://github.com/kbajpai/codeo/issues/765) after explicit engineer approval at the Step 6 review gate. Intake dossier renamed from `new-doctor-host-readiness-checks.kbajpai` to `765`.

## Questions

### Q1 — Which of the four doctor checks should be included?

**Why it matters:** Determines which checks (`plugin-pin` install presence, host `.tools`, local `commit-signing` readiness, host `codeo` CLI freshness) become requirements and acceptance criteria.
**Options:** All four checks · Any subset of the four checks.

**Answer:**
All four checks (`plugin-pin` install presence, host `tools`, local `commit-signing`, host `codeo` CLI freshness).

### Q2 — Should this be filed as one combined issue or separate issues?

**Why it matters:** Determines whether to file one cohesive `doctor.sh` enhancement issue or split into four separate issues.
**Options:** One combined issue covering the selected doctor checks · Separate issues (one per check).

**Answer:**
One combined issue covering the selected doctor checks.

### Q3 — How should these new host-side checks affect doctor's status and exit code?

**Why it matters:** Determines whether missing/stale host readiness items warn (`⚠️`, exit 0) or block (`❌`, non-zero exit).
**Options:** Advisory warnings (`⚠️`, exit 0) on host checkouts — fail (`❌`) only if a host-runner suite explicitly needs a missing tool · Hard failures (`❌`, non-zero exit) for all · Advisory warnings (`⚠️`, exit 0) for all.

**Answer:**
Advisory warnings (`⚠️`, exit 0) on host checkouts — fail (`❌`) only if a host-runner suite explicitly needs a missing tool.

## Notes

### Draft (Step 6 review gate)

- **Title:** `feat(doctor): check installed plugin presence, host tools, local commit-signing, and host codeo CLI freshness`
- **Issue Type:** _(none — user-owned repository; `github.sh issue-types` returned empty)_
- **Labels:** `enhancement`
- **Priority:** `priority: medium` — _Rubric: "worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits." (Each condition can currently be inspected manually via `/codeo:meta --verbose`, `agy plugin list`, `git config`, or `codeo --version`, but missing them in `/codeo:doctor` produces false-green readiness checks on host checkouts.)_

#### Body

### Description

`/codeo:doctor` can currently report an all-green checkout on a host machine while missing four real readiness gaps that surface immediately during normal use:

1. **`plugin-pin` hides an uninstalled plugin via running-tree fallback:** In `scripts/doctor.sh`, `codeo_agy_installed_version || codeo_version` (and the Claude Code equivalent) silently falls back to the running repository's `plugin.json` when the plugin is not installed in the active engine's plugin directory (e.g., `~/.gemini/config/plugins/codeo` absent in `agy` mode). As a result, `plugin-pin` prints `✅ this plugin is 1.15.0, as plugin.ref pins` even when the plugin is not installed in Antigravity or Claude Code and its slash commands do not appear.
2. **`.tools` is skipped on host checkouts:** The `tools` check in `scripts/doctor.sh` currently runs only inside a dev container (and not in a sandbox or host checkout). On a host checkout where `.codeo/config.json` declares `.tools` (such as `shellcheck` and `python3`), a missing tool is completely invisible to `/codeo:doctor` (even though `/codeo:meta --verbose` flags it).
3. **`commit-signing` checks only the remote ruleset, not local git readiness:** When `baseBranch` enforces `required_signatures`, `commit-signing` reports `✅`, without checking whether the local git configuration has commit signing enabled (`commit.gpgsign`) and a signing key configured (`user.signingkey`), leaving an engineer to discover signing is unconfigured only when their first commit or push fails.
4. **Host `codeo` CLI presence and version freshness are unchecked:** On a host checkout, `/codeo:doctor` checks `gate` tools, `deps`, and `containers`, but does not check whether the `codeo` host command on `PATH` (typically `~/.local/bin/codeo`) is installed and matches `plugin.ref` / the project's `.devcontainer/codeo`.

### Motivation / Context

`/codeo:doctor` is the single readiness gate engineers rely on after setup, upgrades, or switching machines/engines (`claude` vs. `agy`). When all four conditions above go unreported on a host checkout, `doctor` returns all `✅` while slash commands are missing, local linters are absent, commits will be rejected as unsigned, or the host `codeo` binary is stale.

### Key Requirements

- **`plugin-pin` install presence:** Distinguish a plugin actually installed in the active engine's plugin directory (`agy` or `claude`) from a running-tree fallback. When the plugin is not installed in the active engine's plugin directory, report an advisory warning (`⚠️`, exit 0) naming the missing installation and pointing to the install command rather than reporting `✅` as if installed.
- **Host-checkout `tools` check:** Evaluate `.tools` from `.codeo/config.json` on host checkouts (and sandboxes) as well as dev containers, while preserving existing dev-container behavior (`❌` with Dockerfile guidance when missing inside a dev container). On a host checkout, missing `.tools` entries report as an advisory warning (`⚠️`, exit 0) by default, and fail (`❌`, non-zero exit) only when a configured `host`-runner suite explicitly requires a missing tool.
- **Local `commit-signing` readiness:** When `baseBranch` requires signed commits (`required_signatures`), check local git signing configuration (such as `commit.gpgsign` and `user.signingkey`). When local signing is not configured, report an advisory warning (`⚠️`, exit 0) with actionable guidance instead of an unqualified `✅`, without failing `doctor` or invoking interactive signing prompts.
- **Host `codeo` CLI freshness:** On a host checkout (not inside a container or sandbox), check whether `codeo` is on `PATH` and whether its version matches `plugin.ref` (and note when it is missing or behind/ahead of the pin or `.devcontainer/codeo`), reporting mismatches or absence as an advisory warning (`⚠️`, exit 0) with the update/install hint.
- **Non-breaking severity and portability:** All four additions follow the host-side advisory policy (`⚠️`, exit 0 — except a host-runner suite missing a required tool, which fails `❌`), work cleanly in both `claude` and `agy` host modes without invoking the other engine, preserve read-only behavior unless `--run-probes` is passed, and keep `doctor.sh` and its tests/docs (`docs/doctor` / `skills/doctor/SKILL.md` / `tests/doctor*.test.sh`) in sync.

### Acceptance Criteria

- [ ] When `codeo` is not installed in the active engine's plugin directory (e.g., `~/.gemini/config/plugins/codeo` absent in `agy` mode), `doctor.sh --markdown` reports `plugin-pin` as `⚠️` noting that the plugin is not installed in that engine (with install guidance) and exits 0 rather than reporting `✅` via a silent tree fallback.
- [ ] On a host checkout where `.codeo/config.json` lists `.tools`, `doctor.sh --markdown` reports a `tools` row: `✅` when all resolve, `⚠️` (exit 0) when a declared tool is missing and only non-host suites are configured, and `❌` (non-zero exit) when a `host`-runner suite requires a missing tool; existing dev-container `tools` behavior is unchanged.
- [ ] When `baseBranch` requires `required_signatures` and local git does not have commit signing configured (`commit.gpgsign` disabled/unset or `user.signingkey` unset), `doctor.sh --markdown` reports `commit-signing` as `⚠️` (exit 0) explaining that remote signing is required while local git signing is not configured; when both remote and local signing are configured, it reports `✅`.
- [ ] On a host checkout, `doctor.sh --markdown` checks the `codeo` host CLI on `PATH`, reporting `✅` when installed and matching `plugin.ref`, and `⚠️` (exit 0) with install/update guidance when missing or out of sync; the check is skipped inside dev containers and sandboxes.
- [ ] Automated tests in `tests/` cover all four checks (both passing and warning/failure paths across `claude` and `agy` modes), and doctor documentation is updated to list any new or changed rows.

### Out of Scope

- Changing existing dev-container `tools` failure behavior (`❌` with Dockerfile rebuild guidance) or `image` / `host-service` checks.
- Running live GPG/SSH test-signing operations or unlocking keychains/agents during `doctor.sh` (local signing checks inspect git configuration only, never trigger passphrase prompts).
- Auto-installing missing plugins, tools, or `codeo` CLI binaries from inside `doctor.sh` (`doctor.sh` remains strictly diagnostic).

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

- `scripts/doctor.sh`: `plugin-pin` (lines 511–545), `commit-signing` (lines 1278–1305), `tools` (lines 1673–1699), `deps` / `containers`
- `scripts/meta.sh`: `live_project_tools` (already checks `.tools` on host checkouts under `--verbose`)
- Related closed issues: `#615` (commit-signing ruleset check), `#554` (skip host-only probes in containers), `#491` (plugin-pin direct doctor run), `#740` (doctor row inventory)

## Outcome

- **Issue:** #765 — https://github.com/kbajpai/codeo/issues/765
- **Title:** `feat(doctor): add host readiness checks (plugin install, host tools, local signing, CLI freshness) and codeo doctor CLI command`
- **Labels:** `enhancement`, `priority: medium`
- **Open at intake:** none
- **Amendments:** 2027-01-01 — Added `codeo doctor` host CLI subcommand (`templates/containers/.devcontainer/codeo`, `cmd_gate`/`cmd_release` pattern, help, completions, `codeo.1` man page) per engineer request.

## Log

- 2027-01-01 — Q1–Q3 answered and draft prepared for review gate · cost: codeo 1.15.0 · 2m · gemini-4-neon-high 21k in + 965k cached / 2k out
- 2027-01-01 — Filed #765 and renamed intake dossier · cost: codeo 1.15.0 · 4m · gemini-4-neon-high 47k in + 3M cached / 12k out
- 2027-01-01 — Amended #765 to include `codeo doctor` CLI command · cost: codeo 1.15.0 · 15m · gemini-4-neon-high 397k in + 11M cached / 40k out

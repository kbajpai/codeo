# Issue #787 — issue

## Questions

### Q1 — Approve the draft?

- **Context:** from triage run 2027-01-02 Q4 (#765 and #766 leftovers).
- **Recommendation:** approve as drafted.

**Answer:**
approved as drafted (engineer, in the conversation, 2027-01-02).

## Draft

**Title:** fix(doctor): codeo doctor and codeo meta can report the wrong thing in edge cases

**Labels:** bug, priority: medium (the effect is limited to edge cases)

### Description

`codeo doctor` and `codeo meta` can report something untrue in a few edge cases, without saying they are unsure.

| Where | What is wrong |
|---|---|
| doctor, `tools` row | The host-runner token scan also matches argument tokens, and leaves out advisory-only missing tools when it fails on required ones. |
| doctor, `codeo-cli` row | The version parse drops a prerelease suffix (`1.15.0-dev` reads as `1.15.0`) and ignores the exit status of `codeo --version`. |
| `codeo doctor` | A relative `CODEO_ROOT` is resolved after changing into the project directory (`codeo release` shares the pattern). |
| meta | The `ANTIGRAVITY_*` check is narrower than the one in `lib/engine.sh`, so a note can be missed under `agy`. |
| meta, without `jq` | The `sed` fallback for the plugin version is greedy and can pick the wrong `"version"`. |
| meta | An invalid `CODEO_HOST_MODE` silently falls back to `claude`. |

### Motivation / Context

These commands exist to diagnose a setup. A false pass, a false failure or a wrong version sends the reader the wrong way.

### Key Requirements

- A row or field that cannot be established says so instead of showing a pass or a guessed value.
- Host detection agrees with `lib/engine.sh`.
- The host command stays Bash 3.2 and BSD safe.

### Acceptance Criteria

- [ ] The `tools` row does not flag a suite command's argument as a missing tool, and lists advisory-only missing tools when it also fails on a required one.
- [ ] A prerelease version is shown as such, and a failing `codeo --version` is not reported as a pass.
- [ ] A relative `CODEO_ROOT` resolves against the directory the command was run in, for `codeo doctor` and `codeo release`.
- [ ] meta detects `agy` from the same variables as `lib/engine.sh`, reports an invalid `CODEO_HOST_MODE`, and reads the right version without `jq`.
- [ ] Tests cover each case.

### Out of Scope

- The wording and test polish from the same two reviews.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` or `agy` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` or `agy` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container (Claude only; `agy` uses `--container`).** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `scripts/doctor.sh`, `scripts/meta.sh`, `.devcontainer/codeo`, `lib/engine.sh`.
- `.codeo/done/765/qc.md`, `.codeo/done/766/qc.md`. Found by triage on 2027-01-02.

## Outcome

Filed as #787.

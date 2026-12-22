# Issue draft — port-codeo-to-agy

| | |
|---|---|
| Draft | `new-port-codeo-to-agy.kbajpai` |
| Updated | 2026-12-21 |

## Where this stands

Round 2 (review gate): Q1–Q4 answered (engineer confirmed recommendations). Full issue draft (title, body with start section, labels, priority) recorded below and presented for explicit approval before filing on GitHub.

## Questions

### Q1 — What should "only Claude in Claude, only agy in agy" do to cross-engine features?

**Why it matters:** Today, Claude-hosted `codeo` can call `agy` through `scripts/review.sh` (second review on `qc`/`plan`/`issue`/`triage`, `agy map`, `agy tests`, `wiki`, and `gate.prReview`). Deciding whether cross-engine calls are removed outright, replaced by a strict mode switch, or kept opt-in changes both the core requirements and backward compatibility.
**Options:**
- Strict two-mode separation with no cross-engine calls at all (Claude-hosted runs only Claude; agy-hosted runs only agy)
- Two single-engine modes as the primary posture, while keeping an explicit opt-in cross-engine mode
- Also clarify whether "antigravity claude" means cross-CLI invocation (Claude calling `agy` and vice versa), or also restricting models inside `agy` (e.g., disallowing Claude models when running in `agy`)

**Answer:**
Two isolated host modes by default (`claude` when running in Claude Code, `agy` when running in Antigravity), with cross-engine usage gated behind an explicit opt-in (off by default). Isolation is at the runtime/CLI level (never invoking the other CLI by default), not restricting which models a user selects inside Antigravity itself. (Engineer confirmed recommendation.)

### Q2 — In each single-engine mode, what happens to the roles that currently call `agy` (`review.sh`: second review, `map`, `tests`, `wiki`, `gate.prReview`)?

**Why it matters:** Determines whether Claude mode needs Claude-backed implementations for `wiki`, `map`, `tests`, and `gate.prReview` (or disables/refuses them), and how independent review works at `/codeo:qc` (and advisory review at `plan`/`issue`/`triage`) when only one engine is permitted.
**Options:**
- Every role runs on the active host's own engine (Claude runs all roles in Claude mode; `agy` runs all roles in agy mode, with same-engine independent review)
- Disable/refuse the `agy`-specific roles and second-reviewer cues in Claude mode, and run them on `agy` in agy mode
- Mix by role (specify which roles keep parity vs are disabled in each mode)

**Answer:**
Keep everything single-engine on the active host without building a `claude -p` backend yet: `/codeo:qc` independent review runs on the active host's own engine; advisory draft reviews (`plan`, `issue`, `triage`) are off by default unless cross-engine opt-in is enabled; `map`, `tests`, `wiki`, and `gate.prReview` run natively on `agy` in `agy` mode and are skipped/refused cleanly in `claude` mode (unless cross-engine opt-in is enabled). (Engineer confirmed recommendation.)

### Q3 — Should this be one issue or split into smaller issues (building on Spike #362)?

**Why it matters:** Spike #362 (`docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`) breaks full `agy` parity into distinct parts: native plugin manifest & install/pinning, hook adapter, host-neutral skills & plugin-root resolution, `agy` transcripts for `usage.sh`/`clock.sh`, and host-mode isolation across skills/scripts/containers/docs. Sizing decides how concrete the acceptance criteria are and whether any slices belong in Out of Scope.
**Options:**
- One issue covering the full port and two-mode isolation end-to-end
- One issue for a scoped first milestone, with named slices in Out of Scope as follow-ups
- Separate issues filed per slice

**Answer:**
Split into 3 focused milestones and file Issue 1 now: native `agy` plugin manifest/install + hook adapter + all 12 host-neutral skills + two-mode engine isolation. Put `agy` transcripts (`usage.sh`/`clock.sh`) and devcontainer/host CLI/docs parity (plus optional `claude -p` backend) in Out of Scope as planned follow-ups. (Engineer confirmed recommendation.)

### Q4 — Which runtime surfaces and parity capabilities are required for "done"?

**Why it matters:** Defines the acceptance criteria boundary across `agy` CLI vs Antigravity App/IDE (the App was not tested in #362), devcontainers & host `codeo` CLI (`install.sh`, `codeo open`/`init`/`gate`, `doctor`), `superpowers`, and `usage.sh`/`clock.sh` token/time tracking.
**Options:**
- Full parity on `agy` CLI (all 12 skills, hooks, devcontainers/CLI, `doctor`, `usage.sh`/`clock.sh`), with Antigravity App/IDE out of scope or best-effort
- Both `agy` CLI and Antigravity App/IDE required
- Core skills + hooks + two-mode enforcement first, deferring `usage.sh`/`clock.sh` and/or devcontainer/CLI wiring

**Answer:**
Target `agy` CLI (terminal & devcontainers) for acceptance criteria; treat Antigravity App/IDE as best-effort / out of scope for acceptance verification. (Engineer confirmed recommendation.)

## Notes

- Checked open issues (4 open: #339, #554, #555, #556) — no duplicate.
- Prior spike #362 (`docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`) recorded agy 1.6.1 / claude 2.1.353 behavior for plugins, hooks, env (`PLUGIN_ROOT` set in hooks, absent in skill `run_command`), skills (`superpowers` installs, namespaced skills invoke), transcripts (`transcript_full.jsonl` + separate subagent transcripts), and `claude -p`.
- Observed live in this session: running `usage.sh issue` inside agy exits 1 (`CLAUDE_CODE_SESSION_ID is unset — run this from inside Claude Code`).
- `github.sh issue-types` returned empty (user-owned repo has no Issue Types); `issue.priority` is `true`; `review.sh default` returned `unset`.

### Draft for Review Gate (2026-12-21)

- **Title:** `Port codeo plugin, hooks, and skills to Antigravity (agy) with single-engine host modes`
- **Issue Type:** _(none — repository has no Issue Types)_
- **Labels:** `enhancement`, `agy`, `priority: medium`
- **Priority rationale:** `priority: medium` — worth doing; there is a workaround (`codeo` runs end-to-end in Claude Code today), and nothing in flight is blocked.

#### Body

### Description

Port `codeo` so its plugin manifest, hooks, and all 12 workflow skills run natively in Antigravity (`agy` CLI) the same way they run in Claude Code today, and introduce two isolated single-engine host modes — `claude` (when running in Claude Code) and `agy` (when running in Antigravity) — so by default each host only invokes its own engine, with cross-engine usage gated behind an explicit opt-in.

### Motivation / Context

Today, `codeo` is packaged and written as a Claude Code plugin (`.claude-plugin/plugin.json`, `hooks/hooks.json`, `${CLAUDE_PLUGIN_ROOT}` in skill shell commands, Claude tool/model names), while `agy` is only wired in as an external helper called from Claude via `scripts/review.sh`, `scripts/wiki.sh`, and `scripts/gate.sh`. An engineer cannot run the `codeo` pipeline inside `agy`, and a Claude-hosted session can reach out to `agy` through cues, `CODEO_REVIEW_DEFAULT`, or `agy`-backed roles.

Spike #362 (`docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`) already tested `agy 1.6.1` against `codeo`'s assumptions and established the concrete gaps that block native execution:
- A Claude-only plugin fails `agy plugin validate`; `agy` expects a root `plugin.json` and `hooks.json` (while Claude Code uses `.claude-plugin/plugin.json`).
- `agy` hook payloads use camelCase keys, `agy` tool names (`edit_file`, `write_file`, `read_file`, `run_command`, `invoke_subagent`), `PLUGIN_ROOT` in hook environments, and `{"decision":"deny","reason":...}` to block (and fail open on missing script, non-zero exit, or invalid JSON).
- `agy` does not pass `PLUGIN_ROOT` (or `CLAUDE_PLUGIN_ROOT`) into shell commands executed from a `SKILL.md`, and `agy` has no Claude `Skill` tool (though namespaced `/plugin:skill` invocation and text-driven skill chaining work, and `superpowers` installs under `agy`).
- `agy plugin validate` accepts only `inherit`, `flash_lite`, `flash`, and `pro` for agent `model:` fields (rejecting Claude model aliases such as `opus`/`sonnet`/`haiku`).

With both runtimes supported, default single-engine isolation ensures a Claude session never invokes or requires `agy` and an `agy` session never invokes or requires `claude`, while preserving existing cross-engine review workflows behind an explicit opt-in.

### Key Requirements

1. **Dual-host plugin packaging and doctor checks**
   - The `codeo` repository must install and validate cleanly as a native `agy` plugin alongside continuing to work unchanged as a Claude Code plugin.
   - `/codeo:doctor` (and plugin health checks) must validate the active host's plugin installation without requiring the other host's CLI or credentials when running in single-engine mode.

2. **Hook parity under `agy`**
   - All existing `codeo` hooks (`home-guard`, `subagent-model`, `live-signal`) must enforce under both Claude Code and `agy`, translating `agy`'s camelCase payloads, tool names, environment variables, and `deny` response format without regressing Claude Code behavior.
   - Subagent model configuration must map cleanly to `agy`'s accepted model tiers/names when running in `agy` mode while preserving Claude model behavior in `claude` mode.
   - Because `agy` hooks fail open on errors (Spike #362 A8), the hook adapter must guard against accidental fall-through on expected error paths and document the remaining fail-open limit honestly.

3. **Host-neutral skills (all 12 skills)**
   - Every skill under `skills/` (`issue`, `init`, `plan`, `implement`, `qc`, `close`, `triage`, `doctor`, `cleanup`, `setup`, `meta`, `wiki`) must work end-to-end when invoked inside `agy` CLI as well as Claude Code.
   - Skills must resolve the plugin's script and doc paths reliably under both hosts without assuming `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT` is exported into a skill's shell environment.
   - Skill instructions must avoid Claude-only tool, subagent, or invocation assumptions where `agy` differs (including `superpowers` skill invocation and background execution guidance).

4. **Two isolated host modes by default, with explicit cross-engine opt-in**
   - `codeo` must operate in two host modes — `claude` (when running in Claude Code) and `agy` (when running in Antigravity) — with **single-engine isolation as the default** in both modes:
     - In `claude` mode (default): only Claude is used. Any cross-engine `agy` cue (`agy`, `both`, `CODEO_REVIEW_DEFAULT`), `agy map`, `agy tests`, `/codeo:wiki` `agy` generation, or `gate.prReview` invocation of `agy` is skipped or refused cleanly with a clear message naming the single-engine default and how to opt in.
     - In `agy` mode (default): only `agy` is used. `claude` is never invoked or required; independent review at `/codeo:qc` and all `agy`-backed roles (`map`, `tests`, `wiki`, `gate.prReview`) run natively on `agy`.
   - Runtime isolation governs which CLI/host is invoked — it does not restrict which models a user selects inside Antigravity itself.
   - An explicit opt-in switch (off by default) allows cross-engine `agy` usage from `claude` mode for engineers who still want `agy` as a second reviewer or helper without deleting existing `review.sh` / `--boundary` capabilities.
   - In single-engine mode, `/codeo:qc` performs its independent review using the active host's own engine, and advisory draft reviews at `/codeo:plan`, `/codeo:issue`, and `/codeo:triage` are off by default (running only when cross-engine opt-in is enabled).

5. **Target runtime and backward compatibility**
   - Target runtime for acceptance verification is `agy` CLI (terminal and devcontainers) alongside Claude Code.
   - Existing Claude Code workflows, dossier formats, lock/claim semantics, and `tests/run.sh` shell test suite must remain intact (aside from cross-engine `agy` calls now requiring explicit opt-in when in `claude` mode).

### Acceptance Criteria

- [ ] `codeo` installs and validates cleanly under `agy` CLI (`agy plugin validate` and `agy plugin install`) while continuing to validate and load cleanly under Claude Code with no regression to existing Claude workflows.
- [ ] Under `agy`, `home-guard` denies disallowed project edits in a home checkout, `live-signal` updates/clears the live heartbeat on `agy` lifecycle events, and `subagent-model` handles `agy` subagent invocations without error — and all existing Claude hook tests continue to pass.
- [ ] All 12 skills under `skills/` resolve `codeo` scripts and docs and execute their workflow without relying on `CLAUDE_PLUGIN_ROOT` being set in the skill's shell environment.
- [ ] Running a full workflow (`issue` -> `init` -> `plan` -> `implement` -> `qc` -> `close`, plus `triage`, `doctor`, `cleanup`, `setup`, `meta`, `wiki`) inside `agy` CLI completes without requiring `claude` to be installed or signed in, and never invokes `claude`.
- [ ] In `claude` mode with default settings, `codeo` never invokes `agy` and `/codeo:doctor` does not require `agy` to be installed or signed in; cross-engine `agy` cues (`agy`, `both`, `CODEO_REVIEW_DEFAULT`), `agy map`, `agy tests`, `/codeo:wiki`, and `gate.prReview` report cleanly that single-engine mode is active and how to opt in.
- [ ] When the explicit cross-engine opt-in is enabled in `claude` mode, existing `agy` second-reviewer, `map`, `tests`, `wiki`, and `gate.prReview` workflows continue to work as before (preserving manifest checks, consent prompts, and `--boundary` support).
- [ ] In `agy` mode, `/codeo:qc` performs independent review on `agy`, and `map`, `tests`, `wiki`, and `gate.prReview` run natively on `agy` without requiring `claude`.
- [ ] `bash tests/run.sh` passes with automated test coverage for the dual plugin layout, `agy` hook adapter payloads/responses, plugin-root resolution, and single-engine vs opt-in cross-engine mode enforcement.

### Out of Scope

- **`agy` transcript parsing for `usage.sh` and `clock.sh`** (follow-up issue: `usage.sh` / `clock.sh` continuing to degrade gracefully to `cost: unavailable` in `agy` mode is acceptable for this issue).
- **Devcontainer templates, `install.sh`, and host `codeo` CLI single-engine mode wiring & full user-facing docs/wiki refresh** (follow-up issue, beyond minimal setup/doctor support needed for this issue).
- **Antigravity App / IDE GUI verification** (best-effort through the shared plugin/skill layout; acceptance verification targets `agy` CLI).
- **A `claude -p` read-only review backend** for running `review.sh` / `wiki` / `gate.prReview` as headless `claude` in `claude`-only mode or as a second reviewer from `agy` (deferred until `claude -p` sandboxing and hook suppression from Spike #362 A16 are settled in a separate issue).
- **Restricting which models a user selects inside Antigravity** (mode isolation is at the runtime/CLI level, not model-family policing inside `agy`).

### Open Questions

Unresolved technical questions from Spike #362 left for `/codeo:plan` to settle with the codebase open:

- How should skills reliably locate `codeo`'s installed plugin directory inside an `agy` `run_command` shell where `PLUGIN_ROOT` is not exported (Spike #362 A11)?
- How should plugin version pinning and `/codeo:doctor` pin verification work under `agy`, given `agy plugin install` had no git `@tag` pin syntax and stored no repo/ref metadata in `agy 1.6.1` (Spike #362 A3, A4)?
- What warnings does `claude plugin validate` emit on a dual-manifest repository, and does Claude Code load the dual layout cleanly at runtime (Spike #362 A2)?
- What output format and failure semantics do non-`PreToolUse` `agy` hooks (`PostToolUse`, `SessionStart`, `Stop`, `PreInvocation`, `PostInvocation`) accept (Spike #362 A8)?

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

- Spike #362 findings: `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`
- Second-reviewer & deferred-work design doc: `docs/review-engine.md`
- Current Claude plugin manifest and hooks: `.claude-plugin/plugin.json`, `hooks/hooks.json`, `hooks/home-guard.sh`, `hooks/subagent-model.sh`, `hooks/live-signal.sh`
- Current skills: `skills/*/SKILL.md`

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-21 — Q1–Q4 raised · cost: unavailable
- 2026-12-21 — Q1–Q4 answered; issue draft recorded for review gate · cost: unavailable

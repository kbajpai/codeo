# Issue #558 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/558 |
| Updated | 2026-12-21 |

## Where this stands

Filed as `#558` (`https://github.com/kbajpai/codeo/issues/558`). Dossier renamed from `new-port-codeo-to-agy.kbajpai` to `558` on `codeo/intake`.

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

## Outcome

- **Issue:** #558 — https://github.com/kbajpai/codeo/issues/558
- **Title:** Port codeo plugin, hooks, and skills to Antigravity (agy) with single-engine host modes
- **Labels:** `enhancement`, `agy`, `priority: medium`
- **Issue Type:** none (user-owned repository)
- **Scope:** Milestone 1 of the `agy` port — dual plugin manifest & `doctor` checks, `agy` hook adapter (`home-guard`, `subagent-model`, `live-signal`), all 12 skills made host-neutral without `${CLAUDE_PLUGIN_ROOT}` shell dependency, and two isolated default host modes (`claude` and `agy`) with explicit cross-engine opt-in. Target runtime is `agy` CLI alongside Claude Code.
- **Follow-ups recorded in Out of Scope:** `agy` transcripts for `usage.sh`/`clock.sh`; devcontainer templates/`install.sh`/host CLI single-engine mode wiring & docs/wiki refresh; Antigravity App/IDE GUI verification; `claude -p` read-only review backend.

## Log

- 2026-12-21 — Q1–Q4 raised · cost: unavailable
- 2026-12-21 — Q1–Q4 answered; issue draft recorded for review gate · cost: unavailable
- 2026-12-21 — filed #558 and renamed dossier from new-port-codeo-to-agy.kbajpai · cost: unavailable

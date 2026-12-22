# Issue draft — port-codeo-to-agy

| | |
|---|---|
| Draft | `new-port-codeo-to-agy.kbajpai` |
| Updated | 2026-12-21 |

## Where this stands

Round 1: restated the request, checked existing issues and Spike #362 findings (`docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`), and raised Q1–Q4 to settle mode semantics, role behavior, issue scope/sizing, and target runtime surface before drafting the issue.

## Questions

### Q1 — What should "only Claude in Claude, only agy in agy" do to cross-engine features?

**Why it matters:** Today, Claude-hosted `codeo` can call `agy` through `scripts/review.sh` (second review on `qc`/`plan`/`issue`/`triage`, `agy map`, `agy tests`, `wiki`, and `gate.prReview`). Deciding whether cross-engine calls are removed outright, replaced by a strict mode switch, or kept opt-in changes both the core requirements and backward compatibility.
**Options:**
- Strict two-mode separation with no cross-engine calls at all (Claude-hosted runs only Claude; agy-hosted runs only agy)
- Two single-engine modes as the primary posture, while keeping an explicit opt-in cross-engine mode
- Also clarify whether "antigravity claude" means cross-CLI invocation (Claude calling `agy` and vice versa), or also restricting models inside `agy` (e.g., disallowing Claude models when running in `agy`)

**Answer:**

### Q2 — In each single-engine mode, what happens to the roles that currently call `agy` (`review.sh`: second review, `map`, `tests`, `wiki`, `gate.prReview`)?

**Why it matters:** Determines whether Claude mode needs Claude-backed implementations for `wiki`, `map`, `tests`, and `gate.prReview` (or disables/refuses them), and how independent review works at `/codeo:qc` (and advisory review at `plan`/`issue`/`triage`) when only one engine is permitted.
**Options:**
- Every role runs on the active host's own engine (Claude runs all roles in Claude mode; `agy` runs all roles in agy mode, with same-engine independent review)
- Disable/refuse the `agy`-specific roles and second-reviewer cues in Claude mode, and run them on `agy` in agy mode
- Mix by role (specify which roles keep parity vs are disabled in each mode)

**Answer:**

### Q3 — Should this be one issue or split into smaller issues (building on Spike #362)?

**Why it matters:** Spike #362 (`docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`) breaks full `agy` parity into distinct parts: native plugin manifest & install/pinning, hook adapter, host-neutral skills & plugin-root resolution, `agy` transcripts for `usage.sh`/`clock.sh`, and host-mode isolation across skills/scripts/containers/docs. Sizing decides how concrete the acceptance criteria are and whether any slices belong in Out of Scope.
**Options:**
- One issue covering the full port and two-mode isolation end-to-end
- One issue for a scoped first milestone, with named slices in Out of Scope as follow-ups
- Separate issues filed per slice

**Answer:**

### Q4 — Which runtime surfaces and parity capabilities are required for "done"?

**Why it matters:** Defines the acceptance criteria boundary across `agy` CLI vs Antigravity App/IDE (the App was not tested in #362), devcontainers & host `codeo` CLI (`install.sh`, `codeo open`/`init`/`gate`, `doctor`), `superpowers`, and `usage.sh`/`clock.sh` token/time tracking.
**Options:**
- Full parity on `agy` CLI (all 12 skills, hooks, devcontainers/CLI, `doctor`, `usage.sh`/`clock.sh`), with Antigravity App/IDE out of scope or best-effort
- Both `agy` CLI and Antigravity App/IDE required
- Core skills + hooks + two-mode enforcement first, deferring `usage.sh`/`clock.sh` and/or devcontainer/CLI wiring

**Answer:**

## Notes

- Checked open issues (4 open: #339, #554, #555, #556) — no duplicate.
- Prior spike #362 (`docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`) recorded agy 1.6.1 / claude 2.1.353 behavior for plugins, hooks, env (`PLUGIN_ROOT` set in hooks, absent in skill `run_command`), skills (`superpowers` installs, namespaced skills invoke), transcripts (`transcript_full.jsonl` + separate subagent transcripts), and `claude -p`.
- Observed live in this session: running `usage.sh issue` inside agy exits 1 (`CLAUDE_CODE_SESSION_ID is unset — run this from inside Claude Code`).

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-21 — Q1–Q4 raised · cost: unavailable

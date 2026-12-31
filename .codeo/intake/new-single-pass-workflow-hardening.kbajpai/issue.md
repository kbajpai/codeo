# Issue draft — single-pass-workflow-hardening

| | |
|---|---|
| Draft | `new-single-pass-workflow-hardening.kbajpai` |
| Updated | 2026-12-30 |

## Where this stands

Q1–Q3 answered ("All Suggested"). Full draft recorded below and presented at the review gate; awaiting explicit engineer approval. Nothing has been filed on GitHub yet.

## Questions

### Q1 — Should `AGENTS.md` / `CLAUDE.md` be added for the `codeo` repository only, or also generated as a starter template by `/codeo:setup`?

**Why it matters:** Currently `codeo` has no root `AGENTS.md` or `CLAUDE.md`, so project-specific traps (template stamping, `dossier-check.sh` / `qc-verdict.sh`, footprint completeness, Bash 3.2/macOS portability, no Python in committed code) live only in `CONTRIBUTING.md`.
**Options:**
- **This repository only (recommended):** add a concise root `AGENTS.md` (with `CLAUDE.md` pointing to or mirroring it) for `kbajpai/codeo` only; leave `/codeo:setup` templates out of scope.
- **This repository + `/codeo:setup` starter template:** also scaffold a generic `AGENTS.md` for adopter repos.

**Answer:** This repository only (recommended).

### Q2 — Should `/codeo:implement`'s fast mechanical pre-flight block hand-off to `/codeo:qc` or only warn?

**Why it matters:** Right now `/codeo:implement` runs only `suites[].build` (which is `true` here) and defers mechanical checks (`overlap.sh --outside`, `dossier-check.sh`, `containers.sh --check` when container files changed) to `/codeo:qc`, wasting a full QC + reviewer pass on avoidable mechanical omissions.
**Options:**
- **Fix before handing off (recommended):** `/codeo:implement` runs fast (<5 s) structural checks (`overlap.sh --outside` warning/reporting, `dossier-check.sh`, and template sync check when container files are touched) and fixes mechanical gaps within its scope before writing `implement.md` and handing off to `/codeo:qc` (while still never grading its own tests or acceptance criteria).
- **Report only:** run the checks and record any findings in `implement.md` without blocking hand-off.

**Answer:** Fix before handing off (recommended).

### Q3 — Should the QC reviewer prompt guard (`qc/SKILL.md`) forbid running the full `tests/run.sh` suite?

**Why it matters:** When `/codeo:qc` runs the full `bash tests/run.sh` in parallel with the independent code reviewer subagent, a reviewer that also launches `bash tests/run.sh` doubles worker contention and causes 600s timeouts and load flakes.
**Options:**
- **Yes (recommended):** explicitly instruct the independent reviewer in `skills/qc/SKILL.md` not to run the full test suite (`tests/run.sh` or full suite commands), keeping it focused on the diff, acceptance criteria, and at most narrow read-only or single-file checks.
- **No, leave `skills/qc/SKILL.md` unchanged.**

**Answer:** Yes (recommended).

## Draft

- **Title:** `chore(workflow): single-pass hardening — AGENTS.md/CLAUDE.md, implement pre-flight, and QC reviewer guard`
- **Issue Type:** none (user-owned repository has no Issue Types)
- **Labels:** `enhancement`, `priority: medium`
- **Priority:** `medium` — worth doing; improves single-pass accuracy and prevents avoidable QC round trips, with manual discipline as the workaround.

### Description

Workflow runs (especially iterative multi-round sessions) frequently spend an extra `/codeo:qc` → `/codeo:implement` or `/codeo:plan` cycle on preventable mechanical issues rather than real design or logic defects:

1. **No root `AGENTS.md` / `CLAUDE.md` in `kbajpai/codeo`:** Project-specific Pass-1 traps (running `dossier-check.sh` and `qc-verdict.sh` before PR, running `tools/man-embed.sh` + `scripts/containers.sh --stamp` + `--force` after template edits, keeping `plan.md`'s `### Footprint` complete, Bash 3.2/macOS portability, `set -euo pipefail` hazards, and the no-Python rule for committed files) currently live only inside `CONTRIBUTING.md` and are easy to miss unless an agent explicitly reads it in full.
2. **Mechanical drift deferred from `/codeo:implement` to `/codeo:qc`:** In repositories like `codeo` where `suites[].build` is `true`, `/codeo:implement` currently hands off without checking fast mechanical invariants (`overlap.sh --outside <N>`, `dossier-check.sh .codeo/<N>`, and `containers.sh --check` when container templates/scripts changed), causing avoidable QC send-backs (e.g., files missing from `plan.md`'s footprint or missing dossier log fields).
3. **Independent QC reviewers re-running full `tests/run.sh` in parallel:** Because `/codeo:qc` runs full configured suites (step 4) in parallel with the independent code reviewer subagent (step 7), a reviewer that also executes full `bash tests/run.sh` doubles worker contention, causing 600 s test timeouts and load-induced flakes.

### Motivation / Context

Eliminating mechanical bounce-backs and parallel test-suite contention improves single-pass accuracy and cuts end-to-end issue turnaround across both `claude` and `agy` engines without weakening the separation between implementation and independent QC grading.

### Key Requirements

- **Root `AGENTS.md` and `CLAUDE.md` for `kbajpai/codeo`:** Add a concise, high-signal root `AGENTS.md` (with `CLAUDE.md` pointing to or mirroring it so both Claude Code and Antigravity load it automatically at session start) summarizing the repository's non-obvious Pass-1 rules and linking to `CONTRIBUTING.md` for full details.
- **Fast mechanical pre-flight in `/codeo:implement`:** Before writing `implement.md`'s `## Outcome` and handing off to `/codeo:qc`, have `skills/implement/SKILL.md` run fast, non-grading structural checks and fix mechanical gaps within scope before hand-off:
  - `scripts/dossier-check.sh .codeo/<N>` (catching dossier structure or `## Log` format drift before archiving),
  - `scripts/overlap.sh --outside <N>` (surfacing any modified file outside `plan.md`'s footprint so unintended edits are reverted or plan gaps are flagged before QC), and
  - `scripts/containers.sh --check` when the branch touches `templates/containers/**` or `.devcontainer/**` (catching unstamped or out-of-sync container scripts).
  - `/codeo:implement` must still never run full test suites or grade acceptance criteria (preserving rule `implement-09`).
- **QC reviewer suite-contention guard in `/codeo:qc`:** Update `skills/qc/SKILL.md` (step 7 reviewer prompt instructions) to explicitly instruct the independent reviewer not to run the full test suite (`tests/run.sh` or full suite test commands) while QC step 4 is running it—limiting the reviewer to inspecting the diff, acceptance criteria, invariants, and at most targeted single-file or read-only checks.

### Acceptance Criteria

- [ ] Root `AGENTS.md` and `CLAUDE.md` exist in `kbajpai/codeo`, are kept concise and consistent with `CONTRIBUTING.md`, and cover template stamping (`man-embed.sh` / `containers.sh --stamp` / `--force`), dossier checks (`dossier-check.sh` / `qc-verdict.sh`), footprint discipline (`overlap.sh --outside`), Bash 3.2/macOS portability, `set -euo pipefail` safety, and the plain-bash (no Python) rule.
- [ ] `skills/implement/SKILL.md` specifies a fast mechanical pre-flight (`dossier-check.sh`, `overlap.sh --outside`, and conditional `containers.sh --check`) before step 8, fixing mechanical gaps within scope before handing off while preserving rule `implement-09` (no self-grading of test suites or acceptance criteria).
- [ ] `skills/qc/SKILL.md` step 7 explicitly instructs the independent reviewer not to run the full test suite (`tests/run.sh` / full suite commands) concurrently with QC step 4.
- [ ] Documentation (`docs/skills.md` if behavior descriptions change) and skill tests (`tests/implement-skill.test.sh`, `tests/qc-skill.test.sh`, `tests/skills-doc.test.sh`, `tests/run.sh`) pass cleanly.

### Out of Scope

- Scaffolding `AGENTS.md` / `CLAUDE.md` templates for adopter repositories via `/codeo:setup`.
- Changing `/codeo:qc`'s grading criteria or letting `/codeo:implement` execute full test suites.
- Modifying `CONTRIBUTING.md` beyond linking if needed.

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

- `CONTRIBUTING.md`
- `skills/implement/SKILL.md` (step 6, rule `implement-09`)
- `skills/qc/SKILL.md` (step 7, rule `qc-06`)
- Observed in `#739` (concurrent full `tests/run.sh` contention during QC) and `#745` (missing footprint paths caught at QC round 2)

## Outcome

_Pending — awaiting review gate approval._

## Log

- 2026-12-30 — Q1–Q3 raised in intake draft `new-single-pass-workflow-hardening.kbajpai` · cost: unavailable · time: unavailable
- 2026-12-30 — Q1–Q3 answered (all recommended); full draft recorded for review gate · cost: unavailable · time: unavailable

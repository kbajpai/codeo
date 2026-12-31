# Issue #750 — issue

| | |
|---|---|
| Issue | `#750` |
| URL | https://github.com/kbajpai/codeo/issues/750 |
| Updated | 2026-12-30 |

## Where this stands

Filed as [#750](https://github.com/kbajpai/codeo/issues/750) and moved to Backlog on the project board.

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

## Outcome

Filed on `kbajpai/codeo` as [#750](https://github.com/kbajpai/codeo/issues/750) with labels `enhancement`, `priority: medium`, start section filled with `#750`, and placed in Backlog on the project board.

## Log

- 2026-12-30 — Q1–Q3 raised in intake draft `new-single-pass-workflow-hardening.kbajpai` · cost: unavailable · time: unavailable
- 2026-12-30 — Q1–Q3 answered (all recommended); full draft recorded for review gate · cost: unavailable · time: unavailable
- 2026-12-30 — Approved by engineer; filed as #750 (https://github.com/kbajpai/codeo/issues/750), start section patched, intake dossier renamed to 750 · cost: unavailable · time: unavailable

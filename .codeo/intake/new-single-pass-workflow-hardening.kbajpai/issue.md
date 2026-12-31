# Issue draft — single-pass-workflow-hardening

| | |
|---|---|
| Draft | `new-single-pass-workflow-hardening.kbajpai` |
| Updated | 2026-12-30 |

## Where this stands

Q&A pass open (Q1–Q3). Nothing has been filed on GitHub yet.

## Questions

### Q1 — Should `AGENTS.md` / `CLAUDE.md` be added for the `codeo` repository only, or also generated as a starter template by `/codeo:setup`?

**Why it matters:** Currently `codeo` has no root `AGENTS.md` or `CLAUDE.md`, so project-specific traps (template stamping, `dossier-check.sh` / `qc-verdict.sh`, footprint completeness, Bash 3.2/macOS portability, no Python in committed code) live only in `CONTRIBUTING.md`.
**Options:**
- **This repository only (recommended):** add a concise root `AGENTS.md` (with `CLAUDE.md` pointing to or mirroring it) for `kbajpai/codeo` only; leave `/codeo:setup` templates out of scope.
- **This repository + `/codeo:setup` starter template:** also scaffold a generic `AGENTS.md` for adopter repos.

**Answer:**

### Q2 — Should `/codeo:implement`'s fast mechanical pre-flight block hand-off to `/codeo:qc` or only warn?

**Why it matters:** Right now `/codeo:implement` runs only `suites[].build` (which is `true` here) and defers mechanical checks (`overlap.sh --outside`, `dossier-check.sh`, `containers.sh --check` when container files changed) to `/codeo:qc`, wasting a full QC + reviewer pass on avoidable mechanical omissions.
**Options:**
- **Fix before handing off (recommended):** `/codeo:implement` runs fast (<5 s) structural checks (`overlap.sh --outside` warning/reporting, `dossier-check.sh`, and template sync check when container files are touched) and fixes mechanical gaps within its scope before writing `implement.md` and handing off to `/codeo:qc` (while still never grading its own tests or acceptance criteria).
- **Report only:** run the checks and record any findings in `implement.md` without blocking hand-off.

**Answer:**

### Q3 — Should the QC reviewer prompt guard (`qc/SKILL.md`) forbid running the full `tests/run.sh` suite?

**Why it matters:** When `/codeo:qc` runs the full `bash tests/run.sh` in parallel with the independent code reviewer subagent, a reviewer that also launches `bash tests/run.sh` doubles worker contention and causes 600s timeouts and load flakes.
**Options:**
- **Yes (recommended):** explicitly instruct the independent reviewer in `skills/qc/SKILL.md` not to run the full test suite (`tests/run.sh` or full suite commands), keeping it focused on the diff, acceptance criteria, and at most narrow read-only or single-file checks.
- **No, leave `skills/qc/SKILL.md` unchanged.**

**Answer:**

## Outcome

_Pending — Q1–Q3 open._

## Log

- 2026-12-30 — Q1–Q3 raised in intake draft `new-single-pass-workflow-hardening.kbajpai` · cost: unavailable · time: unavailable

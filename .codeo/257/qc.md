# Issue #257 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 |
| Branch | `docs/257-correct-wording-leftovers-239-243` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 stopped at step 2. `overlap.sh 257` printed new overlaps with #262, #263 and #264: each has planned since #257's plan and lists files #257 edits. Q1-Q3 ask how to handle them. No build, suite, criterion check or review has run yet. Once Q1-Q3 are answered, QC resumes from step 2.

## Questions

### Q1 — #262 also edits `.devcontainer/README.md` and `docs/container-templates.md`: proceed, sequence, or re-scope?

**What overlaps** (as `overlap.sh 257` printed it): #262 `.devcontainer/README.md`, `docs/container-templates.md`, `glob:.devcontainer/README.md`, `glob:docs/container-templates.md`. #262 is on branch `feat/262-add-codeo-update-dry-run`, assignee kbajpai, step `plan` finished and waiting on `/codeo:implement`. So far it has changed only its plan. Its own Q5 already chose *proceed and coordinate* with #257 (`sequenced: beside #257`).
**Why it matters:** #257 changes `.devcontainer/README.md` at the meta paragraph (line 256) and *Your toolchain* (line 308), and `docs/container-templates.md` at lines 48, 128 and 132 (the `containers` check). #262 edits the `codeo update` paragraph and the `CODEO_RAW_URL` sentences. Those are different paragraphs, so a merge is likely clean, and whichever branch merges second resolves any textual conflict. *Sequence after #262* would hold this branch, which is ready, until #262 merges.
**Options:** proceed and coordinate (recommended: the edits are in different paragraphs, and #262 chose the same) · sequence after #262 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)
### Q2 — #263 also edits `.devcontainer/README.md` and `docs/container-templates.md`: proceed, sequence, or re-scope?

**What overlaps** (as `overlap.sh 257` printed it): #263 `.devcontainer/README.md`, `docs/container-templates.md`, `glob:.devcontainer/README.md`, `glob:docs/container-templates.md`. #263 is on branch `feat/263-ship-bash-zsh-completions-codeo`, assignee kbajpai, step `plan` finished and waiting on `/codeo:implement`. So far it has changed only its plan. Its own Q5 already chose *proceed and coordinate* with #257 (`sequenced: beside #257`).
**Why it matters:** as in Q1. #257's lines are the meta and toolchain paragraphs and the `containers` check sentences. #263's plan says its edits are on different lines (the install and completion text).
**Options:** proceed and coordinate (recommended) · sequence after #263 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)
### Q3 — #264 also edits `.devcontainer/README.md` and `CONTRIBUTING.md`: proceed, sequence, or re-scope?

**What overlaps** (as `overlap.sh 257` printed it): #264 `.devcontainer/README.md`, `CONTRIBUTING.md`, `glob:.devcontainer/README.md`, `glob:CONTRIBUTING.md`. #264 is on branch `fix/264-one-codeo-update-should-install`, assignee kbajpai, step `plan` finished and waiting on `/codeo:implement`. So far it has changed only its plan. Its own Q4 already chose *proceed and coordinate* with #257 (`sequenced: beside #257`).
**Why it matters:** #264 edits `.devcontainer/README.md` at the `codeo update` paragraph (~116) and the `man codeo` paragraph (~184), and adds two sentences to `CONTRIBUTING.md`'s *Editing a container template*. #257 edits README lines 256 and 308 and `CONTRIBUTING.md`'s *Committed code stays plain bash* (line 13), which is a different section. A conflict, if any, would be textual.
**Options:** proceed and coordinate (recommended) · sequence after #264 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)
## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0).
- Graded base: c702cea74f783454b72fefe5ecc55337cfe9b1bc
- `overlap.sh 257` printed (exit 0):
  ```
  262	.devcontainer/README.md
  262	docs/container-templates.md
  262	glob:.devcontainer/README.md
  262	glob:docs/container-templates.md
  263	.devcontainer/README.md
  263	docs/container-templates.md
  263	glob:.devcontainer/README.md
  263	glob:docs/container-templates.md
  264	.devcontainer/README.md
  264	CONTRIBUTING.md
  264	glob:.devcontainer/README.md
  264	glob:CONTRIBUTING.md
  ```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — Q1-Q3 raised (overlaps with #262, #263, #264) · cost: codeo 1.0.14 · 0m · opus-5-5 148k in + 194k cached / 697 out

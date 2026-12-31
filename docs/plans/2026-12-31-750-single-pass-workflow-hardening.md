# Plan: Single-pass workflow hardening (#750)

## Goal

Eliminate avoidable mechanical bounce-backs and parallel test-suite contention across both `claude` and `agy` sessions by adding concise root `AGENTS.md` and `CLAUDE.md` Pass-1 guides for `kbajpai/codeo`, adding a fast mechanical pre-flight to `skills/implement/SKILL.md`, and adding a full-suite contention guard for independent reviewers in `skills/qc/SKILL.md`.

## Design

1. **Root `AGENTS.md` and `CLAUDE.md` (`kbajpai/codeo` only):**
   - Create root `AGENTS.md` summarizing the high-signal Pass-1 rules from `CONTRIBUTING.md` (with link to `CONTRIBUTING.md` for full details):
     - Container template stamping (`bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check`).
     - Dossier format and verdict checks (`bash scripts/dossier-check.sh <dir>`, `bash scripts/qc-verdict.sh <base> <head>`, `## Log` `· cost:` / `· time:` rules, `### Round` + `**Verdict: clear**`).
     - Footprint discipline (`bash scripts/overlap.sh --outside <N>`).
     - Bash 3.2 and macOS/BSD portability (no Bash 4+ or GNU-only forms in host scripts; use `tests/portable-helpers.sh`; no hardcoded system `PATH` directories).
     - `set -euo pipefail` safety (avoid piping producers into early-exiting `grep -q` / `awk ... exit` / `sed ... q`; prefer here-strings or process substitution).
     - Plain-bash (no Python) rule for committed files (`scripts/`, `lib/`, `hooks/`, `tools/`, `tests/`, `templates/`, `.devcontainer/`, `.sbx/`, `install.sh`).
     - Skills inventory pin (`tests/inventory.test.sh --update`) and changelog fragments (`changelog.d/<issue>.md`).
   - Create root `CLAUDE.md` importing `@AGENTS.md` and summarizing the key Pass-1 references so both Claude Code and Antigravity load the instructions automatically.
2. **Fast mechanical pre-flight in `skills/implement/SKILL.md`:**
   - Add step `6a` (before step 8, after step 6's build check) instructing `/codeo:implement` to run fast (<5 s) non-grading structural checks and fix mechanical gaps within its scope before writing `implement.md`'s `## Outcome`:
     - `bash "${CLAUDE_PLUGIN_ROOT}/scripts/dossier-check.sh" ".codeo/<N>"`
     - `bash "${CLAUDE_PLUGIN_ROOT}/scripts/overlap.sh" --outside <N>`
     - `bash scripts/containers.sh --check` when the branch touches `templates/containers/**` or `.devcontainer/**` (and `scripts/containers.sh` is present).
   - Explicitly preserve rule `implement-09` (no full test suite execution or acceptance-criteria self-grading) and never edit another skill's dossier.
3. **QC reviewer suite-contention guard in `skills/qc/SKILL.md`:**
   - In step 7, explicitly instruct the independent reviewer not to run the full test suite (`tests/run.sh` or full configured suite test commands) concurrently while QC step 4 is running — limiting the reviewer to inspecting the diff, acceptance criteria, invariants, and at most targeted single-file or read-only checks.
4. **Docs, tests, and changelog:**
   - Update `docs/skills.md` (`## implement` and `## qc` sections) to reflect both workflow refinements.
   - Add assertions to `tests/implement-skill.test.sh` and `tests/qc-skill.test.sh`.
   - Add `changelog.d/750.md`.

## Tasks

1. Create root `AGENTS.md` and `CLAUDE.md`.
2. Update `skills/implement/SKILL.md` (step `6a` mechanical pre-flight) and `skills/qc/SKILL.md` (step 7 reviewer suite-contention guard).
3. Update `docs/skills.md`, add test assertions in `tests/implement-skill.test.sh` and `tests/qc-skill.test.sh`, and add `changelog.d/750.md`.
4. Verify with skill tests, doc/link/inventory tests, and `/codeo:qc`.

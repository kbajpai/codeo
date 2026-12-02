# Round 2: Close the QC Round 1 Findings for the Container Template Stamps Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the findings `/codeo:qc` round 1 sent back on #259, on top of the built first-round plan (`docs/plans/2026-12-01-container-template-stamps-259.md`, Tasks 1-6, which stays as written): this repository's own `containers.sh --check` fails on a copy stamped newer than its template (F1, so the fifth acceptance criterion holds), the stamp reader and doctor's class reader stop using GNU-only `sed` (F2), and the three small gaps the engineer chose to fold in are closed (F3 changelog wording, F4 doctor with a newer and a missing file, F5 the ten-digit rule documented).

**Architecture:** No new files in the code. `scripts/containers.sh` gains one rule in its `--check` exit: when the project being checked is the plugin's own checkout (the same directory as `CODEO_PLUGIN_ROOT`), a `newer` file counts as a difference. Everywhere else `newer` alone still exits 0, so a project ahead of its pinned plugin stays green. Two `sed` patterns move from GNU basic-regex alternation (`\|`) to `sed -E`. Doctor reads `missing` separately from `older` so it can say how to restore a missing file when another file is newer.

**Tech Stack:** Bash, `sed -E`, the shell suite under `tests/` (`bash tests/run.sh [pattern]`).

**Spec:** `.codeo/259/qc.md` round 1 (F1-F7) and `.codeo/259/plan.md` (Q4-Q5). The first-round plan is the design this builds on.

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| This repository's own check on a `newer` copy (Q4, F1) | `--check` exits 1 for `newer` when `CODEO_PROJECT_ROOT` and `CODEO_PLUGIN_ROOT` are the same directory; the CI step and the own-files test are unchanged and start failing on that case | A `--strict` flag (a second spelling kept in step in two places; a plain local `--check` still passes on drift); failing on any non-`ok` line in the CI step and the test (the rule lives in two snippets, not the script) |
| Which non-blocking findings (Q5) | F3, F4, F5 here; F6 (`--stamp` inserting a second line over a hand-written ten-digit template stamp) stays a loose end for `/codeo:triage` | All four (F6 is a maintainer-only path a test already catches); only F3 |
| `sed` portability (F2) | `sed -E` with plain `(a&#124;b)` alternation in both patterns (Task 1 has the exact lines), plus a test that no `sed` call in the shipped scripts uses `\|` without `-E` | Rewriting the readers in `awk` (a larger change than the finding) |
| Footprint (F7) | `.devcontainer/README.md` joins `files:`, and this round's block replaces round 1's | Leaving it out (blocking once a `### Round 2` exists) |

```mermaid
flowchart TD
    C["containers.sh --check: class of each managed file"] --> D{any older, edited or missing?}
    D -- yes --> X1[exit 1]
    D -- no --> N{any newer?}
    N -- no --> X0[exit 0]
    N -- yes --> R{"project root is the plugin's own checkout?"}
    R -- "no: a project ahead of its pinned plugin" --> X0
    R -- "yes: the templates here are the source, so a newer copy is drift" --> X1b["exit 1, one stderr line says to run --stamp or --force --allow-downgrade"]
```

## Global Constraints

- **Round 1 stays built and as written.** Nothing here changes the classes, the stamp format, the manifest or `--force`'s refusal. `--allow-downgrade` still overrides the refusal in the plugin's own checkout.
- **Portability.** Every new or changed `sed` call uses `-E` (or no alternation at all); the shipped scripts run on macOS hosts with BSD `sed` and bash 3.2 where they already did. No `sed -i` in shipped scripts, no GNU long options.
- **The doctor line's contract is unchanged** for the cases round 1 tests: older, edited and newer wording, no `--force` anywhere on a line that has a newer file. F4 adds a clause only when a file is newer and another is missing, and that clause names no `--force`.
- **Invariants.** None configured (`.invariants` unset, no overlay rules).
- **Documentation.** The change moves `docs/container-templates.md` (the exit rule, doctor's per-class wording, the ten-digit stamp rule, the flowchart's `--check` outcome) and `changelog.d/259.md`. No wiki module. No other page: `README.md`, `docs/skills.md`, `docs/updating.md`, `CONTRIBUTING.md` and `.devcontainer/README.md` describe `--check` without the exit rule's own-checkout clause, and Task 4 greps them to confirm that.
- **No environment tasks.** No shared environment is configured, so no task carries a lease marker.

## File Structure

- Modify `lib/container-stamp.sh` (line 8, the stamp reader's `sed`).
- Modify `scripts/containers.sh` (the `--check` exit rule, the usage comment) and `scripts/doctor.sh` (the class readers, the missing-file clause).
- Modify `tests/container-stamp.test.sh`, `tests/containers.test.sh`, `tests/doctor.test.sh`.
- Modify `docs/container-templates.md`, `changelog.d/259.md`.
- `.devcontainer/README.md` was changed in round 1; it is listed in the footprint only.

---

### Task 1: A stamp reader and class readers that BSD `sed` also reads (F2)

**Files:**
- Modify: `lib/container-stamp.sh:8`, `scripts/doctor.sh` (the `cont_old=` line of the `containers` block)
- Test: `tests/container-stamp.test.sh`

**Interface:** `codeo_template_stamp` and doctor's `containers` line behave exactly as before on a GNU userland; the only change is the `sed` flavour.

- [ ] **Step 1: Write the failing test.** Add a case to `tests/container-stamp.test.sh` that fails when any `sed` command in `scripts/`, `lib/`, `hooks/` or `.devcontainer/scripts/` uses `\|` (basic-regex alternation) on a line with no `-E` or `-r`: collect `grep -rnE '\bsed\b' <those directories> | grep -F '\|' | grep -vE 'sed( +-[a-zA-Z]+)* +-[a-zA-Z]*[Er]'`, and report each remaining `file:line` as the failure. Run it first: it names `lib/container-stamp.sh:8` and `scripts/doctor.sh` (the `cont_old=` line) and nothing else.
- [ ] **Step 2: Run it to see it fail.** Proof of the failure: `bash tests/run.sh container-stamp` exits non-zero and prints those two `file:line` entries.
- [ ] **Step 3: Fix the two lines.**
  - `lib/container-stamp.sh:8` becomes `sed -En 's/^(# |\.\\" )codeo-template: ([0-9]{1,9})$/\2/p'`.
  - the doctor line becomes `sed -En 's/^containers: (older|missing) //p'`.
  Keep every other character of both lines.
- [ ] **Step 4: Check the behaviour did not move.** `bash tests/run.sh container-stamp`, `bash tests/run.sh containers`, `bash tests/run.sh doctor`.

**Proof of done:** `bash tests/run.sh container-stamp` prints `all cases passed` for the new case and exits 0; `bash tests/run.sh containers` and `bash tests/run.sh doctor` exit 0.

**Commit:** `fix(containers): read stamps and classes with sed -E so BSD sed reads them (#259)`

---

### Task 2: `--check` fails on a newer copy in the plugin's own checkout (F1)

**Files:**
- Modify: `scripts/containers.sh` (the `--check` loop and exit, the header comment)
- Test: `tests/containers.test.sh`

**Interface:** inside the `--check` classification loop, after the classes are printed, `newer` files set `differs=1` when the project is the plugin's own checkout. "Own checkout" means `CODEO_PROJECT_ROOT` and `CODEO_PLUGIN_ROOT` resolve (`cd … && pwd -P`) to the same directory. When it applies and a `newer` file was seen, `--check` prints one stderr line after the class lines: `containers: a newer copy here is drift: the templates in this checkout are the source; run containers.sh --stamp if you changed a template, or containers.sh --force --allow-downgrade to restore the copy`. `--force` and its refusal, and every other class, are unchanged.

- [ ] **Step 1: Write the failing test** `check_fails_on_a_newer_copy_in_the_plugins_own_checkout` in `tests/containers.test.sh`, and add it to the case list at the bottom. It builds a scratch plugin checkout: a `git init` directory holding copies of `scripts/`, `lib/`, `templates/` and `.devcontainer/scripts/` from `$plugin_root` plus a `.codeo/config.json` (the `$acme` one), renders into it with its own `scripts/containers.sh`, then:
  1. `--check` exits 0 and prints no non-`ok` line (a clean own checkout);
  2. sets `# codeo-template: 9` on line 2 of `.devcontainer/codeo-host.sh` and appends `echo injected`; `--check` now exits 1, prints `containers: newer .devcontainer/codeo-host.sh`, and its stderr line contains `--stamp`;
  3. `--force` still refuses (exit 1, the file's hash unchanged) and `--force --allow-downgrade` restores it, after which `--check` exits 0.
  The existing `check_classifies_older_newer_edited_missing` stays as it is: a project that is not the plugin's checkout still exits 0 with only a `newer` file. Run the new case first, before touching `containers.sh`: it fails at step 2 with `--check` exiting 0.
- [ ] **Step 2: Implement the rule** in `scripts/containers.sh`: compute `own=0` once, before the loop, as `[[ $(cd "$CODEO_PROJECT_ROOT" && pwd -P) == "$(cd "$CODEO_PLUGIN_ROOT" && pwd -P)" ]] && own=1`; in the `--check` branch of the loop set `differs=1` for `newer` when `own` is 1 and remember that a newer file was seen; after the loop and before the exit, print the stderr line when both hold. Update the header comment's `--check` sentence ("newer alone exits 0, except in the plugin's own checkout, where a newer copy is drift and exits 1").
- [ ] **Step 3: Run the case and the file.** Then confirm this repository still passes its own check: `bash scripts/containers.sh --check` exits 0.

**Proof of done:** `bash tests/run.sh containers` exits 0 and prints `all cases passed`; `bash scripts/containers.sh --check` run from the repository root exits 0. The CI step and `codeos_own_files_match_their_templates` are unchanged and now fail on the case the new test builds.

**Commit:** `fix(containers): --check fails on a newer copy in the plugin's own checkout (#259)`

---

### Task 3: Doctor says how to restore a missing file when another is newer (F4)

**Files:**
- Modify: `scripts/doctor.sh` (the `containers` block)
- Test: `tests/doctor.test.sh`

**Interface:** the block reads `cont_missing` (the `containers: missing <path>` lines) beside `cont_old`. When `cont_newer` is non-empty and `cont_missing` is non-empty, the line gains a clause after the newer note: `to restore the missing files without touching the newer ones, run: bash <plugin>/scripts/containers.sh (it writes only absent files)`. It names no `--force`. With no newer file the line is exactly what it was.

- [ ] **Step 1: Write the failing test** `doctor_containers_newer_and_missing_names_the_plain_run` in `tests/doctor.test.sh` (and add it to the case list): render with `containers_project_with_pin`, set the stamp on `.devcontainer/codeo-host.sh` to 9, remove `.sbx/codeo-sandbox.sh`, run doctor. The `fail containers` line contains `missing: .sbx/codeo-sandbox.sh`, `newer than this plugin's templates: .devcontainer/codeo-host.sh`, `run: bash $plugin_root/scripts/containers.sh (it writes only absent files)`, and no `--force`. Run it first: it fails on the missing clause.
- [ ] **Step 2: Implement** the `cont_missing` read (`sed -En 's/^containers: missing //p' … | tr '\n' ' ' | sed 's/ $//'`, the same shape as its neighbours) and the clause, inside the existing `if [[ -n $cont_newer ]]` branch.
- [ ] **Step 3: Run the doctor suite.** The four round-1 doctor cases still pass unchanged.

**Proof of done:** `bash tests/run.sh doctor` exits 0 and prints `all cases passed`.

**Commit:** `fix(doctor): name the plain run that restores a missing file beside a newer one (#259)`

---

### Task 4: Documentation, the changelog and the footprint check (F3, F5, and the pages Task 2 and 3 move)

**Files:**
- Modify: `docs/container-templates.md`, `changelog.d/259.md`

- [ ] **Step 1: `docs/container-templates.md`.** (a) The exit-status paragraph (the one ending "A `--check` whose only non-`ok` files are `newer` exits 0."): add that in codeo's own checkout, where the templates are the source, a `newer` file is drift and `--check` exits 1 too, with the one-line stderr hint. (b) In the classification section, after the `newer` bullet's paragraph: a stamp of ten or more digits, or any other malformed stamp, counts as no stamp, so such a file is `older` and `--force` overwrites it (F5). (c) Doctor's `newer` bullet: when a file is also `missing`, the line names the plain `containers.sh` run (no flag), which writes only absent files and leaves the newer one alone (F4). (d) The Mermaid classification diagram: add the own-checkout branch to the `--check` outcome for `newer`, matching the diagram above in this plan.
- [ ] **Step 2: `changelog.d/259.md`.** The `Safe to bump mid-workflow:` line becomes `yes, with steps: run containers.sh --force to refresh the managed container files (existing projects' files have no stamp and class older until then)`, in the form v1.0.14's entry uses (F3). Add one bullet: `--check` exits 1 for a newer copy in the plugin's own checkout, so CI catches a hand-bumped stamp (#259).
- [ ] **Step 3: Check the pages that must not change.** `grep -rn "newer\|exits 0\|--check" README.md docs/skills.md docs/updating.md CONTRIBUTING.md .devcontainer/README.md` and read each hit: none describes `--check`'s exit as always 0 for `newer`; say so in the implement outcome. A page that does gets the same one-line clause.
- [ ] **Step 4: Check the diagram and the pages read as the system, not the issue** (no "now", "no longer" or issue numbers outside the changelog).

**Proof of done:** `bash tests/run.sh` exits 0 (the whole suite, because the round changes the readers every criterion rests on) and `bash scripts/containers.sh --check` exits 0; the Mermaid block is read, since no render tool runs here.

**Commit:** `docs(containers): the own-checkout exit rule, the ten-digit stamp and the missing-beside-newer clause (#259)`

---

## Self-review

- **Spec coverage:** F1 → Task 2 (and the unchanged CI step and own-files case it makes bite); F2 → Task 1; F3, F4, F5 → Tasks 4, 3, 4; F7 → the footprint block. F6 stays out by Q5.
- **Order:** Task 1 first, because every later test runs the stamp reader.
- **Footprint, round 2:** the round-1 paths plus `.devcontainer/README.md` (changed in round 1) and this plan's file; `lib/container-stamp.sh`, `scripts/doctor.sh`, `scripts/containers.sh`, the three test files, `docs/container-templates.md` and `changelog.d/259.md` were already listed.

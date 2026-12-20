# Doctor: `ruleset-claims` under local mode and the installed-plugin pin, Round 2 Implementation Plan (#491)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/run.sh` shows no new failure on this branch (acceptance criterion 6), by taking the test-seam variable `CODEO_PLUGINS_FILE` back out of the user documentation, and `docs/gate.md` says exactly which read `doctor` skips under `gate.mode: local`.

**Architecture:** documentation only; no script and no test changes. Round 1's plan (`docs/plans/2026-12-20-doctor-claims-under-local-installed-plugin-pin-491.md`) stays as built: its tasks 1-8 are done, and its Task 9 (the whole suite and the acceptance walk) was left to `/codeo:qc`, which ran it. This round's tasks continue at 10.

**Tech Stack:** Markdown pages under `docs/`, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`).

**Spec:** `.codeo/491/qc.md` round 1 (findings F1 and F3) and the decision below; no separate reference doc.

## Global Constraints

- **Cause of the failure (qc F1).** `tests/env-allow.tsv:12` lists `CODEO_PLUGINS_FILE` as a test seam the documentation does not name. Round 1 named it in `docs/troubleshooting.md:354`, so `tests/env-docs.test.sh` `case_allowlist_has_no_stale_row` fails with `CODEO_PLUGINS_FILE is on tests/env-allow.tsv but is now documented; remove the row`. The test reads `docs/*.md`, `README.md`, `.devcontainer/README.md`, `.sbx/README.md` and `.devcontainer/codeo.1`; it does not read `docs/plans/`.
- **Decision: the page stops naming the variable; the allow-list row stays.** Every other test seam (`CODEO_MEMINFO`, `CODEO_MOUNTINFO`, `CODEO_PLUGIN_BASE`, …) is kept out of the documentation on purpose and listed on `tests/env-allow.tsv` with the reason `test seam`; `CODEO_PLUGINS_FILE` has been on that list since the variables were documented (#301). Rejected: deleting the row, as the test's message suggests. That would turn a test seam into a documented setting, the only one of its kind, and it needs `tests/env-allow.tsv`, a file this branch has no other reason to touch.
- **`tests/env-allow.tsv` is not edited.** Its row's reason (`test seam: replaces ~/.claude/plugins/installed_plugins.json in doctor.sh`) is still true.
- **Pages describe the system as it is:** present tense, no issue numbers, no "now" or "no longer".
- **Left out, on purpose.** qc F4 (a user entry with an explicit `"projectPath": null` in the installed-plugins file): nothing writes that form, so it is hardening with no caller. The other wording leftovers qc lists under F3 (`docs/skills.md` omits the plan-unavailable `ok` and has one awkward parenthetical; `docs/release-checklist.md` step 5 says exit 0 proves only that no ruleset blocks the claim branches, which slightly oversells the plan-unavailable `ok` but describes the `local`-mode rows correctly; the `X.Y.Z` assumption in `tests/doctor-2.test.sh`; one 131-column comment): non-blocking polish, left for `/codeo:triage`.
- **Known failure that is not this branch's (qc F2).** Run from Claude's shell, `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` exits 127: that shell puts its own `rm` guard first on `PATH`, and the test's `rm` shim and the guard call each other. Do not chase it in this plan.
- No invariants document, no wiki module, no shared environment. Every task is proved in this checkout.

## File Structure

| File | Change |
|---|---|
| `docs/troubleshooting.md` | the `plugin-pin` entry names the installed-plugins file without `CODEO_PLUGINS_FILE` |
| `docs/gate.md` | one word: the base branch's *rules*, not its *rulesets* |

---

### Task 10: `docs/troubleshooting.md` — the `plugin-pin` entry does not name the test seam

- [ ] **Step 1: See it fail.** `bash tests/run.sh env-docs` — Expected: exit 1 with `FAIL case_allowlist_has_no_stale_row: CODEO_PLUGINS_FILE is on tests/env-allow.tsv but is now documented; remove the row`.
- [ ] **Step 2: Edit the one sentence** in the `**plugin-pin.**` entry (line 354). Replace

  ``The installed version is read from the installed-plugins file (`CODEO_PLUGINS_FILE`, else `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json`, else `~/.claude/plugins/installed_plugins.json`), the entry for this project before the user's and never another project's;``

  with

  ``The installed version is read from the installed-plugins file (`$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json`, else `~/.claude/plugins/installed_plugins.json`), the entry for this project before the user's and never another project's;``

  Nothing else in the entry changes.
- [ ] **Step 3: No other page names it.** `grep -rnw CODEO_PLUGINS_FILE docs/*.md README.md .devcontainer/README.md .sbx/README.md .devcontainer/codeo.1` — Expected: no output (exit 1).
- [ ] **Step 4: Run the proof of done** (below) before committing.
- [ ] **Step 5: Commit** `docs/troubleshooting.md` alone: `docs(troubleshooting): plugin-pin names the installed-plugins file without the test seam (#491)`.

**Proof of done:** `bash tests/run.sh env-docs doctor-3 readme quickstart` → exit 0.

### Task 11: `docs/gate.md` — the read `doctor` skips is the base branch's rules

- [ ] **Step 1: Edit line 76.** In the sentence that begins ``With the committed `gate.mode` `local`, `/codeo:doctor` does not read``, replace `does not read the base branch's rulesets` with `does not read the base branch's rules`. `doctor` does read the repository's rulesets list under `local`, to judge `ruleset-claims`; what it skips is the base branch's effective rules. `docs/configuration.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `docs/skills.md` and `docs/troubleshooting.md` already say `rules`.
- [ ] **Step 2: Check the phrase is gone.** `grep -n "does not read the base branch's rulesets" docs/*.md CONTRIBUTING.md` — Expected: no output (exit 1). Line 51 of `docs/gate.md` also says `the base branch's rulesets`, in a sentence about which setting decides; it is not this branch's and stays as it is.
- [ ] **Step 3: Run the proof of done** (below) before committing.
- [ ] **Step 4: Commit** `docs/gate.md` alone: `docs(gate): doctor skips the base branch's rules, not its rulesets (#491)`.

**Proof of done:** `bash tests/run.sh doctor-3 readme` → exit 0.

## Tests

No test is added or changed. `tests/env-docs.test.sh` is the failing test Task 10 turns green; `doctor_gate_docs_say_the_committed_mode_decides` in `tests/doctor-3.test.sh` and the `readme` tests guard the pages. The whole suite and the acceptance criteria are `/codeo:qc`'s.

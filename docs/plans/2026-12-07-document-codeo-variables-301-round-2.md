# Round 2: correct the `CODEO_PLUGIN_URL` sentence and tighten the drift test — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `docs/setting-up.md` tells the truth about `CODEO_PLUGIN_URL` for a fork (F1), and the non-blocking findings F2, F3 and F5 of `/codeo:qc` round 1 are closed (#301).

**Architecture:** Round 1's plan (`docs/plans/2026-12-07-document-codeo-variables-301.md`) is built and stays as it is. This round changes one documentation sentence and three small things in the drift test and its allowlist: no template, man page or help text, so no stamp and no `man-embed` cycle.

**Tech Stack:** bash, `tests/*.test.sh` pattern (`bash tests/run.sh <pattern>`), `shellcheck -x -P tests`.

**Spec:** none; the issue (`.codeo/301/issue.md`), `.codeo/301/qc.md` round 1 (F1-F5) and the answer to Q4 in `.codeo/301/plan.md` are the design. Round 1's Global Constraints still bind, in particular: plain bash only, no `grep -q` after a pipe, `shellcheck`, and a documentation page describes what the system does in the present tense, with no issue numbers and no "now".

## Global Constraints

- **F1's wording** (settled at plan time, `plan.md` Notes): `CODEO_PLUGIN_URL` is the git URL the newest release tag is looked up in and cloned from, for a mirror that serves the same repository's tags; a fork sets `CODEO_PLUGIN_REPO` to `<owner>/<name>` instead, because that is the repository `codeo-init.sh` writes as `plugin.repo`; `/codeo:setup` and `/codeo:doctor` look the plugin pin up at the same URL. Checked against `scripts/codeo-init.sh:28,219,225`, `lib/codename.sh:82-101`, `scripts/setup.sh:67,76`, `scripts/doctor.sh:118`.
- **F2** (Q4): the scan's pattern does not change. The header comment of `tests/env-docs.test.sh` names the forms it does not see, and a new case asserts the real tree yields at least one read.
- **F3 and F5** (Q4): only the reasons in `tests/env-allow.tsv` change; names, order and row count stay.
- **F4 stays open** (Q4): `CODEO_SERVE_PORT`'s help and man-page text ("read by serve install") is not touched, so no template, stamp or man-page change. It is recorded as left, with its reason, in `qc.md`'s round 1 and this plan's dossier.
- Documentation moves: `docs/setting-up.md`, one sentence (Task 1). No other page; no wiki module; no diagram. `changelog.d/301.md` already covers the change and is untouched.
- Out of scope: widening the scan's pattern (bare `CODEO_X` would count assignments as reads); the suite `paths` gap in `.codeo/config.json` (F6, pre-existing); `init.test.sh`, which fails on this host for a stale image.
- No invariants document and no shared environment: no lease markers; no task is marked `Runs on:`.

## Review Focus

- The corrected sentence names a variable the allowlist lists (a documented allowlisted name makes its row stale): it names only `CODEO_PLUGIN_URL` and `CODEO_PLUGIN_REPO`, neither on `tests/env-allow.tsv`. Pinned by `bash tests/run.sh env-docs` in Task 1.
- A rebuilt scan list that silently matches nothing makes every case pass: Task 2's new case fails when `reads "$repo"` is empty.

---

### Task 1: Correct the `CODEO_PLUGIN_URL` sentence (F1)

**Files:**
- Modify: `docs/setting-up.md:129` (the sentence beginning `` `CODEO_PLUGIN_URL` is the git URL `` at the end of the paragraph after the `curl … codeo-init.sh` command)

- [ ] **Step 1: Run the check that must keep passing.**
  Run: `bash tests/run.sh env-docs`
  Expected: `all cases passed` (the sentence is untrue, not undocumented: no test fails first).
- [ ] **Step 2: Replace that one sentence** (and only it) with: `` `CODEO_PLUGIN_URL` is the git URL the newest release tag is looked up in and cloned from (`https://github.com/<repo>.git`, `<repo>` being `CODEO_PLUGIN_REPO`, default `kbajpai/codeo`); set it to a mirror that serves the same repository's tags. A fork sets `CODEO_PLUGIN_REPO` to `<owner>/<name>` instead, because that is the repository written as `plugin.repo`. `/codeo:setup` and `/codeo:doctor` look the plugin pin up at the same URL. `` Present tense, no issue number; the rest of the paragraph is untouched.
- [ ] **Step 3: Run the checks.**
  Run: `bash tests/run.sh env-docs; bash tests/run.sh links; bash tests/run.sh readme`
  Expected: each ends `all cases passed`.
- [ ] **Step 4: Commit** `docs/setting-up.md` — `docs: say what CODEO_PLUGIN_URL is for and that a fork sets CODEO_PLUGIN_REPO (Refs #301)`.

**Proof of done:** `bash tests/run.sh env-docs; bash tests/run.sh links` both end `all cases passed`, and `git diff HEAD~1 --stat` shows only `docs/setting-up.md`, one line.

### Task 2: Close F2, F3 and F5 in the drift test and its allowlist

**Files:**
- Modify: `tests/env-docs.test.sh` (header comment, one new case and its entry in `cases=( … )`), `tests/env-allow.tsv` (four reasons)

**Interfaces:**
- Consumes: `reads <root>` from round 1.
- Produces: `case_the_scan_sees_the_real_tree`.

- [ ] **Step 1: Write the new case** `case_the_scan_sees_the_real_tree`: `[[ -n $(reads "$repo") ]]` else `fail "reads found no CODEO_* name under $repo: the scan list matches nothing"`. Add it first in `cases=( … )`.
- [ ] **Step 2: Show it can fail.** Temporarily change the `for p in scripts lib …` list in `reads` to names that do not exist (`nope1 nope2`) and run `bash tests/env-docs.test.sh`; then put the list back exactly as it was.
  Expected with the broken list: exit 1 and `FAIL case_the_scan_sees_the_real_tree: reads found no CODEO_* name`. Expected with the list restored: `all cases passed`, and `git diff tests/env-docs.test.sh` shows the new case and its array entry only, nothing inside `reads`.
- [ ] **Step 3: State the limits (F2).** Extend the `# reads <root>` comment above `reads()` with: the pattern sees `$CODEO_X` and `${CODEO_X…}` only; it does not see a read written without `$` (`((n > CODEO_X))`), `[[ -v CODEO_X ]]` or `${!name}` indirection, and it does not scan the bash embedded in `skills/**/*.md`; a name read only in such a form still has to appear with a `$` somewhere in the scanned code to be found, so such a read must be documented or allowlisted by hand.
- [ ] **Step 4: Fix the four reasons in `tests/env-allow.tsv`** (name and position unchanged), second field exactly:
  - `CODEO_ASSUME_YES`: `exported by codeo-init.sh --yes for lib/prompt.sh; a user's environment can also set it (CODEO_ASSUME_YES=1), deliberately undocumented: the flag is the interface` (keep the backticks around the two file names as the neighbouring rows do)
  - `CODEO_CONTAINERENV`: `test seam: path of the container marker meta.sh, doctor.sh and .devcontainer/scripts/role.sh look for (default /run/.containerenv)`
  - `CODEO_DOCKERENV`: `test seam: path of the container marker meta.sh, doctor.sh and .devcontainer/scripts/role.sh look for (default /.dockerenv)`
  - `CODEO_EXTENSION_POINTS`: `test seam: replaces the registry overlay.sh and doctor.sh read (overlay.sh says it exists for the tests only)`
- [ ] **Step 5: Run the checks.**
  Run: `bash tests/env-docs.test.sh; bash tests/run.sh pipefail-safe; shellcheck -x -P tests tests/env-docs.test.sh`
  Expected: `all cases passed`, `all cases passed`, no output with exit 0.
- [ ] **Step 6: Commit** `tests/env-docs.test.sh tests/env-allow.tsv` — `test: close QC's non-blocking findings on the CODEO_* drift test (Refs #301)`.

**Proof of done:** `bash tests/env-docs.test.sh` ends `all cases passed`; `shellcheck -x -P tests tests/env-docs.test.sh` exits 0; `git diff HEAD~1 --stat` shows only the two files.


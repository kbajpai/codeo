# Remove the empty `.PP` from the `codeo` man page, and make a renderer-free check catch it — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/manpage.test.sh` passes wherever mandoc is installed, because neither copy of `codeo.1` has an empty `.PP`, and a re-added empty paragraph macro fails the test in CI too, where no mandoc exists (#314).

**Architecture:** Line 196 of `.devcontainer/codeo.1` and of `templates/containers/.devcontainer/codeo.1` is a `.PP` directly before the `.TP` that opens `CODEO_HOME` in `ENVIRONMENT`; mandoc skips it with `WARNING: skipping paragraph macro: PP empty`, so the rendered text does not change when it goes. The template is the source: delete the line there, then regenerate everything derived from it as `CONTRIBUTING.md` says (`tools/man-embed.sh`, `containers.sh --stamp`, `containers.sh --force`). `tests/manpage.test.sh` gets two changes: the render case checks both copies (the template with its placeholders filled), and a new case reads both copies as text and fails on an empty paragraph macro, so the check holds on `ubuntu-latest` where mandoc is absent and `man -l` does not warn (Q1).

**Tech Stack:** bash and awk, the repository's `tests/*.test.sh` pattern.

**Spec:** none; the issue (`.codeo/314/issue.md`) and Q1 in `.codeo/314/plan.md` are the design.

## Global Constraints

- Only the page's one line goes; no other content of `codeo.1` changes (the issue's out of scope), and the rendered text of `ENVIRONMENT` is byte-identical before and after (checked in Task 2).
- The render check stays as strict as #292 made it: any mandoc warning or non-zero exit still fails it. `case_the_render_check_judges_mandoc_by_exit_and_stderr` is untouched and must still pass.
- The new text check knows exactly one defect, a paragraph macro (`.PP`, `.LP`, `.P`) directly followed by a block macro (`.SH .SS .PP .LP .P .TP .IP .HP .TH`) or the end of the file. A `.PP` followed by a text line or an inline macro such as `.B` is not flagged: mandoc accepts it. Comment lines (`.\"`) between them are skipped.
- Managed-file rules (`CONTRIBUTING.md`): the template `codeo.1` and the template `codeo` (which embeds the page) change, so each gets its next revision stamp (`codeo.1` 27 to 28, `codeo` 55 to 56), `templates/containers.manifest` is rewritten, and this repository's own `.devcontainer/codeo` and `.devcontainer/codeo.1` are refreshed from the templates. `tests/template-manifest.test.sh`, `tests/man-embed.test.sh` and `tests/containers.test.sh` fail otherwise.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- Documentation: no page under `$DOCS` moves, because the rendered man page does not change and no documented behaviour does. The one documentation task is the changelog fragment (Task 3). No wiki module is configured.
- No shared environment is configured, so no task carries a lease marker, and no task runs on the engineer's host.
- Footprint `exclusive:` is `none`: no file matches the `skill` resource's globs (`skills/**`, `tests/*-skill.test.sh`).
- Overlap: #291, #309 and #310 are at `init` with no footprint. `init.md` expects #291 (and possibly #309) to edit the man page and `tests/manpage.test.sh`'s `cases` array; `overlap.sh` runs once this plan's footprint is committed, and any overlap it prints becomes a question.

## Review Focus

- Task 1 step 2: all three new or changed checks fail on the unmodified pages before Task 2 touches them. That is the proof the checks see the defect.
- Task 2 step 5: the mutation proof (criterion 3), once per copy, with the working tree restored after.
- The rendered `ENVIRONMENT` section is identical before and after (Task 2 step 1 records it, step 3 compares).

---

### Task 1: The checks, failing first

**Files:**
- Modify: `tests/manpage.test.sh` (a helper and a case beside `render_page`, about lines 120-146; the render case; the `cases` array at the end)

- [ ] **Step 1: Write the checks.**
  1. Beside `render_page`, add `empty_paragraphs <file>`: an `awk` that prints `FILE:LINE: empty .PP before .TP` (or `at end of file`) for each paragraph macro that is directly followed, past comment lines, by a block macro or the end of the file. Use `FNR`, not `NR`, for the line number.
  2. Add `case_no_empty_paragraph_macro`: for each of `$page` and `$tpl`, `out=$(empty_paragraphs "$f")` and `[[ -z $out ]] || fail "$out"`. Then a self-test on synthetic input in `$h_scratch`: a file holding `.PP` then `.TP` must give one line; `.PP` then `.B x` must give none; `.PP` as the last line must give one; `.PP`, a `.\"` comment, then `.SH` must give one. The case fails when the helper misses any of them, so the helper itself is tested.
  3. Change `case_renders_when_a_renderer_exists` to render both copies: `$page` as it is, and `$tpl` after filling `@CODENAME@`, `@REPO_SLUG@` and `@BASE_BRANCH@` into `$h_scratch/codeo-tpl.1` with the same `perl -pe` substitution `case_no_placeholder_survives_a_render` uses (`acme`, `acme/shop`, `trunk`). A failure names which copy.
  4. Add `case_no_empty_paragraph_macro` to the `cases` array, directly before `case_renders_when_a_renderer_exists`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh manpage`. Expected: exit 1, with `FAIL case_no_empty_paragraph_macro:` naming `.devcontainer/codeo.1:196: empty .PP before .TP` and the same for the template, and, in a container with mandoc, `FAIL case_renders_when_a_renderer_exists:` naming the template as well as the page. Where mandoc is absent the render case does not fail; say so in `implement.md` rather than judging the step done by it.
- [ ] **Step 3: Commit** `tests/manpage.test.sh` alone, `test: manpage.test.sh checks both copies for an empty paragraph macro, with and without a renderer (#314)`. The suite is red at this commit by design; Task 2 is next.

**Proof of done:** `bash tests/run.sh manpage` exits 1 and its output contains `empty .PP before .TP` for both copies.

### Task 2: Remove the `.PP` and regenerate what derives from it

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1` (delete line 196, the `.PP` before `.B CODEO_HOME`)
- Regenerated, not hand-edited: `templates/containers/.devcontainer/codeo` (the embedded page), `templates/containers.manifest`, `.devcontainer/codeo.1`, `.devcontainer/codeo`

- [ ] **Step 1: Record the rendered section.** Run: `mandoc -T utf8 .devcontainer/codeo.1 > "$TMPDIR/before.txt"` (use the scratchpad directory for `$TMPDIR`).
- [ ] **Step 2: Delete the line** from the template, so the `.TP` directly follows `The build says which source it used.`
- [ ] **Step 3: Regenerate**, in this order: `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Then `mandoc -T utf8 .devcontainer/codeo.1 > "$TMPDIR/after.txt"` and `cmp "$TMPDIR/before.txt" "$TMPDIR/after.txt"` must print nothing.
- [ ] **Step 4: Run to see them pass.** Run: `bash tests/run.sh manpage`, then `bash tests/run.sh man-embed`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check`. Expected: each ends `all cases passed` or exits 0.
- [ ] **Step 5: Prove a re-added empty `.PP` fails (criterion 3), once per copy.** In `.devcontainer/codeo.1` insert a `.PP` line before the `.B CODEO_HOME` line, run `bash tests/manpage.test.sh`, expect exit 1 with `empty .PP before .TP` for that file, then `git checkout -- .devcontainer/codeo.1`. Repeat for the template. `git status --short` must then show only the Task 2 files above.
- [ ] **Step 6: Commit** the five files, `fix: remove the empty .PP in codeo.1's ENVIRONMENT section (#314)`.

**Proof of done:** `bash tests/manpage.test.sh` ends `all cases passed`, and `mandoc -T utf8 -W warning .devcontainer/codeo.1 >/dev/null` prints nothing (criteria 1 and 2); the skip path is covered by `env PATH=<a directory with no mandoc, man or nroff>` giving `skip: no man renderer` for the render case and still passing.

### Task 3: Changelog fragment

**Files:**
- Create: `changelog.d/314.md`

- [ ] **Step 1: Write `changelog.d/314.md`**: header line `Safe to bump mid-workflow: yes, with a step: run `containers.sh --force` to refresh the managed container files, since the `codeo` and `codeo.1` template revisions moved and `/codeo:doctor` reports the older copy in its `containers` check`, a blank line, then bullets: the man page's ENVIRONMENT section no longer has an empty `.PP`, so mandoc renders it without a warning (#314); `tests/manpage.test.sh` renders both copies of the page and fails on an empty paragraph macro without needing a renderer (#314).
- [ ] **Step 2: Prove it assembles.** Run: `bash tools/changelog.sh cat | grep -F '(#314)'`. Expected: exit 0 and both bullets printed.
- [ ] **Step 3: Commit**, `docs: changelog entry for #314`.

**Proof of done:** the `grep` in step 2 prints two lines.

### Task 4: The whole suite

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: `manpage.test.sh` is not among the failures (criterion 4). Any other failing file is listed in `implement.md` with its cause; `tests/init.test.sh`'s doctor `image` row is #307's and is expected to fail only if #307 has not merged.
- [ ] **Step 2: Run** `shellcheck tests/manpage.test.sh` when shellcheck is on `PATH`; expected: no output.

**Proof of done:** `bash tests/run.sh` output does not contain `manpage.test.sh` in its `failed:` line.

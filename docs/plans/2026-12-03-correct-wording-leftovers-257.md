# Correct the Wording Leftovers from #239, #243 and #249 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make five sentences in docs and comments say what the code does today: `/codeo:doctor` reports checks (rows), not lines, and `/codeo:meta` marks its stale facts through a ⚠️ column; the shipped template's Dockerfile has no language runtime while this repository's own image adds `python3`; the plain-bash rule covers codeo's own scripts, hooks and tests and not the example projects; only an issue's or a draft's intake commit adds every file in the directory; the `/codeo:close` wait ends when `close` writes the pull request record.

**Architecture:** Wording only. Each task replaces named sentences with the exact text given below; no script behavior, output or test assertion changes. Tasks 1-4 are independent of each other; Task 5 adds the changelog fragment and runs the whole suite.

**Tech Stack:** Markdown, bash comments, the shell suite under `tests/` (`bash tests/run.sh`).

**Spec:** `.codeo/257/init.md` (acceptance criteria) and `.codeo/257/plan.md` (Notes: the calls made). No separate reference doc.

## Global Constraints

- **Wording only.** No line of executable code changes. In `scripts/intake.sh` and `scripts/inflight.sh` only `#` comment lines are edited; `git diff -U0 main -- scripts/` must show no added or removed line that does not start with `#` (after leading whitespace).
- **Present tense, no issue numbers** in the corrected sentences. Issue numbers appear only in `changelog.d/257.md`.
- **The doctor sentence moved.** The issue names `README.md:508`; since the README became a landing page that sentence lives at `docs/troubleshooting.md:7`. `README.md` already says "check" wherever it mentions `/codeo:doctor` and no longer mentions the meta output, so it meets criterion 1 as it stands and no task edits it.
- **`doctor.sh`'s plain output keeps "lines".** `docs/setting-up.md:71` and `:112` and `docs/troubleshooting.md:86` say `bash scripts/doctor.sh` prints `ok` and `fail` lines; that is true of the script without `--markdown` and is not changed. Only wording about what `/codeo:doctor` (the skill, a table of rows) shows changes.
- **No managed template is touched.** `.devcontainer/README.md` is not in `templates/containers.manifest`, so no revision stamp moves and `containers.sh --stamp` is not run.
- **Out of scope.** Code, output and test-assertion changes; wording already released in `CHANGELOG.md`.
- **Documentation.** This plan is itself the documentation change: `docs/troubleshooting.md`, `docs/container-templates.md`, `docs/dossier.md`, `docs/handoff.md`, `.devcontainer/README.md` and `CONTRIBUTING.md` are the pages that move, each in the task that names it. No diagram changes. This repository has no `wiki` module, no invariants document and no shared environment, so no task carries a lease marker, and every task is proved in this checkout.
- **Proofs.** The `shell` suite has no single-test filter, so each task's proof is the `grep` check it names plus the test file that reads the edited page; Task 5 runs the whole suite.

## File Structure

| File | Change |
|---|---|
| `docs/troubleshooting.md` | line 7: "lines" → checks |
| `docs/container-templates.md` | lines 48, 128, 132: `containers` line → `containers` check |
| `.devcontainer/README.md` | line 256: meta's ⚠️ column; line 308: the template's Dockerfile and this repository's `python3` |
| `CONTRIBUTING.md` | line 13: what the plain-bash rule covers |
| `scripts/intake.sh` | header comment, lines 173-175 |
| `docs/dossier.md` | "Several engineers push here at once" bullet, lines 143-145 |
| `scripts/inflight.sh` | header comment lines 19-21; inline comment line 276 |
| `docs/handoff.md` | lines 280-281 |
| `changelog.d/257.md` | new: the entry |

Line numbers are those on `main` at c702cea; find each sentence by its quoted text, not its number.

## Tasks

### Task 1: `/codeo:doctor` reports checks, and `/codeo:meta` marks stale facts with ⚠️

**Files:** `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`

- [ ] **Step 1: `docs/troubleshooting.md:7`.** Replace
  `*Checks from /codeo:doctor* covers the lines `/codeo:doctor` prints when codeo is not ready in a project.`
  with
  `*Checks from /codeo:doctor* covers each check `/codeo:doctor` reports when codeo is not ready in a project.`
- [ ] **Step 2: `docs/container-templates.md`.** Three edits:
  - line 48: `` `/codeo:doctor` runs the same check in its `containers` line `` → `` `/codeo:doctor` runs the same check as its `containers` check ``
  - line 128: `` `/codeo:doctor` reports each class in its `containers` line: `` → `` `/codeo:doctor` reports each class in its `containers` check: ``
  - line 132 (the `newer` bullet): `The line stays `ok` and carries a note,` → `The check stays `ok` and its message carries a note,`; `When a newer file is present the line names no `--force` command` → `When a newer file is present the message names no `--force` command`; `the line adds `to restore` → `the message adds `to restore`. The quoted message texts inside backticks stay byte-for-byte as they are.
- [ ] **Step 3: `.devcontainer/README.md:256`.** Replace the sentence
  `It says the record is a snapshot taken at creation (a late record: "taken when the record was written, after the container was created"), and that the LAN IP, the Wi-Fi name and the host OS version and engine are the facts most likely to have changed since.`
  with
  `Its table has a `Likely stale` column, and ⚠️ in that column marks the engine, the LAN IP, the Wi-Fi name and the host OS version (the `Engine`, `LAN IP`, `Wi-Fi` and `Host OS` rows). The line under the table says the record is a snapshot taken at creation (a late record: "taken when the record was written, after the container was created") and that ⚠️ marks the facts most likely to have changed since.`
- [ ] **Step 4: Proof of done.** Each of these prints `0`:
  `grep -c 'covers the lines' docs/troubleshooting.md`,
  `grep -c 'containers. line' docs/container-templates.md`,
  `grep -c 'The line stays' docs/container-templates.md`,
  `grep -c 'are the facts most likely to have changed since' .devcontainer/README.md`;
  `grep -c 'Likely stale' .devcontainer/README.md` prints `1`; and `bash tests/readme.test.sh`, `bash tests/meta-skill.test.sh` and `bash tests/devcontainer.test.sh` each end `all cases passed` (or exit 0 where a file prints no such line).

### Task 2: The no-language-runtime line and the plain-bash rule's scope

**Files:** `.devcontainer/README.md`, `CONTRIBUTING.md`

- [ ] **Step 1: `.devcontainer/README.md:308`.** Replace the paragraph
  `**Your toolchain.** The Dockerfile has no language runtime. Add your compilers and SDKs only between its two toolchain marker comments, so a later comparison with a newer template stays a small diff.`
  with
  `**Your toolchain.** The shipped template's Dockerfile has no language runtime. Add your compilers and SDKs only between its two toolchain marker comments, so a later comparison with a newer template stays a small diff. This repository's own image adds `python3` there, as a tool for a session; no committed file requires it.`
- [ ] **Step 2: `CONTRIBUTING.md:13`.** Replace the first sentence
  `Every script this repository commits, its tests included, is plain bash and does not require Python, because a project that adopts codeo may not have it.`
  with
  `codeo's own scripts, hooks and tests (everything under `scripts/`, `lib/`, `hooks/`, `tools/`, `tests/`, `templates/`, `.devcontainer/` and `.sbx/`, and `install.sh`) are plain bash and do not require Python, because a project that adopts codeo may not have it. The example projects under `examples/` are outside this rule: each is written in the languages of the stack it shows.`
  The paragraph's second sentence (`This repository's dev container has `python3` …`) stays as it is.
- [ ] **Step 3: Proof of done.** `grep -c 'The Dockerfile has no language runtime' .devcontainer/README.md` prints `0`; `grep -c "shipped template's Dockerfile has no language runtime" .devcontainer/README.md` prints `1`; `grep -c 'Every script this repository commits' CONTRIBUTING.md` prints `0`; `grep -c 'examples/. are outside this rule' CONTRIBUTING.md` prints `1`; and `bash tests/readme.test.sh` and `bash tests/devcontainer.test.sh` pass.

### Task 3: Which intake commits add every file in the directory

**Files:** `scripts/intake.sh`, `docs/dossier.md`

What the code does (`commit()` in `scripts/intake.sh`): for an issue's directory (`<N>`) or a draft's (`new-<slug>.<login>`) the commit takes this clone's copy of every file in the directory. For `triage` and `cleanup` it takes only the caller's own run files and the shared records (`ledger.md`, `removed/`), and `triage/ledger.md` is merged by fingerprint.

- [ ] **Step 1: `scripts/intake.sh:173-175`.** Replace the comment sentence
  ```
  # names, so a retry cannot delete a file another writer added. Like any commit it puts this clone's copy
  # of every file in the directory on the branch, so a clone holding an older copy of a file that another
  # clone has since changed puts the older copy back.
  ```
  with (re-wrapped to the file's 100-column comment width)
  ```
  # names, so a retry cannot delete a file another writer added. A commit of an issue's or a draft's
  # directory (<N> or new-<slug>.<login>) puts this clone's copy of every file in the directory on the
  # branch, so a clone holding an older copy of a file that another clone has since changed puts the
  # older copy back. commit triage and commit cleanup add only the caller's own run files and the
  # shared records, and triage/ledger.md is merged by fingerprint, so neither puts back another
  # engineer's file.
  ```
- [ ] **Step 2: `docs/dossier.md:143-145`.** In the "Several engineers push here at once" bullet replace
  `Like any commit it puts this clone's copy of every file in the directory on the branch, so a clone holding an older copy of a file that another clone has since changed puts the older copy back.`
  with
  ``A commit of an issue's or a draft's directory (`commit <N>`, `commit new-<slug>.<login>`) puts this clone's copy of every file in the directory on the branch, so a clone holding an older copy of a file that another clone has since changed puts the older copy back. `commit triage` and `commit cleanup` add only the caller's own run files and the shared records, so they never put back another engineer's run file.``
  Keep the bullet's line wrapping style (lines of about 100 columns, two-space continuation indent). The next sentence (`The one shared file, `triage/ledger.md`, is merged rather than overwritten …`) stays.
- [ ] **Step 3: Proof of done.** `grep -c 'Like any commit' scripts/intake.sh docs/dossier.md` prints `0` for both files; `bash -n scripts/intake.sh` exits 0; `git diff -U0 main -- scripts/intake.sh | grep '^[+-][^+-]' | grep -vc '^[+-][[:space:]]*#'` prints `0`; and `bash tests/intake.test.sh` ends `all cases passed`.

### Task 4: The `/codeo:close` wait ends at the pull request record

**Files:** `scripts/inflight.sh`, `docs/handoff.md`

What the code does (`scripts/inflight.sh`, the `pr-open` branch near line 276): the `waits:` line reads `/codeo:close` until `done/<N>/close.md` holds a `### Round <n> — pull request opened` round with its `#<number> <url>` line. `close` writes that record after `pr create` returns, so a close interrupted between the two shows `/codeo:close` while the pull request is already open.

- [ ] **Step 1: `scripts/inflight.sh:19-21`.** Replace the parenthetical
  ```
  #       `### Round <n> — pull request opened` round with its `#<number> <url>` line (the window from close's
  #       archive push to `pr create`; the `(PR open)` label means only that the archive is not on the base
  #       branch yet), `review — dossier archived` once it has; the step a close send-back
  ```
  with
  ```
  #       `### Round <n> — pull request opened` round with its `#<number> <url>` line (the window from close's
  #       archive push until close writes that record, which it does after `pr create`: a close interrupted
  #       between the two shows `/codeo:close` with the pull request already open; the `(PR open)` label
  #       means only that the archive is not on the base branch yet), `review — dossier archived` once it
  #       has; the step a close send-back
  ```
  keeping the rest of the paragraph's text unchanged (re-wrap the following line only if needed to stay within the file's width).
- [ ] **Step 2: `scripts/inflight.sh:276`.** Replace the comment
  ``# close.md carries no `#<N> <url>` line until close has run `pr create`: no line, no pull request yet.``
  with
  ``# close.md carries no `#<N> <url>` line until close has written the pull request record, after `pr create`:``
  ``# no line, the record is still owed (the pull request may already be open).``
  at the same indentation.
- [ ] **Step 3: `docs/handoff.md:280-281`.** Replace
  ``in the window between `close`'s archive push and `pr create` the workflow waits for `/codeo:close` to open the pull request, not for review``
  with
  ``from `close`'s archive push until `close` writes the pull request record, after `pr create`, the workflow waits for `/codeo:close`, not for review; a close interrupted between `pr create` and the record shows `/codeo:close` with the pull request already open``
  inside the same parentheses, wrapped as the surrounding lines are.
- [ ] **Step 4: Proof of done.** `grep -c 'archive push to .pr create' scripts/inflight.sh` prints `0`; `grep -c 'archive push and .pr create' docs/handoff.md` prints `0`; `grep -c 'pull request already open' scripts/inflight.sh docs/handoff.md` prints `1` for each; `bash -n scripts/inflight.sh` exits 0; `git diff -U0 main -- scripts/inflight.sh | grep '^[+-][^+-]' | grep -vc '^[+-][[:space:]]*#'` prints `0`; and `bash tests/inflight.test.sh` ends `all cases passed`.

### Task 5: Changelog fragment and the whole suite

**Files:** `changelog.d/257.md` (new)

- [ ] **Step 1: Write `changelog.d/257.md`** in the form of `changelog.d/256.md`:
  ```
  Config schema: none
  Shared state: none
  Safe to bump mid-workflow: yes

  - Corrected wording in `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/dossier.md`, `docs/handoff.md` and the comments of `scripts/intake.sh` and `scripts/inflight.sh`: `/codeo:doctor` reports checks and `/codeo:meta` marks stale facts in its ⚠️ column, the template's Dockerfile has no language runtime while this repository's image adds `python3`, the plain-bash rule covers codeo's own scripts, hooks and tests and not `examples/`, only an issue's or a draft's intake commit adds every file in the directory, and the `/codeo:close` wait ends when `close` writes the pull request record (#257).
  ```
- [ ] **Step 2: Proof of done.** `bash tests/changelog.test.sh` passes; `bash tests/run.sh` ends `all cases passed`; and `git diff --stat main` lists only the nine files in File Structure (plus this plan and the `.codeo/257/` dossier).

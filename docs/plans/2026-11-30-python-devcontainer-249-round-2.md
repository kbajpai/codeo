# Python in this repository's dev container, round 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Answer QC round 1: make the plain-bash rule in `CONTRIBUTING.md` cover every committed script instead of a list of directories (F1, blocking), and fix the non-blocking findings F2, F4 and F5.

**Architecture:** Wording in two documents and one tighter check in an existing test. Nothing that runs changes: `.devcontainer/Dockerfile` is not touched, so the image the engineer built on their host (`Python 3.14.4`) is still the image this branch builds.

**Tech Stack:** Markdown; bash tests under `tests/`.

**Spec:** `.codeo/249/qc.md` round 1 (findings F1-F5, Q2 answered A). Round 1's plan, `docs/plans/2026-11-29-python-devcontainer-249.md`, stands for everything this round does not change; its Global Constraints bind this round too, except the one this round replaces (below).

## Decision

| Finding | This round | Why |
|---|---|---|
| F1, blocking: the rule's directory list leaves out `.devcontainer/scripts/*.sh`, the `.devcontainer/codeo*` launchers, `.sbx/codeo-sandbox.sh` and `.claude/hooks/session-start.sh`, and calls all of `templates/` bash | **Fixed, Task 2.** The rule names no directory | A list goes stale with the next new directory; "every script this repository commits" cannot (Q2: A) |
| F2: "codeo's own container does exactly that" is not literally true | **Fixed, Task 3** | One sentence, in a file this branch already changes |
| F4: the test's `grep -qw python3` also accepts `python3-minimal` | **Fixed, Task 1** | Round 1's constraint is "`python3`, not `python3-minimal`", and the test should hold it |
| F5: "so … so" in the rule | **Gone with Task 2's rewrite** | Same sentence as F1 |
| F3: `.devcontainer/README.md:308` says the Dockerfile has no language runtime | **Not here; left for `/codeo:triage`** | The sentence is addressed to adopters of the template, and #243's plan lists `.devcontainer/README.md` in its footprint |
| Extending the rule with a test that scans committed files for Python | Rejected | Out of scope in the issue |

## Global Constraints

- **Round 1's constraints stand:** no invariants document and no shared environment are configured; the shipped template and the sbx image are not touched; nothing under `skills/**` is touched, so no lease is taken.
- **Replaced from round 1:** "The rule written in Task 3" listed directories. This round's rule is the two sentences in Task 2, exact, and names none.
- **`.devcontainer/Dockerfile` is not touched in this round.** Task 1 edits it only temporarily, to watch the test fail, and restores it with `git checkout`. After the round, `git diff e0ff6ea..HEAD -- .devcontainer/Dockerfile` prints nothing, which is what lets the host run recorded in `qc.md` Q1 (`Python 3.14.4`) stand for criterion 1. No task runs on the engineer's host.
- **`changelog.d/249.md` is not touched:** its bullet says `CONTRIBUTING.md` says committed code stays plain bash, which stays true.
- **Documentation:** the two pages this round changes are `CONTRIBUTING.md` (Task 2) and `docs/container-templates.md` (Task 3). No diagram changes. Text is present tense, with no issue number and no history.
- **Proofs:** the `shell` suite has no `filter`; Task 1 is proved by `bash tests/run.sh containers`, the documentation tasks by the `grep` each names, and Task 3 ends with the whole suite, `bash tests/run.sh`, which must end `all cases passed`.
- **Footprint against other workflows:** #243 and #200 share no file with this round.

## Review Focus

- The new rule read as forbidding Python in a session: its second sentence says a session may use it.
- The new rule narrowed again by an example: neither sentence names a directory or a file.
- Task 1's temporary Dockerfile edit left behind: Step 4 restores it and `git status --short` must print nothing before the commit of the test.
- The tighter check failing on the real install line because of its trailing backslash: the pattern allows spaces and a backslash after `python3`.

## File Structure

| File | Change |
|---|---|
| `tests/containers.test.sh` | the positive check of `codeos_toolchain_installs_python3_and_the_template_names_no_python` matches `python3` as a whole package name |
| `CONTRIBUTING.md` | the body of `## Committed code stays plain bash` (line 9) replaced |
| `docs/container-templates.md` | line 121, last sentence replaced |

---

### Task 1: the test accepts `python3` only, not `python3-minimal` (F4)

**Files:**
- Modify: `tests/containers.test.sh`, the case `codeos_toolchain_installs_python3_and_the_template_names_no_python`

- [ ] **Step 1: See today's check pass on the wrong package.** In `.devcontainer/Dockerfile`, change the line `        python3 \` to `        python3-minimal \` (do not commit this). Run: `bash tests/run.sh containers`. Expected: ends `all cases passed`, which is the defect.
- [ ] **Step 2: Tighten the check.** In the case, replace `grep -qw python3` with `grep -qE '^[[:space:]]+python3[[:space:]\\]*$'`, keeping the process substitution and the `grep -v '^[[:space:]]*#'` filter as they are. The pattern matches a line that holds `python3` alone, as the apt list writes each package, optionally followed by spaces and the line-continuation backslash.
- [ ] **Step 3: See it fail.** Run: `bash tests/run.sh containers`. Expected: `FAIL: codeo's toolchain section does not install python3`.
- [ ] **Step 4: Restore the Dockerfile and see it pass.** Run: `git checkout .devcontainer/Dockerfile`, then `bash tests/run.sh containers`. Expected: ends `all cases passed`. Then `git status --short` lists only `tests/containers.test.sh`.
- [ ] **Step 5: Commit.** `git add tests/containers.test.sh`; subject `test: pin the python3 package by its whole name (#249)`.

### Task 2: the plain-bash rule covers every committed script (F1, F5)

**Files:**
- Modify: `CONTRIBUTING.md:9`

- [ ] **Step 1: Replace the section's body** (the one paragraph under `## Committed code stays plain bash`) with exactly these two sentences, as one paragraph:

  ```
  Every script this repository commits, its tests included, is plain bash and does not require Python, because a project that adopts codeo may not have it. This repository's dev container has `python3` as a tool for a session, such as for a bulk edit: a session may use it, but no committed file may require it.
  ```

  The heading and every other line of the file stay as they are.
- [ ] **Step 2: Prove it.** Run: `grep -c 'Every script this repository commits, its tests included, is plain bash' CONTRIBUTING.md`. Expected: `1`. Run: `grep -c 'The files this repository commits that run' CONTRIBUTING.md`. Expected: `0`. Then run `bash tests/run.sh changelog`. Expected: ends `all cases passed` (that test reads `CONTRIBUTING.md`).
- [ ] **Step 3: Commit.** `git add CONTRIBUTING.md`; subject `docs: the plain-bash rule covers every committed script (#249)`.

### Task 3: `docs/container-templates.md` says what codeo's container does (F2), and the whole suite

**Files:**
- Modify: `docs/container-templates.md:121`

- [ ] **Step 1: Replace the paragraph's last sentence.** `codeo's own container does exactly that and still commits only plain bash.` becomes `codeo's own container installs \`python3\` in its toolchain section and still commits only plain bash.` (with plain backticks around `python3`). The rest of the paragraph, including the `RUN` example, stays.
- [ ] **Step 2: Prove it.** Run: `grep -c 'does exactly that' docs/container-templates.md`. Expected: `0`. Run: `grep -c 'installs .python3. in its toolchain section' docs/container-templates.md`. Expected: `1`. Then run `bash tests/run.sh`. Expected: ends `all cases passed`.
- [ ] **Step 3: Commit and push.** `git add docs/container-templates.md`; subject `docs: say what codeo's own container installs (#249)`; then `git push`.

## Acceptance criteria

| Criterion | Where it is proved after this round |
|---|---|
| `python3 --version` succeeds as `dev` after a rebuild | the engineer's host run in `qc.md` Q1 (`Python 3.14.4`); `git diff e0ff6ea..HEAD -- .devcontainer/Dockerfile` prints nothing |
| the Dockerfile change sits only between the markers | unchanged from round 1; `bash tests/run.sh containers` |
| the template Dockerfile and the sbx image are unchanged | unchanged from round 1; Task 1's case |
| `docs/container-templates.md` suggests Python | Task 3, Step 2 |
| `CONTRIBUTING.md` states the rule | Task 2, Step 2 |

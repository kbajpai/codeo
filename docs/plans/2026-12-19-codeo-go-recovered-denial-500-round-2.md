# `codeo go` recovered denial, round 2: the README sentence Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The two user pages that describe the `init` step of `codeo go` say what the code does after #500: `.devcontainer/README.md` stops saying a run needs "no permission denial", and `docs/troubleshooting.md` stops saying the container "started" at the moment the note is printed.

**Architecture:** Documentation only. Round 1 (`docs/plans/2026-12-19-codeo-go-recovered-denial-500.md`, tasks 1-3, built and committed) changed `cmd_go`; `/codeo:qc` round 1 found that plan named no task for the paragraph of `.devcontainer/README.md` that describes the same behaviour (F1, blocking) and that one phrase in `docs/troubleshooting.md` overstates what the note means (F2, non-blocking). This round replaces one sentence in each page. No code, test, template, manifest or changelog fragment changes.

**Tech Stack:** Markdown; the documentation-reading test files run by `bash tests/run.sh`.

**Spec:** issue #500, `.codeo/500/qc.md` round 1 (F1, F2) and `.codeo/500/plan.md` (Q5, Q6 answered). Round 1's plan stays as written and is not edited.

## Global Constraints

- **Two sentences, two files.** Only `.devcontainer/README.md` and `docs/troubleshooting.md` change, each by the one replacement its task gives. `.devcontainer/README.md` is hand-written: it has no copy under `templates/containers/`, so `containers.sh --stamp` and `--force` are not run and `templates/containers.manifest` does not change.
- **Exact strings, as in the code.** The note is `codeo: note: go: init: recovered from permission denial(s) (<tools>)`; the failure is `codeo: go: init: the run was denied permission (<tools>)`.
- **Page style.** Present tense, no issue number, no "now" or "no longer": the pages describe what the system does.
- **Not in this round (Q6).** The empty-`tool_name` case and the denial not being mentioned when the lookup fails or several branches exist stay as round 1 left them; QC recorded them as non-blocking.
- **`changelog.d/500.md` is unchanged:** its two bullets already describe the behaviour, and a documentation correction adds no user-visible change.
- **The suite has no single-test filter.** Each task's proof is `bash tests/run.sh` with the patterns of the test files that read the page.
- **No invariants document, shared environment or `wiki` module is configured.** The lock's `host` is `container`: every task runs in this session's shell.
- **Footprint check.** #499 (`plan`) lists `.devcontainer/README.md` for its `codeo list` section; this round edits the "`codeo go` has eight steps" paragraph: proceed and coordinate (Q5). The round-1 overlaps stand as answered (Q3, Q4, and `qc.md` Q1).

## Review Focus

- **The container step fails after the note.** A reader who sees the note and then `codeo: go: container: …` must not have been told the container started. Task 2's wording says `go` goes on to the `container` step, nothing more.
- **A reader looking for the signed-out line after a denied run.** Task 1's text says that failure carries no signed-out line, so its absence is not read as a second fault.
- **Other pages that repeat the old rule.** Checked: `grep -rn 'permission denial' --include=*.md .` outside `.codeo/`, `docs/plans/` and `changelog.d/` finds only the two sentences this plan changes. `codeo.1` names no denial behaviour.
- **Tests that pin README text.** `tests/cmd-mode.test.sh` and `tests/close-removal.test.sh` read `.devcontainer/README.md`; neither pins the replaced sentence, and Task 1's proof runs both.
- **#499 editing the same file.** Its section is elsewhere in the page; the replaced sentence is inside one long paragraph line (line 373), so a conflict arises only if #499 also edits that line.

---

## File Structure

- Modify: `.devcontainer/README.md` — one sentence in the paragraph that begins "`codeo go` has eight steps" (line 373).
- Modify: `docs/troubleshooting.md` — the last clause of one sentence in the Symptom bullet of **A `codeo go` whose headless init or verify failed** (line 170).

### Task 1: The README's `init` and `verify` sentence

**Files:**
- Modify: `.devcontainer/README.md`

**Interfaces:**
- Consumes: the exact strings in Global Constraints.
- Produces: nothing a later task reads.

- [ ] **Step 1: See the stale sentence.** Run `grep -c 'with no permission denial' .devcontainer/README.md`. Expected: `1`.
- [ ] **Step 2: Replace it.** In the paragraph on line 373, replace exactly

```text
The run must report success with no permission denial, and exactly one origin branch must hold `.codeo/<N>/init.md` afterwards (the `verify` step).
```

with

```text
The run must report success, and exactly one origin branch must hold `.codeo/<N>/init.md` afterwards (the `verify` step). A run that was denied a tool call, by a permission rule or a hook, and still pushed its one branch is not a failure: `go` prints `codeo: note: go: init: recovered from permission denial(s) (<tools>)` on stderr and goes on to the `container` step. A denied run that pushed no branch stops with `codeo: go: init: the run was denied permission (<tools>)`, and that failure has no signed-out line.
```

Nothing else on the line changes; the sentence that follows ("Then `go` starts the container itself, …") stays directly after the new text.
- [ ] **Step 3: Verify.** `grep -c 'with no permission denial' .devcontainer/README.md` prints `0`; `grep -c 'recovered from permission denial(s) (<tools>)' .devcontainer/README.md` prints `1`; `git diff --stat` lists only `.devcontainer/README.md`, 1 line changed.
- [ ] **Step 4: Run the tests that read the page.** `bash tests/run.sh cmd-mode close-removal readme`. Expected: exit 0.
- [ ] **Step 5: Commit** the file by name: `docs: the README says how codeo go treats a recovered permission denial (#500)`.

**Proof of done (Task 1):** `grep -c 'with no permission denial' .devcontainer/README.md` prints `0` and `bash tests/run.sh cmd-mode close-removal readme` exits 0.

### Task 2: The troubleshooting phrase

**Files:**
- Modify: `docs/troubleshooting.md`

**Interfaces:**
- Consumes: nothing from Task 1.
- Produces: nothing a later task reads.

- [ ] **Step 1: See the phrase.** Run `grep -c 'the run finished another way, and the container started\.' docs/troubleshooting.md`. Expected: `1`.
- [ ] **Step 2: Replace it.** In the Symptom bullet (line 170), replace exactly `the run finished another way, and the container started.` with ``the run finished another way, and `go` went on to the `container` step.`` Nothing else in the entry changes.
- [ ] **Step 3: Verify.** The Step 1 command prints `0`; ``grep -c 'and `go` went on to the `container` step\.' docs/troubleshooting.md`` prints `1`; `git diff --stat` lists only `docs/troubleshooting.md`, 1 line changed.
- [ ] **Step 4: Run the tests that read the page.** `bash tests/run.sh docs close-removal quickstart`. Expected: exit 0.
- [ ] **Step 5: Commit** the file by name: `docs: the recovered-denial note means go went on to the container step (#500)`.

**Proof of done (Task 2):** `grep -c 'the container started\.' docs/troubleshooting.md` prints `0` for that sentence (Step 1's command prints `0`) and `bash tests/run.sh docs close-removal quickstart` exits 0.

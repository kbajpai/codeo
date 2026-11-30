# Python in this repository's dev container Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Install the full `python3` in this repository's own dev container, as a tool for sessions only, and write down that everything codeo commits stays plain bash.

**Architecture:** One apt package inside the "Project toolchain" markers of `.devcontainer/Dockerfile`, a test that pins it there and keeps it out of the shipped template, a sentence in each of two documents, and a changelog fragment. The shipped template, the sbx image and every script, hook and test stay as they are.

**Tech Stack:** Dockerfile (Ubuntu 26.04, apt), bash tests under `tests/`, Markdown.

**Spec:** `.codeo/249/init.md` (the issue restated, its acceptance criteria) and `.codeo/249/plan.md` (Q1: a throwaway image proves the build; Q2: one test, on the Dockerfile only). No separate reference doc.

## Decision

| Option | Verdict |
|---|---|
| Python in this repository's container only, a suggestion in `docs/container-templates.md` (`issue.md` Q1: B) | **Chosen.** The template stays stack-neutral, every adopting project is unaffected |
| Python in the shipped template, or in the sbx image | Rejected: breaks the "no language runtime" promise (`docs/container-templates.md:111`); out of scope |
| `python3-minimal` | Rejected (`issue.md` Q3): lacks much of the standard library, and size is not a constraint |
| A test or CI check that fails when committed code uses Python | Rejected: out of scope in the issue; the rule is written, not enforced |

## Global Constraints

- **Invariants:** the project configures none (`.invariants` is unset), so there is nothing to check this plan against.
- **No shared environment:** `.environment.resource` is unset; no task carries `Needs lease:`.
- **Edits to `.devcontainer/Dockerfile` stay between the two toolchain marker comments.** `codeos_dockerfile_equals_the_template_outside_the_toolchain_section` (`tests/containers.test.sh`) already fails the suite otherwise, so the header comment ("no language runtimes") stays as it is.
- **The shipped template and the sbx image are not touched:** `templates/containers/.devcontainer/Dockerfile` and everything under `templates/containers/.sbx/` and `.sbx/`. Task 1's test pins the template Dockerfile as Python-free.
- **The package is `python3`**, not `python3-minimal`; no `pip`, no `venv`, no VS Code Python extension (`tests/containers.test.sh` pins the extension list).
- **The rule written in Task 3:** committed scripts, hooks, tools, templates, `install.sh` and tests do not depend on Python. Python is for a session's one-off bulk edits.
- **Order:** Task 5 builds the image from the pushed branch, so it runs after Tasks 1-4 are committed and pushed. It is the only task off this checkout.
- **Documentation:** two pages move, each with its own task: `docs/container-templates.md` (Task 2) and `CONTRIBUTING.md` (Task 3). `.devcontainer/README.md` line 308 ("The Dockerfile has no language runtime") is addressed to a project adopting the template and stays true, so it is not touched. No diagram changes. There is no wiki module.
- **Proofs:** the `shell` suite has no `filter`, so a task with a test is proved by `bash tests/run.sh containers` (the file's name as the pattern) and a documentation task by the named `grep`; Task 4 ends with the whole suite, `bash tests/run.sh`, which must end `all cases passed`.
- **No skill is touched**, so the change takes no `skill:` lease. Workflow #243 shares no file with this plan.

## Review Focus

- Python ending up outside the markers, or in the template: Task 1's test and the existing outside-the-markers test both fail the suite.
- The apt line losing `--no-install-recommends` or `rm -rf /var/lib/apt/lists/*` when `python3` is added: the layer grows for nothing. Task 1 keeps the existing `RUN` and adds only the package.
- A reader taking the new `CONTRIBUTING.md` rule to forbid using Python in a session: Task 3 says in one sentence that a session may use it and a committed file may not need it.
- The throwaway image of Task 5 not being removed: its last command removes it.

## File Structure

| File | Change |
|---|---|
| `.devcontainer/Dockerfile` | toolchain section (lines 38-44): the comment reworded, `python3` added to the `apt-get install` list |
| `tests/containers.test.sh` | one new case, added to the `for c in` list |
| `docs/container-templates.md` | *Adding your toolchain*: one paragraph suggesting Python as an example |
| `CONTRIBUTING.md` | a new `## Committed code stays plain bash` section after *Dev container* |
| `changelog.d/249.md` | new: the entry for this change |

```mermaid
flowchart LR
    T1["Task 1: python3 in the toolchain section<br/>test first: containers"] --> T2["Task 2: docs/container-templates.md"]
    T2 --> T3["Task 3: CONTRIBUTING.md rule"]
    T3 --> T4["Task 4: changelog.d/249.md<br/>whole suite"]
    T4 --> PUSH["commit + push"]
    PUSH --> T5["Task 5, engineer's host:<br/>throwaway image, python3 --version"]
    T5 --> QC["/codeo:qc"]
```

---

### Task 1: `python3` in this repository's toolchain section

**Files:**
- Modify: `.devcontainer/Dockerfile:39-43` (inside the markers)
- Test: `tests/containers.test.sh`

**Interfaces:**
- Produces: the case `codeos_toolchain_installs_python3_and_the_template_names_no_python`, run by the file's `for c in` list.

- [ ] **Step 1: Write the failing test.** In `tests/containers.test.sh`, after `codeos_dockerfile_equals_the_template_outside_the_toolchain_section`, add `codeos_toolchain_installs_python3_and_the_template_names_no_python`. It fails with `codeo's toolchain section does not install python3` unless `grep -qw python3` finds a match in `<(sed -n '/^# ---- Project toolchain/,/^# ---- End project toolchain/p' "$plugin_root/.devcontainer/Dockerfile")`. It fails with `the shipped template names Python` when `grep -rqi python` matches `templates/containers/.devcontainer/Dockerfile` or `templates/containers/.sbx`. Use process substitution or a here-string, not a pipe into `grep -q` (`CONTRIBUTING.md`, *Tests*). Add the name to the `for c in` list.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh containers`. Expected: `FAIL: codeo's toolchain section does not install python3`.
- [ ] **Step 3: Edit the toolchain section.** Add `python3` after `shellcheck` in the existing `apt-get install -y --no-install-recommends` list, and replace the comment line 39 with: `# codeo is plain bash: shellcheck is the tool its shell suites lint with. python3 is there for bulk and scripted edits in a session; nothing committed here uses it.`
- [ ] **Step 4: Run it to see it pass.** Run: `bash tests/run.sh containers`. Expected: ends `all cases passed`, so the outside-the-markers case still passes too.
- [ ] **Step 5: Commit.** `git add tests/containers.test.sh .devcontainer/Dockerfile` and commit `feat(devcontainer): python3 as a session tool in codeo's own container (#249)`.

### Task 2: `docs/container-templates.md` suggests Python as an example

**Files:**
- Modify: `docs/container-templates.md`, *Adding your toolchain* (after the paragraph that starts `Put every RUN`)

- [ ] **Step 1: Add the paragraph.** One paragraph: a runtime you want only as a tool in the container, such as `python3` for bulk edits and JSON transforms in a session, belongs in the same section, as `RUN apt-get update && apt-get install -y --no-install-recommends python3 && rm -rf /var/lib/apt/lists/*`; codeo's own container does exactly that and still commits only plain bash. The page's other sentences, including "no language runtime", stay.
- [ ] **Step 2: Prove it.** Run: `grep -c 'python3' docs/container-templates.md`. Expected: a count of 2 or more. Then run `bash tests/run.sh readme`. Expected: ends `all cases passed` (that test reads this page).
- [ ] **Step 3: Commit.** `git add docs/container-templates.md`; subject `docs: suggest python3 as a project-toolchain example (#249)`.

### Task 3: the plain-bash rule in `CONTRIBUTING.md`

**Files:**
- Modify: `CONTRIBUTING.md`, a new `## Committed code stays plain bash` section between *Dev container* and *Hosted sessions*

- [ ] **Step 1: Write the section.** Two sentences, in the file's voice: the files this repository commits that run (`scripts/`, `lib/`, `hooks/`, `tools/`, `templates/`, `install.sh`, `tests/`) are plain bash and do not require Python, because a project that adopts codeo may not have it; this repository's dev container installs `python3` only so a session can make a bulk edit, and a session may use it where a committed file may not need it.
- [ ] **Step 2: Prove it.** Run: `grep -n 'plain bash' CONTRIBUTING.md`. Expected: the new heading and the sentence. Then run `bash tests/run.sh changelog`. Expected: ends `all cases passed` (that test reads `CONTRIBUTING.md`).
- [ ] **Step 3: Commit.** `git add CONTRIBUTING.md`; subject `docs: committed code stays plain bash (#249)`.

### Task 4: changelog fragment, and the whole suite

**Files:**
- Create: `changelog.d/249.md`

- [ ] **Step 1: Write the fragment** with the three header lines `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then one bullet: this repository's dev container now has `python3` for session tooling, `docs/container-templates.md` suggests it as a toolchain example, and `CONTRIBUTING.md` says committed code stays plain bash; the shipped template and the sbx image are unchanged (#249).
- [ ] **Step 2: Prove it.** Run: `bash tools/changelog.sh cat`. Expected: the output contains `(#249)`. Then run `bash tests/run.sh`. Expected: ends `all cases passed`.
- [ ] **Step 3: Commit and push.** `git add changelog.d/249.md`; subject `docs: changelog entry for #249`; then `git push`, so Task 5 can build from the branch.

### Task 5: build the image and run `python3 --version`

Runs on: the engineer's host

**Files:** none.

Three commands, one at a time, each a single command with no shell syntax, so any shell reads them the same way. The repository is public, so the build needs no login.

- [ ] **Step 1: Build.** Run: `docker build -t codeo-249-proof https://github.com/kbajpai/codeo.git#feat/249-add-python-this-repo-s:.devcontainer`. Expected: exits 0.
- [ ] **Step 2: Run.** Run: `docker run --rm codeo-249-proof python3 --version`. Expected: one line, `Python 3.` followed by the version, which is acceptance criterion 1 (the image's user is `dev`).
- [ ] **Step 3: Remove the image.** Run: `docker rmi codeo-249-proof`. Expected: `Untagged: codeo-249-proof:latest`.

The running container `codeo-249` gets Python the next time it is rebuilt (`codeo issue 249 --rebuild`); nothing here needs that.

## Acceptance criteria

| Criterion | Where it is proved |
|---|---|
| `python3 --version` succeeds as `dev` after a rebuild | Task 5, Step 2 |
| the Dockerfile change sits only between the markers | Task 1, Step 4 (the outside-the-markers case) |
| the template Dockerfile and the sbx image are unchanged | Task 1's new case, and `git diff main --stat` shows neither |
| `docs/container-templates.md` suggests Python | Task 2, Step 2 |
| `CONTRIBUTING.md` states the rule | Task 3, Step 2 |

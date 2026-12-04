# Round 3: Correct the Rebuild Advice and the Doctor Check Count Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the two blocking findings `/codeo:qc` round 2 sent back on #271, on top of the built first-round and second-round plans, which stay as written: the README tells a reader to do things that do not clear a mismatch (F1), and `docs/setting-up.md` counts two conditional doctor checks (F2).

**Architecture:** Pages only. No script, test, template or stamp changes. Three sentences that list doctor's checks are brought level with the code after `main` (with #272's `tools` check) is merged in, and one README paragraph is rewritten from the code's own rules for where a build reads its Dockerfile.

**Tech Stack:** Markdown; the shell suite (`bash tests/run.sh [pattern]`) as the proof that the pages still pass the page tests.

**Spec:** `.codeo/271/qc.md` round 2 (F1, F2) and `.codeo/271/plan.md` (Q14-Q16).

## Findings, and what this round does with each

| Finding | Owner | This round |
|---|---|---|
| F1 `.devcontainer/README.md:170`: "commit the edits there" clears nothing, and "another branch" holds only for `home` | plan | Task 1 |
| F2 `docs/setting-up.md:75` says "Two more checks"; line 11 and the `config` entry in `docs/troubleshooting.md` omit `image` | plan | Task 2; the page joins the footprint (Q14: beside #201) |
| F3 no trap for the export directory, F6 a `.dockerignore` that excludes `Dockerfile` | — | not done (Q16); they stay in `qc.md` for `/codeo:triage` |
| F4, F5, F7, F8 | — | not done; recorded in `qc.md` |

## What the code does (the facts Task 1 writes from)

- `record_of` hashes the **working-tree** file `$build_context/Dockerfile` (`.devcontainer/codeo-container.sh`, `record_of`). A commit on the host changes `codeo.ref` (the `-dirty` suffix goes) and never the hash.
- `choose_context`: `CODEO_CONTEXT` first; else the host checkout's `.devcontainer`; else the remote. For `home` the host checkout is used whatever branch it is on. For `issue` it is used only when it is on the issue's branch, and otherwise the build reads the issue's branch on the remote.
- The check compares the recorded hash with the clone's Dockerfile on every run, so a change to the clone's file (a pull, a discarded edit) can clear a mismatch with no rebuild.

## Global Constraints

- No invariants document, no shared environment and no `wiki` module is configured: no invariant check, no `Needs lease:` task, `wiki:` is `none`. The suite has no single-test filter; each task is proved by a `grep` it names and by `bash tests/run.sh <pattern>`.
- `/codeo:implement` merges `main` first (its step 2a). `main` holds #272 (86cb164) and conflicts with this branch in `.devcontainer/README.md`, `.devcontainer/scripts/devcontainer-start.sh`, `docs/troubleshooting.md`, `scripts/doctor.sh`, `templates/containers.manifest` and `tests/readme.test.sh`. The rule answered in Q12 and Q13 applies: keep both sides' blocks, combine the check lists and recount (`tests/readme.test.sh`'s `doctor_checks` gains `tools` and keeps `image`), and regenerate the manifest with `bash scripts/containers.sh --stamp`. Both tasks below are written against the merged tree; line numbers are this branch's before the merge.
- After the merge doctor has four checks that print only in some places: `priority-labels`, `containers`, `tools` and `image` (Q15).
- Pages describe what the system does: present tense, no issue numbers, no "now" or "no longer".
- #201 rewrites the same sentence of `docs/setting-up.md` (line 11) and of the `config` entry in `docs/troubleshooting.md`; answered *proceed and coordinate* (Q14): the second to merge keeps both sides' additions.
- Documentation moved by this round: `.devcontainer/README.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/troubleshooting.md`. No changelog bullet: nothing the software does changes.
- The first round's Task 8 (`Runs on: the engineer's host`) still stands, unchanged.

## Review Focus

- A reader with uncommitted Dockerfile edits on the host who follows the page: the page must not tell them to commit, and must say what does clear the mismatch (Task 1).
- A reader in an issue container whose host checkout is on `main`: the page must say the build reads the remote branch, not send them to switch the host's branch (Task 1).
- A reader in a dev container counting doctor's rows against `docs/setting-up.md` and `docs/skills.md`: both must count four conditional checks and name the same four (Task 2).
- The two sentences that say which checks do not read the config must agree with each other word for word on the list (Task 2).

## File Structure

| File | Change |
|---|---|
| `.devcontainer/README.md` | the paragraph after the image-check table (F1) |
| `docs/setting-up.md` | line 75's count and list; line 11's list of checks that do not read the config (F2) |
| `docs/skills.md` | line 320's count and list gain `tools` (Q15) |
| `docs/troubleshooting.md` | the `config` entry's list of checks that do not read the config gains `image` (F2) |

### Task 1: The README says what clears a mismatch a rebuild leaves

**Files:**
- Modify: `.devcontainer/README.md` (the paragraph that starts "A rebuild leaves the mismatch in two cases.", line 170)

- [ ] **Step 1: See the old text is there**

Run: `grep -c 'commit the edits there' .devcontainer/README.md`
Expected: `1`

- [ ] **Step 2: Replace that one paragraph with exactly this**

```markdown
A rebuild clears the mismatch only when its build source holds the same Dockerfile as the clone. When the mismatch stays, one side holds a Dockerfile change the other does not:

- **The clone holds a change the build source does not** (an edit made in the container, or a commit that is not pushed). Commit and push it, pull it into the host checkout when the build uses one, then rebuild. Or discard the change in the clone, which clears the mismatch with no rebuild.
- **The build source holds a change the clone does not.** Three sources can:
  - *Uncommitted Dockerfile edits in the host checkout.* The build reads the working tree as it is, so committing them on the host changes the `codeo.ref` label and not the hash. Discard them and rebuild; or commit and push them and pull them into the clone, which clears the mismatch with no rebuild.
  - *A host checkout on another branch than the clone*, for `codeo home` only, which builds from the host checkout whatever branch it is on. Put the host checkout on the clone's branch and rebuild. `codeo issue <N>` does not use a host checkout that is on another branch: it builds from the issue's branch on the remote.
  - *A remote branch ahead of the clone*, when the build reads the remote. Pull in the clone, which clears the mismatch with no rebuild.

With `CODEO_CONTEXT` set, the build source is that directory alone: point it at a `.devcontainer` that holds the clone's Dockerfile, or unset it, then rebuild.
```

The `mismatch` row of the table above it already ends "(see below the table)"; leave the row as it is.

- [ ] **Step 3: Prove it**

Run: `grep -c 'commit the edits there\|in two cases' .devcontainer/README.md`
Expected: `0`

Run: `grep -c 'changes the `codeo.ref` label and not the hash' .devcontainer/README.md`
Expected: `1`

Run: `bash tests/run.sh readme`
Expected: `all cases passed`, exit 0, no `FAIL` line.

- [ ] **Step 4: Commit**

```bash
git add .devcontainer/README.md
git commit -m "docs(container): say what clears a mismatch a rebuild leaves (#271)"
```

### Task 2: The pages count doctor's four conditional checks and place `image`

**Files:**
- Modify: `docs/setting-up.md` (lines 11 and 75)
- Modify: `docs/skills.md` (line 320)
- Modify: `docs/troubleshooting.md` (the `**config.**` entry, line 91)

- [ ] **Step 1: See the old text is there**

Run: `grep -c 'Two more checks print only in some projects' docs/setting-up.md`
Expected: `1`

- [ ] **Step 2: `docs/setting-up.md` line 75, replace the paragraph with exactly this**

```markdown
Four more checks print only in some places: `priority-labels` when `issue.priority` is `true`, `containers` when the project has container scripts (`.devcontainer/codeo-container.sh` or `.sbx/codeo-sandbox.sh`), `tools` in a dev container when `.codeo/config.json` lists `tools`, and `image` in a dev container that is not a sandbox, when the clone has `.devcontainer/scripts/image-check.sh`; see **priority-labels.**, **containers.**, **tools.** and **image.** in [Checks from /codeo:doctor](troubleshooting.md#checks-from-codeodoctor).
```

- [ ] **Step 3: The two "do not read the config" sentences**

In `docs/setting-up.md` line 11 and in the `**config.**` entry of `docs/troubleshooting.md`, the sentence ends "and `gh-auth`, `deps`, `overlays` and `superpowers` do not read the config." Change that ending, in both, to:

```markdown
and `gh-auth`, `deps`, `overlays`, `superpowers` and, in a dev container, `image` do not read the config.
```

Change nothing else in either sentence.

- [ ] **Step 4: `docs/skills.md` line 320**

In the sentence "The script runs thirteen checks: …, plus three that print only in some places: …":
- "plus three" becomes "plus four";
- between the `containers` clause (which ends "it also fails when the config cannot be rendered)") and ", and `image`, printed inside a dev container…", insert:

```markdown
, `tools`, printed in a dev container when `.codeo/config.json` lists `tools` (it checks that each listed command name resolves with `command -v`, and fails naming the ones that do not)
```

Fix the joining words so the list of four reads as one list (`priority-labels` …, `containers` …, `tools` …, and `image` …). If the merge of `main` already brought a `tools` clause into this sentence, keep one clause and only make the count four.

- [ ] **Step 5: Prove it**

Run: `grep -c 'Two more checks\|plus three\|plus two' docs/setting-up.md docs/skills.md`
Expected: `docs/setting-up.md:0` and `docs/skills.md:0`

Run: `grep -c 'Four more checks print only in some places' docs/setting-up.md`
Expected: `1`

Run: `grep -c 'plus four that print only in some places' docs/skills.md`
Expected: `1`

Run: `grep -c 'in a dev container, `image` do not read the config' docs/setting-up.md docs/troubleshooting.md`
Expected: `docs/setting-up.md:1` and `docs/troubleshooting.md:1`

Run: `bash tests/run.sh`
Expected: `all cases passed`, exit 0, no `FAIL` line.

- [ ] **Step 6: Commit**

```bash
git add docs/setting-up.md docs/skills.md docs/troubleshooting.md
git commit -m "docs: count doctor's four conditional checks and place the image check (#271)"
```


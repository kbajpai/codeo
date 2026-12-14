# `codeo open` documentation follow-up (round 2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every page that describes `codeo open` says what the command does once it attaches VS Code to containers, and one note in `codeo-container.sh` stops giving advice that cannot work.

**Architecture:** No design change. Round 1 (`docs/plans/2026-12-13-codeo-open-attach-vscode-379.md`) built the command; this round corrects the pages round 1 did not name, guarded by one test that fails while any of the old sentences remains.

**Tech Stack:** Markdown pages, bash tests (`tests/devcontainer.test.sh`, `tests/cmd-mode.test.sh`), the container templates and `scripts/containers.sh`.

**Spec:** the acceptance criteria of issue #379 (`.codeo/379/init.md`), and `.codeo/379/qc.md` round 3, findings F16-F20.

## Global Constraints

- Round 1's plan and its Global Constraints still bind: edit `templates/containers/.devcontainer/*` (the sources), then `bash tools/man-embed.sh`, `bash scripts/containers.sh --force`, `--stamp`, `--force`, and `--check` must exit 0; `codeo-container.sh` stays bash 3.2 clean.
- Pages describe what the system does, in the present tense: no "now", no "no longer", no issue number.
- The facts every page must agree with (from the code):
  - `codeo open home` and `codeo open <N>` of a container need `CODEO_HOME` like `shell`: with `CODEO_HOME` unset and `~/<codename>` a git checkout they stop with "is a git checkout; set CODEO_HOME".
  - `codeo open` asks for the GitHub login except with `--sandbox`.
  - `codeo open` of a container applies the ownership gate and takes `--override <words>`, as `codeo shell` does.
  - `codeo open <N>` opens a container or a sandbox; `--container` or `--sandbox` picks when both exist.
- `docs/dev-environment-sbx-evaluation.md` is a record of a past evaluation and is not changed. No wiki module.
- Tasks 1-2 are proved by the `shell` suite in this checkout; no shared environment.
- Round 1's Task 8 (the VS Code check on the engineer's host) is still owed and is not repeated here.

## Review Focus

- A page changed here that still carries one of the old sentences in a second place: the guard greps whole files, so it catches it.
- A `devcontainer.json` with comments: the note must name the cause (plain JSON), and the build must still go on.

---

### Task 1: Pages that describe `codeo open`

**Files:**
- Modify: `.devcontainer/README.md` (lines near 257, 676, 694, 696, and the pool sentence of *Opening a container in VS Code*)
- Modify: `docs/container-templates.md` (near 230), `docs/setting-up.md` (near 119), `docs/quickstart.md` (near 62), `docs/troubleshooting.md` (near 88), `.sbx/README.md` (the `open` table row near 71, the sentence near 77)
- Modify: `templates/containers/.devcontainer/codeo` (the second `CODEO_SSH_HOST` help line, "where it is required")
- Test: `tests/devcontainer.test.sh`

- [ ] **Step 1: Write the failing test** `docs_describe_open_of_a_container` in `tests/devcontainer.test.sh`, listed in `cases=( … )` after `docs_readme_describes_folder_trust`:

```bash
docs_describe_open_of_a_container() {
    local f
    for f in .devcontainer/README.md docs/container-templates.md docs/setting-up.md docs/quickstart.md docs/troubleshooting.md .sbx/README.md; do
        if grep -q 'open works on sandboxes only' "$repo/$f"; then fail "$f: still says open works on sandboxes only"; fi
        if grep -q 'works on a sandbox only' "$repo/$f"; then fail "$f: still says open works on a sandbox only"; fi
        if grep -q 'the sandbox forms of `open`' "$repo/$f"; then fail "$f: still lists only the sandbox forms of open"; fi
        if grep -q '`open` asks only when neither' "$repo/$f"; then fail "$f: still says open asks only without a kind flag"; fi
    done
    grep -q -- '--override "<words>"` on `codeo rm`, `codeo shell`, `codeo open` and `codeo issue`' "$repo/.devcontainer/README.md" || fail 'the README override paragraph does not name codeo open'
    if grep -q 'where it is required' "$repo/.devcontainer/codeo"; then fail 'the codeo help still calls CODEO_SSH_HOST required'; fi
}
```

- [ ] **Step 2: Run it:** `bash tests/devcontainer.test.sh` — expected: `FAIL docs_describe_open_of_a_container` lines for the six pages' old sentences, the override paragraph and the help.

- [ ] **Step 3: Edit the pages.** What each must say afterwards:
  - `.devcontainer/README.md` near 257 and 676, `docs/container-templates.md` near 230, `docs/setting-up.md` near 119: the commands that stop with "is a git checkout; set CODEO_HOME" are `home`, `issue`, `shell`, `open`, `list`, `default`, `update`, `go` and the sandbox forms of `rm` and `done`; the exceptions are `help`, `--version` and a container's `rm` and `done`. The clause about a container's `open` failing with "open works on sandboxes only" is removed.
  - `.devcontainer/README.md` near 694-696: the override paragraph reads "`--override "<words>"` on `codeo rm`, `codeo shell`, `codeo open` and `codeo issue` (`--rebuild` included)"; any list there of the commands that read the `codeo.owner` and `codeo.repo` labels before acting includes `codeo open`.
  - `.devcontainer/README.md`, *Opening a container in VS Code*: the pool sentence says the refusal is one line of `codeo open`'s own, printed after any `skipped <host>: did not answer` line the pool lookup prints.
  - `docs/quickstart.md` near 62: "`rm`, `shell` and `open` do not ask with `--sandbox`" replaces the two clauses about `rm`/`shell` and `open`.
  - `docs/troubleshooting.md` near 88: the `codeo-container:` prefix comes from `home`, `issue`, `shell home` and `open home`.
  - `.sbx/README.md` near 71: the `codeo` column of the `open` row is `codeo open <N> [--sandbox]`. Near 77: "`codeo open <N>` opens the sandbox, or the issue's dev container when that is what exists (see *Opening a container in VS Code* in `.devcontainer/README.md`)" replaces "`codeo open <N>` works on a sandbox only."
  - `templates/containers/.devcontainer/codeo`: the help line reads "used only in an SSH session, where it must be set whenever a VS Code program is found" (same wording as the first `CODEO_SSH_HOST` line).

- [ ] **Step 4: Refresh the copies:** `bash tools/man-embed.sh`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.

- [ ] **Step 5: Prove it:** `bash tests/devcontainer.test.sh` prints `all cases passed`; `bash tests/codeo-help.test.sh` prints `all cases passed`; `bash scripts/containers.sh --check` exits 0.

- [ ] **Step 6: Commit** the pages, the template, its copy, the manifest and the test, with the subject `docs: describe codeo open of a container on every page (#379)`.

### Task 2: The metadata note names plain JSON

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh` (`add_metadata`, the jq-failure note)
- Test: `tests/cmd-mode.test.sh` (`metadata_is_skipped_with_one_note_when_jq_fails`)

- [ ] **Step 1: Extend the test** `metadata_is_skipped_with_one_note_when_jq_fails`: add the assertion that stderr contains `plain JSON` and does not contain `after a rebuild`.
- [ ] **Step 2: Run it:** `bash tests/cmd-mode.test.sh` — expected: `FAIL metadata_is_skipped_with_one_note_when_jq_fails`.
- [ ] **Step 3: Change the note** to exactly: `codeo-container: note: no devcontainer.metadata: jq could not read devcontainer.json (it must be plain JSON, without comments); VS Code installs no extensions until that is fixed and the container rebuilt`. The other two notes are unchanged.
- [ ] **Step 4: Refresh and stamp** as in Task 1 Step 4.
- [ ] **Step 5: Prove it:** `bash tests/cmd-mode.test.sh` prints `all cases passed`; `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 6: Commit** with the subject `fix: say devcontainer.json must be plain JSON when jq cannot read it (#379)`.

## Not in this round

- F21/F14 (the rebuild note for a container opened with `--override`, and the note printing when `docker inspect` itself fails): left for `/codeo:triage` (the engineer chose this at Q9).
- Round 1's Task 8 stays as written.

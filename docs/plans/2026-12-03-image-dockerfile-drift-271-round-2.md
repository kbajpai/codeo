# Round 2: Close the QC Round 1 Findings for the Image Record Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the findings `/codeo:qc` round 1 sent back on #271, on top of the built first-round plan (`docs/plans/2026-12-03-image-dockerfile-drift-271.md`, Tasks 1-7, which stays as written): two pages say a rebuild builds from the container clone's Dockerfile (F1), `docs/skills.md` does not know doctor's `image` check (F2), the footprint lacks three files (F3), and the launcher's `git ls-remote` can stop at a prompt (F4).

**Architecture:** No new files in the code. `remote_ref` in `codeo-container.sh` (both copies) runs its one network call with prompts turned off, so a private remote gives `unknown` instead of a hang. Three pages are corrected to say what the code does. Nothing else in the first round's design changes.

**Tech Stack:** Bash (the launcher stays 3.2 clean), the shell suite under `tests/` (`bash tests/run.sh [pattern]`), `scripts/containers.sh --stamp`.

**Spec:** `.codeo/271/qc.md` round 1 (F1-F8) and `.codeo/271/plan.md` (Q9-Q10). The first-round plan is the design this builds on.

## Findings, and what this round does with each

| Finding | Owner | This round |
|---|---|---|
| F1 `.devcontainer/README.md:163` and `docs/troubleshooting.md:173` say the rebuild "builds from the Dockerfile the clone holds" | implement | Task 3 |
| F2 `docs/skills.md:320` and `:324` list doctor's checks without `image` | plan | Task 3; the page joins the footprint (Q9: beside #201) |
| F3 the footprint lacks `tests/containers.test.sh` and `tests/readme.test.sh` | plan | both join the footprint; no further edit to either is planned |
| F4 `git ls-remote` on the host can prompt | implement | Tasks 1-2 (Q10: include it) |
| F5 `codeo.ref` and the export are two reads | — | not done: only the ref label is affected, and the fix needs a different fetch design. Task 3 states the limit on the README page |
| F6 no trap for the export directory, F7 macOS hash path untested and noisy export failure, F8 implement's deferred minors | — | not done; they stay recorded in `qc.md` for `/codeo:triage` |

## Global Constraints

- No invariants document, no shared environment and no `wiki` module is configured: no invariant check, no `Needs lease:` task, `wiki:` is `none`. Each task is proved by `bash tests/run.sh <pattern>`; the suite has no single-test filter, so a pattern names the test file.
- The launcher stays bash 3.2 clean (`tests/cmd-mode.test.sh`'s portability scan). Every edit to `.devcontainer/codeo-container.sh` goes into `templates/containers/.devcontainer/codeo-container.sh` too (placeholders `@REPO_SLUG@`, `@BASE_BRANCH@`, `@CODENAME@`), each copy's `# codeo-template: 4` becomes `5`, and `bash scripts/containers.sh --stamp` rewrites the manifest (Task 2).
- Pages describe what the system does: present tense, no issue numbers, no "now" or "no longer". The changelog fragment is the one place a `(#271)` belongs.
- Other workflows in flight: #201 rewrites `docs/skills.md:320`, `tests/readme.test.sh`'s check list, `docs/troubleshooting.md`, `scripts/doctor.sh` and the manifest; #262 edits the manifest, the README and `docs/container-templates.md`. All are answered *proceed and coordinate* (Q5-Q9 here, Q1-Q2 in `qc.md`): the second to merge combines both sides, recounts the checks and re-runs `--stamp`.
- Documentation moved by this round: `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/skills.md`, `changelog.d/271.md`. `docs/container-templates.md` is not touched again.
- The first round's Task 8 (`Runs on: the engineer's host`) still stands, unchanged, and is still the only proof of the real BuildKit export.

## Review Focus

- A private https remote with no credential helper: `codeo home` must go on and label the image `codeo.ref=unknown`, not wait at a prompt (Task 1's case).
- An engineer who already sets `GIT_SSH_COMMAND` (a custom key): the guard must add `-oBatchMode=yes` to their command, not replace it (Task 1's second case).
- A Dockerfile edited inside the container and not pushed: the pages must say the named rebuild alone does not clear the mismatch (Task 3).
- A reader of `docs/skills.md` counting doctor's rows inside a container: the page's count and list must include `image` (Task 3).

## File Structure

| File | Change |
|---|---|
| `.devcontainer/codeo-container.sh` and its template | `remote_ref` runs `git ls-remote` with prompts off; stamp 5 |
| `tests/cmd-mode.test.sh` | two cases for the guard |
| `templates/containers.manifest` | restamped |
| `.devcontainer/README.md`, `docs/troubleshooting.md` | what a rebuild builds from (F1); the ref-label limit (F5) on the README |
| `docs/skills.md` | doctor's `image` check (F2) |
| `changelog.d/271.md` | one bullet for the guard |

### Task 1: `git ls-remote` never prompts

**Files:** modify `.devcontainer/codeo-container.sh:244`, the same line of `templates/containers/.devcontainer/codeo-container.sh`, `tests/cmd-mode.test.sh`.

**Interfaces:** `remote_ref <ref>` keeps its contract: it prints the commit the remote branch is at, or `unknown`.

- [ ] **Step 1: write the failing cases** in `tests/cmd-mode.test.sh`, listed in the `cases=( … )` array. Both put a stub `git` first on the stub PATH (a directory used as `cm_git_bin`) that, for `ls-remote`, writes `${GIT_TERMINAL_PROMPT-unset}|${GIT_SSH_COMMAND-unset}` to `$cm_dir/git-env` and prints `0123456789abcdef0123456789abcdef01234567<TAB>refs/heads/main`, and exits 0 for every other subcommand; both run `home` as a remote build (`CM_REPO` set).
  - `remote_ref_runs_git_with_prompts_off`: `$cm_dir/git-env` holds exactly `0|ssh -oBatchMode=yes`, and the `docker build` call carries `--label codeo.ref=0123456789abcdef0123456789abcdef01234567`.
  - `remote_ref_keeps_the_engineers_ssh_command`: run with `GIT_SSH_COMMAND='ssh -i /k'` in the environment (add a `CM_SSH` knob to `cm_run`, which today passes no such variable); `$cm_dir/git-env` holds exactly `0|ssh -i /k -oBatchMode=yes`.
- [ ] **Step 2: see them fail.** Run the proof below. Expected: both new cases fail on the `git-env` content (`unset|unset`), every other case passes.
- [ ] **Step 3: implement** in both copies. In `remote_ref`, the call becomes `GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -oBatchMode=yes" git ls-remote "$repo_url" "refs/heads/$1" 2>/dev/null`; the function's comment says a remote that would ask for a credential or a passphrase gives `unknown`. Raise `# codeo-template: 4` to `5` in each copy.
- [ ] **Step 4: see them pass.**
- [ ] **Step 5: commit** the three files, staged by name.

**Proof of done:** `bash tests/run.sh cmd-mode` exits 0 and prints `all cases passed`, portability scan included.

### Task 2: Restamp the manifest

**Files:** modify `templates/containers.manifest`.

- [ ] **Step 1:** run `bash scripts/containers.sh --stamp`. Expected: `containers: stamp ok`, and the manifest's `codeo-container.sh` line reads revision 5 with a new hash; no other line changes and the file still has 15 lines.
- [ ] **Step 2: commit** the manifest, staged by name.

**Proof of done:** `bash tests/run.sh template-manifest` and `bash tests/run.sh containers` exit 0, and `bash scripts/containers.sh --check` exits 0.

### Task 3: The three pages say what the code does

**Files:** modify `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/skills.md`, `changelog.d/271.md`. Read `choose_context` and `remote_ref` in `.devcontainer/codeo-container.sh`, `.devcontainer/scripts/image-check.sh` and the `image` block in `scripts/doctor.sh` first, and write from them.

- [ ] **`.devcontainer/README.md`, `### What the image records`, the `mismatch` row (line 163).** Replace "The rebuild builds from the Dockerfile the clone holds (see *Which Dockerfile a build uses*) and replaces the record." It must say: the rebuild runs on the host and builds from the source *Which Dockerfile a build uses* gives (`CODEO_CONTEXT`, the host checkout's working tree, or the remote branch), never from the container's clone; it replaces the record; and it clears the mismatch only when that source holds the same Dockerfile as the clone. Then name the two cases where it does not, each with what to do: a Dockerfile edited in the container (commit and push it, and pull it into the host checkout when the build uses one); a host checkout on another branch or with uncommitted Dockerfile edits (put it on the branch the container's clone is on, or commit the edits there). Keep it inside the table cell or move the detail to a short paragraph under the table, whichever keeps the table readable.
- [ ] **Same subsection, the `codeo.ref` description.** Add one sentence: for a remote build the commit is read from the remote just before the fetch, so a branch that moves in between is labelled with a commit other than the one built; the Dockerfile hash is always of what was built. And one clause: a remote that would ask for a credential gives `unknown`.
- [ ] **`docs/troubleshooting.md`, the `**image.**` entry (line 173).** Replace "the rebuild builds from the Dockerfile the clone holds" with the same facts in the entry's own style: run the named command on the host; it builds from the host's source (link to the README's *Which Dockerfile a build uses*), so when the Dockerfile was changed in the container, push the change first, and when the row still fails after a rebuild, the host checkout or remote branch does not hold the clone's Dockerfile.
- [ ] **`docs/skills.md`, the doctor section.** Line 320: "plus two that print only in some projects" becomes "plus three that print only in some places", and after the `containers` clause add `image`: printed inside a dev container that is not a sandbox, when the clone has `.devcontainer/scripts/image-check.sh`; it compares the Dockerfile the image was built from with the clone's, fails on a difference and names the rebuild command, and is `ok` with `cannot verify` when the image carries no record or VS Code built it. Line 324 (*Reads*): add that inside a dev container it runs the clone's `.devcontainer/scripts/image-check.sh`, which reads `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF` and the clone's `.devcontainer/Dockerfile` (the `image` check). The opening sentence of the section gains "and the container image's Dockerfile".
- [ ] **`changelog.d/271.md`.** Add one bullet, ending `(#271)`: the launcher reads the remote commit with prompts off, so a private remote records `codeo.ref=unknown` instead of waiting.
- [ ] **Commit** the four files, staged by name.

**Proof of done:** `bash tests/run.sh links`, `bash tests/run.sh readme`, `bash tests/run.sh changelog`, `bash tests/run.sh skills-doc` and `bash tests/run.sh skills` exit 0; `grep -n 'the Dockerfile the clone holds' .devcontainer/README.md docs/troubleshooting.md` prints nothing; `grep -c 'image-check.sh' docs/skills.md` prints 1 or more.

### Task 4: The whole suite

- [ ] Run the whole suite and fix only what this round broke.

**Proof of done:** `bash tests/run.sh` exits 0 and prints no `FAIL` line.

## Findings, mapped

| Finding | Task |
|---|---|
| F1 | 3 (README, troubleshooting) |
| F2 | 3 (`docs/skills.md`) |
| F3 | the footprint in `.codeo/271/plan.md` round 2 |
| F4 | 1, 2, and the changelog bullet in 3 |
| F5 | 3 states the limit; no code change |
| F6-F8 | not in this round |

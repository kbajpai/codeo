# Detect a dev container image older than .devcontainer/Dockerfile — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An image built by `codeo-container.sh` records the SHA-256 of the Dockerfile and the commit it was built from. A container started from it, and `/codeo:doctor`, compare that record with the checkout's `.devcontainer/Dockerfile` and report a mismatch with the command that fixes it. An image with no record is reported as unverifiable.

**Architecture:** The launcher (host side, needs only Docker and bash 3.2) hashes the Dockerfile it builds from, labels the image, prints `built from <commit>, Dockerfile <hash>`, and passes the two label values into the container as environment variables at `docker run`. One new managed script inside the container, `image-check.sh`, compares those variables with the checkout's Dockerfile and prints one verdict line. `devcontainer-start.sh` turns the verdict into a TODO; `doctor.sh` turns it into an `image` row. The Dockerfile itself is not touched, so existing projects get the feature from the managed scripts alone.

**Tech Stack:** bash (launcher on 3.2; in-container scripts and tests on the container's bash), `tests/*.test.sh` with the stub `docker` of `tests/cmd-mode.test.sh`, `scripts/containers.sh --stamp` for template revisions.

**Spec:** none separate; the decisions are under *Decision*. Issue: https://github.com/kbajpai/codeo/issues/271. Dossier: `.codeo/271/plan.md` (Q1-Q6, all answered "go with the recommended option").

## Decision

**Context.** `codeo home --rebuild` built an image without `python3` because the build input was not the Dockerfile the engineer was reading, and nothing compared the two afterwards. The check must hold whatever the build source was (`CODEO_CONTEXT`, the local checkout or the remote), so it compares the Dockerfile that went into the image with the one in the clone, not the sources with each other.

| Question | Decision |
|---|---|
| Q1 How does the container learn the record? | **The launcher passes it in.** Labels are readable only from the host, so after the image exists the launcher reads its two labels back and starts the container with `-e CODEO_IMAGE_DOCKERFILE_SHA256=… -e CODEO_IMAGE_REF=…` (empty when the label is absent). Env is fixed at `docker run`, as the image is, so the two cannot drift apart. |
| Q2 VS Code–built images? | **Silent at start, `ok … cannot verify` in doctor** with the reason. The start script tells the route: a launcher sets `CODEO_CMD_MODE`, VS Code never does. |
| Q3 Unrecorded image, launcher-built? | **A TODO at start; `ok … cannot verify` in doctor**, saying a rebuild adds the record. Only a mismatch fails doctor. |
| Q4 Hash of a remote build? | **Fetch with Docker, build from the fetched copy.** `docker build -f- -o type=local,dest=<tmp> <remote context>` with a two-line `FROM scratch` / `COPY . /` Dockerfile on stdin exports the remote `.devcontainer`; the launcher hashes its `Dockerfile` and builds from that directory, so the hash is of exactly what was built. If the export fails, the image is built from the remote as today and carries `codeo.ref` only. |

**Rejected:** (b) `ARG`/`LABEL` in the Dockerfile — a seed file that existing projects never receive, and VS Code cannot compute the hash; (c) the Dockerfile copying itself into the image — the same seed-file edit, and a second mechanism beside the labels the issue asks for; a host `git clone` for remote builds — no record on a host without usable Git; recording no hash for remote builds — leaves the issue's own failure (a stale remote ref) undetected.

**The record.**

| Label / variable | Value |
|---|---|
| `codeo.dockerfile.sha256` / `CODEO_IMAGE_DOCKERFILE_SHA256` | SHA-256 of the Dockerfile with `\r` removed (so CRLF and LF checkouts agree). Absent when the build context was not readable (a failed export, a non-directory `CODEO_CONTEXT`). |
| `codeo.ref` / `CODEO_IMAGE_REF` | The commit the context came from: local checkout `git rev-parse HEAD`, with `-dirty` appended when `.devcontainer/` has uncommitted changes; remote `git ls-remote <url> refs/heads/<ref>`; `unknown` when Git is unusable or the context is in no Git checkout. |

**The verdict** (`image-check.sh` prints one line `<state>: <text>`, exit 0):

| State | When | Start script | Doctor |
|---|---|---|---|
| `match` | image hash equals the checkout's | nothing | `ok image: the Dockerfile matches the image's (<hash12>, built from <ref>)` |
| `mismatch` | both known, different | TODO with the fix | `fail image: <same text>` |
| `unverifiable` | launcher route, no recorded hash | TODO: no record, a rebuild adds it | `ok image: cannot verify, … a rebuild adds the record` |
| `other-route` | no `CODEO_CMD_MODE`, or the sandbox marker is present | nothing | `ok image: cannot verify, this image was not built by codeo-container.sh …` |
| `no-dockerfile` | the clone has no `.devcontainer/Dockerfile` | nothing | no row |

The fix named is `codeo home --rebuild` when the clone folder ends in `-home`, `codeo issue <N> --rebuild` when it ends in `-<digits>`, and both forms otherwise.

```mermaid
sequenceDiagram
    participant H as codeo-container.sh (host)
    participant D as Docker
    participant C as container
    H->>D: remote only: export .devcontainer, hash its Dockerfile
    H->>D: docker build --label codeo.dockerfile.sha256 --label codeo.ref
    H-->>H: print "built from <commit>, Dockerfile <hash>"
    H->>D: docker image inspect (read the two labels)
    H->>D: docker run -e CODEO_IMAGE_DOCKERFILE_SHA256 -e CODEO_IMAGE_REF
    C->>C: image-check.sh hashes .devcontainer/Dockerfile and compares
    C-->>C: devcontainer-start.sh: TODO on mismatch / unverifiable
    C-->>C: doctor.sh: image row
```

**Calls made under the brief (check these):**
- The build line shows the first 12 characters of the commit and of the hash; the label holds all 64.
- With matching hashes the start script prints nothing, and doctor prints its usual `ok` row. The issue's "neither reports anything" is read as "reports no problem"; a doctor that printed no row would be unlike every other check.
- Doctor prints no `image` row outside a container (no `/.dockerenv` or `/run/.containerenv`) and none in a sandbox.
- `devcontainer.json` and the Dockerfile are unchanged; the sbx sandbox builds no image from the Dockerfile and is out of scope.
- A container that exists keeps the record it was created with; a rebuild replaces both. A rebuild of an image another container name shares is not a case: the tag is per container.

## Global Constraints

- No invariants document, no shared environment and no `wiki` module is configured: there is no invariant check, no task carries `Needs lease:`, and `wiki:` in the footprint is `none`. The one shell suite is the proof for every task but the last, run as `bash tests/run.sh <pattern>` (the suite has no single-test filter; a pattern names the test file).
- The launcher stays bash 3.2 clean: `tests/cmd-mode.test.sh`'s portability scan fails on bash 4 and GNU-only constructs. SHA-256 therefore comes from `sha256sum` or, on macOS, `shasum -a 256`; the in-container scripts may use `sha256sum`.
- `codeo-container.sh` exists twice, `.devcontainer/` and `templates/containers/.devcontainer/` (placeholders `@REPO_SLUG@`, `@BASE_BRANCH@`, `@CODENAME@`): every edit goes into both and each gets its `codeo-template: N` raised by one (3→4). `devcontainer-start.sh` (1→2) and the new `image-check.sh` (stamp 1) are copied as they are from `.devcontainer/scripts/`. After the last edit run `bash scripts/containers.sh --stamp`, which rewrites `templates/containers.manifest`.
- Order: Tasks 1-3 build the pieces bottom-up, each provable alone; the manifest and docs follow; the whole suite is Task 7; the one task that needs the engineer's machine is last because a stub cannot prove BuildKit's export (Task 8).
- Other workflows in flight: #201 edits `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/devcontainer.test.sh`, `templates/containers.manifest`, `docs/container-templates.md` and `docs/troubleshooting.md`; #262 edits `templates/containers.manifest`, `.devcontainer/README.md` and `docs/container-templates.md`. The additions here are new blocks, so the clash is the manifest line and the doctor header comment; whoever merges second rebases and re-runs `--stamp` (Q5, Q6).
- Documentation moved: `.devcontainer/README.md` (the image record and the check), `docs/container-templates.md` (the script list, the check), `docs/troubleshooting.md` (the `image` doctor check). `docs/setting-up.md` and `docs/quickstart.md` state nothing this change makes wrong and are not touched.

## File Structure

| File | Change |
|---|---|
| `.devcontainer/scripts/image-check.sh` | new managed script: the verdict line |
| `tests/image-check.test.sh` | new: every state of the verdict table |
| `.devcontainer/codeo-container.sh` and its template | hash, labels, ref, remote export, build line, env at `docker run`; header and `--help` text |
| `tests/cmd-mode.test.sh` | stub answers `image inspect` labels and the `-o` export; new cases |
| `.devcontainer/scripts/devcontainer-start.sh` | step 3a'' calls `image-check.sh` |
| `tests/devcontainer.test.sh` | start-script cases for mismatch, unverifiable, match, other route |
| `scripts/doctor.sh` | the `image` check and its line in the header comment |
| `tests/doctor.test.sh` | doctor cases |
| `templates/containers.manifest` | restamped |
| `.devcontainer/README.md`, `docs/container-templates.md`, `docs/troubleshooting.md` | documentation |
| `changelog.d/271.md` | fragment, in the shape of `changelog.d/259.md` |

### Task 1: `image-check.sh` and its test

**Files:** create `.devcontainer/scripts/image-check.sh`, `tests/image-check.test.sh`.

- [ ] **Step 1: write the failing test.** `tests/image-check.test.sh`, in the style of `tests/folder-check.test.sh` (cases listed in a final `cases=( … )` array, `fail`, scratch directory). Each case builds a scratch clone `…/codeo-home/.devcontainer/Dockerfile` and runs the script with `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF`, `CODEO_CMD_MODE`, `CODEO_SANDBOX_MARK` and the clone as argument. Cases: `match` (prints `match: …`); `match_ignores_line_endings` (image hash of the LF file, checkout file CRLF); `mismatch_names_both_hashes_and_the_home_fix` (folder `codeo-home` → `codeo home --rebuild`); `mismatch_in_an_issue_folder_names_the_issue_form` (`codeo-42` → `codeo issue 42 --rebuild`); `mismatch_in_another_folder_names_both`; `unrecorded_image_in_cmd_mode_is_unverifiable_and_says_a_rebuild_adds_it`; `no_cmd_mode_is_other_route`; `sandbox_marker_is_other_route`; `no_dockerfile_prints_no_dockerfile`; `always_exits_zero`.
- [ ] **Step 2: see it fail.** Run the proof below. Expected: `FAIL` for every case, `image-check.sh` missing.
- [ ] **Step 3: write the script.** `# codeo-template: 1`, header in the style of `folder-check.sh`. `image-check.sh [dir]` (default `.`): find the clone's top level, hash `.devcontainer/Dockerfile` as `tr -d '\r' < file | sha256sum`, choose the state per the verdict table, print one `<state>: <text>` line, exit 0. The mismatch text is `the image was built from a different Dockerfile than this clone's (image <12>, built from <ref>; clone <12>): rebuild it with <fix>`. The unverifiable text is `the image records no Dockerfile hash, so it cannot be checked against this clone's Dockerfile: a rebuild adds the record (<fix>)`.
- [ ] **Step 4: see it pass.**

**Proof of done:** `bash tests/run.sh image-check` exits 0 and prints `all cases passed` for `image-check.test.sh`.

### Task 2: The launcher records what it built from

**Files:** modify `.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-container.sh`, `tests/cmd-mode.test.sh`.

- [ ] **Step 1: extend the stub and write the failing cases** in `tests/cmd-mode.test.sh`. The stub `docker` learns `image inspect --format …` (prints `STUB_LABEL_SHA` or `STUB_LABEL_REF`, whichever label the format names, empty when unset) and `build … -o type=local,dest=<dir>` (copies `$d/remote-dockerfile` to `<dir>/Dockerfile`, or exits 1 when `STUB_EXPORT_RC` is set). Cases: `build_labels_the_image_with_the_dockerfile_hash_and_ref` (local checkout; `--label codeo.dockerfile.sha256=<64 hex>` and `--label codeo.ref=<commit>` in the `docker build` call); `build_prints_built_from_commit_and_hash` (stderr holds `built from <12 chars>, Dockerfile <12 chars>`); `dirty_checkout_appends_dirty`; `crlf_dockerfile_hashes_like_lf`; `remote_build_exports_then_builds_from_the_export` (the build context in the final `docker build` is the temporary directory, not the URL; the label is the hash of the exported file); `failed_export_builds_from_the_remote_with_the_ref_label_only` (no hash label; the line says `Dockerfile unknown`); `codeo_context_directory_outside_git_records_ref_unknown`; `docker_run_passes_the_labels_as_env` (`-e CODEO_IMAGE_DOCKERFILE_SHA256=<hash>` and `-e CODEO_IMAGE_REF=<ref>`, read back with `docker image inspect`, also when the image already existed and nothing was built); `docker_run_passes_empty_env_for_an_unlabelled_image`.
- [ ] **Step 2: see them fail.** Run the proof. Expected: the new cases fail, the old ones pass.
- [ ] **Step 3: implement** in both copies. `sha256_of <file>` (`tr -d '\r' < file`, then `sha256sum`, else `shasum -a 256`; first field). `fetch_remote_context <remote>` sets `build_context` to a `mktemp -d` directory holding the export, removed on exit, and on failure leaves it as the remote with a one-line note. `record_of <context> <ref>` sets `label_sha` and `label_ref` as described under *The record*. `ensure_container` passes `--label`s to `docker build` only when set, prints `codeo-container: built from <ref12>, Dockerfile <sha12|unknown>` on stderr after the build, and, before `docker run`, reads the two labels with `docker image inspect --format '{{index .Config.Labels "…"}}'` and adds the two `-e` flags. Raise `codeo-template` to 4 in each copy. Add one sentence about the record to the script's header and to `--help`.
- [ ] **Step 4: see them pass.**

**Proof of done:** `bash tests/run.sh cmd-mode` exits 0, including the portability scan, and prints `all cases passed` for `cmd-mode.test.sh`. Also `bash scripts/containers.sh --check` reports `containers: ok` for the two scripts once Task 5 has restamped (until then it reports the stamp difference only).

### Task 3: The start script reports the verdict

**Files:** modify `.devcontainer/scripts/devcontainer-start.sh`, `tests/devcontainer.test.sh`.

- [ ] **Step 1: write the failing cases** next to the existing folder-check ones (`devcontainer.test.sh` copies `folder-check.sh` into its scratch clone; copy `image-check.sh` the same way). Cases: `start_reports_a_dockerfile_mismatch_as_a_todo_with_the_fix`; `start_reports_an_unrecorded_image_in_cmd_mode`; `start_says_nothing_when_the_hashes_match` (the output ends `devcontainer-start: ready`); `start_says_nothing_outside_cmd_mode` (the VS Code route); `start_says_nothing_in_a_sandbox`; `start_reports_a_failing_image_check_as_one_todo` (stub `image-check.sh` exits 1, the TODO carries its output, the script still exits 0).
- [ ] **Step 2: see them fail.**
- [ ] **Step 3: implement.** After step 3a' add the call, captured and not read through `< <(…)` (as the folder check is): `match`, `other-route` and `no-dockerfile` print nothing, `mismatch` and `unverifiable` become `add_todo` with the text after the state, a non-zero exit is one TODO. Update the header comment; raise `codeo-template` to 2.
- [ ] **Step 4: see them pass.**

**Proof of done:** `bash tests/run.sh devcontainer` exits 0 and prints `all cases passed` for `devcontainer.test.sh`.

### Task 4: `/codeo:doctor` reports the verdict

**Files:** modify `scripts/doctor.sh`, `tests/doctor.test.sh`.

- [ ] **Step 1: write the failing cases.** `doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix`, `doctor_image_is_ok_when_the_hashes_match`, `doctor_image_unrecorded_is_ok_and_says_a_rebuild_adds_it`, `doctor_image_other_route_is_ok_and_says_why`, `doctor_prints_no_image_row_outside_a_container`, `doctor_prints_no_image_row_without_the_script`. Each runs in a scratch project with the script copied to `.devcontainer/scripts/`, the env set, and `CODEO_DOCKERENV` / `CODEO_CONTAINERENV` pointed at an existing or absent file to stand in for a container.
- [ ] **Step 2: see them fail.**
- [ ] **Step 3: implement** after the `containers` block: run `$CODEO_PROJECT_ROOT/.devcontainer/scripts/image-check.sh "$CODEO_PROJECT_ROOT"` only inside a container and outside a sandbox, map `mismatch` → `report fail image`, `match`, `unverifiable` and `other-route` → `report ok image`, anything else → no row. The `fail` text is the script's own, so doctor and the start script give the same fix. Add `image` to the header comment's list of checks.
- [ ] **Step 4: see them pass.**

**Proof of done:** `bash tests/run.sh doctor` exits 0 and prints `all cases passed` for `doctor.test.sh`.

### Task 5: Restamp the manifest

**Files:** modify `templates/containers.manifest`.

- [ ] **Step 1:** run `bash scripts/containers.sh --stamp`. Expected: the manifest gains `.devcontainer/scripts/image-check.sh` at revision 1 and shows `codeo-container.sh` at 4 and `devcontainer-start.sh` at 2.
- [ ] **Step 2:** run `bash scripts/containers.sh --check` in this checkout.

**Proof of done:** `bash tests/run.sh template-manifest` and `bash tests/run.sh containers` exit 0; `bash scripts/containers.sh --check` exits 0.

### Task 6: Documentation

**Files:** modify `.devcontainer/README.md`, `docs/container-templates.md`, `docs/troubleshooting.md`; create `changelog.d/271.md`.

- [ ] **`.devcontainer/README.md`** — in the section on building the image, a subsection *What the image records*: the two labels, the build line, the environment variables the container gets, the check at start and in doctor, what the engineer does on each verdict, and that a container VS Code built carries no record. Carry the sequence diagram above as Mermaid.
- [ ] **`docs/container-templates.md`** — add `image-check.sh` to the script list at line 56; one paragraph on the check: the verdict table, and that the Dockerfile is the project's own, so the check is how a project learns its image is behind it.
- [ ] **`docs/troubleshooting.md`** — a new entry `**image.**` in *Checks from /codeo:doctor*, after `containers`: the three outcomes and the fix for each; the group's `(15 entries)` becomes 16 and its contents list gains the entry.
- [ ] **`changelog.d/271.md`** — in the shape of `changelog.d/259.md` (`Config schema: none`, `Shared state: none`, `Safe to bump mid-workflow: yes, with steps: run containers.sh --force …`, then one bullet per behaviour, each ending `(#271)`).

**Proof of done:** `bash tests/run.sh links`, `bash tests/run.sh changelog` and `bash tests/run.sh readme` exit 0 (links resolve, the fragment parses, the README test holds).

### Task 7: The whole suite

- [ ] Run the whole suite and fix only what this change broke.

**Proof of done:** `bash tests/run.sh` exits 0 and prints no `FAIL` line.

### Task 8: Run it for real

Runs on: the engineer's host

A stub `docker` cannot show that BuildKit's `-o type=local` export of a remote context works, or that the labels land on a real image. This is the one proof only the engineer's machine gives.

- [ ] **Step 1:** run `codeo home --rebuild`. Expected on its output: a line `codeo-container: building … from … (…)`, then `codeo-container: built from <12 hex>, Dockerfile <12 hex>`.
- [ ] **Step 2:** run `docker image inspect codeo-dev:codeo-home` and read `Config.Labels`: `codeo.dockerfile.sha256` (64 hex) and `codeo.ref` are present.
- [ ] **Step 3:** in the new container, run `/codeo:doctor`; the `image` row is ✅ with `matches`. Edit `.devcontainer/Dockerfile` by one comment line and run it again; the row is ❌ and names `codeo home --rebuild`.

**Proof of done:** the three expected results above, reported back by the engineer; `git checkout .devcontainer/Dockerfile` undoes the edit.

## Acceptance criteria, mapped

| Criterion | Task |
|---|---|
| Image carries `codeo.dockerfile.sha256` and `codeo.ref` | 2 (labels), 8 |
| Build prints `built from <commit>, Dockerfile <hash>` | 2, 8 |
| `devcontainer-start.sh` TODO on a different hash, naming the fix | 1, 3 |
| `/codeo:doctor` fails on the same mismatch with the same fix | 1, 4 |
| Matching hashes: no report | 1, 3, 4 |
| An unlabelled image is unverifiable and says a rebuild adds the record | 1, 3, 4 |
| A Dockerfile edited after the build is a mismatch, whatever the source | 1 (the comparison is with the clone's file), 8 |

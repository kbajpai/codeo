# Fix the open findings of the local build context and the image drift check — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `home` builds from the local checkout only on the base branch, and the remaining findings of #273's and #271's QC are closed: `CDPATH`, the reason text, the export-directory trap, `.dockerignore`, `core.sshCommand`, the worktree and sandbox-default fix text, the deferred minors, and the pages that describe all of it (#292).

**Architecture:** Three scripts carry the behaviour. `codeo-container.sh` (`choose_context`, `record_of`, `remote_ref`) decides where an image is built from and what it records; `image-check.sh` prints the state and the rebuild command; `devcontainer-start.sh` turns that line into a TODO. Each change is test first in the script's own test file, with the stub `docker` and `git` those files already use. The pages and the help text follow in their own tasks.

**Tech Stack:** bash 3.2-compatible scripts, the repository's `tests/*.test.sh` pattern, `mandoc` in codeo's own dev container image.

**Spec:** none; the issue (`.codeo/292/issue.md`) and the answers to Q1-Q3 in `.codeo/292/plan.md` are the design.

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Q1 `home` off the base branch (#273 F1) | **The remote base branch, with the reason.** The local checkout counts only when it is on the branch being built: the base branch for `home`, the issue's branch for `issue`. Otherwise the build is `<repo URL>#<ref>:.devcontainer` and the line says which branch the checkout is on. `CODEO_CONTEXT` still wins, so a feature-branch Dockerfile can be tried on purpose. | Refuse (fails `codeo home` in any clone on a feature branch) · keep local and name the branch (the pull request's Dockerfile is still built). |
| Q2 no export, no hash (#271 F5) | **Document the limit.** | A second fetch with git: the hash would be of a second read, not of what was built. |
| Q3 man page rendered once | **`mandoc` in codeo's own dev container image**, and the render case uses it. | A host task · leaving it out. |

```mermaid
flowchart TD
    A[build the image] --> B{CODEO_CONTEXT set?}
    B -- yes --> C[build from CODEO_CONTEXT]
    B -- no --> D{CODEO_REPO_URL set?}
    D -- yes --> R[build from the remote]
    D -- no --> E{Dockerfile in the local checkout's .devcontainer?}
    E -- no --> R
    E -- yes --> G{git usable?}
    G -- no --> R
    G -- yes --> F{checkout on the branch being built? base branch for home, the issue's branch for issue}
    F -- no --> R
    F -- yes --> L[build from the local checkout]
```

## Global Constraints

- **Templates.** `codeo-container.sh`, `codeo` and `codeo.1` are edited in `templates/containers/.devcontainer/`, never in `.devcontainer/`. `image-check.sh` and `devcontainer-start.sh` are edited in `.devcontainer/scripts/` (that directory is their source). After editing any of them, in this order: `bash tools/man-embed.sh` (only when `codeo.1` changed), `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. Commit the template, the refreshed copy and `templates/containers.manifest` together. The tests read the copies in `.devcontainer/`, so a test run before `--force` tests the old code.
- **bash 3.2.** No array literal (`a=(…)`), no `${var,,}`, no `mapfile` in the three launcher scripts; the suite checks it.
- **Tests** run under `set -euo pipefail`; no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`). A new case that runs real `git` on a scratch repository sets `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM` and `XDG_CONFIG_HOME`.
- **Reason strings** (exact, after this plan): `CODEO_CONTEXT` · `the local checkout` · `the remote: CODEO_REPO_URL is set` · `the remote: no local checkout` · `the remote branch <ref>: the local checkout is on <branch>` (`<branch>` is `(no branch)` on a detached HEAD or outside a work tree) · `the remote branch <ref>: git is not usable, so the local checkout's branch is unknown`.
- **Fix text** (exact): `codeo home --rebuild` · `codeo issue <N> --container --rebuild` · `codeo home --rebuild, or codeo issue <N> --container --rebuild in an issue container`.
- **Released changelog.** `changelog.d/273.md` was assembled into `CHANGELOG.md` at v1.1.0. `CHANGELOG.md` is edited only by `tools/changelog.sh assemble`, so its #273 line stays; `changelog.d/292.md` states the conditions (Task 7).
- **`mandoc` goes into codeo's own section of `.devcontainer/Dockerfile` only**, not the template Dockerfile (`tests/containers.test.sh:108` fails a tool of codeo's that leaks into the base image) and not `.codeo/config.json`'s `tools` (that would list a TODO in every container already running). This workflow's container is not rebuilt, so the render case still prints `skip` here; `/codeo:qc` grades the Dockerfile line and the test's logic, and the first render happens in the next container built from the merged image.
- **Out of scope**, as the issue says: a rebuild from a source behind the clone (F10), and the real BuildKit export on a host.
- **Documentation.** The pages that move are `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md` and `docs/troubleshooting.md` (Task 7), `codeo`'s help text and `codeo.1` (Task 6), and `changelog.d/292.md`. `docs/quickstart.md` and `docs/skills.md` stay true. No wiki module is configured. Page prose has no issue numbers and no "now" or "no longer".
- No invariants document is configured. No shared environment is configured, so no task carries a lease marker. No task runs on the engineer's host.
- Footprint `exclusive:` is `none`: no file is under `skills/**` or matches `tests/*-skill.test.sh`.

## Review Focus

- A clone on the base branch with uncommitted Dockerfile edits still builds locally and is labelled `-dirty` (the existing `dirty_checkout_appends_dirty` must keep passing unchanged). Task 1.
- A script run by hand beside a Dockerfile in a directory that is no git work tree builds from the remote with `the local checkout is on (no branch)`, not an error. Pinned by Task 1.
- `CODEO_CONTEXT` set while the checkout is on a pull request's branch still builds from `CODEO_CONTEXT`: the deliberate way to try a branch's Dockerfile. Pinned by Task 1.
- An interrupt that arrives after the export and during the final build removes the directory and exits 130 (INT) or 143 (TERM), and a failed final build keeps docker's exit status. Pinned by Task 2.
- `image-check.sh` run in a clone whose git directory cannot be read (git missing, or a bare folder) still prints one line and exits 0, falling back to the folder's own name. Pinned by Task 3.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-container.sh` (+ copy `.devcontainer/codeo-container.sh`) | `choose_context`, `record_of`, `remote_ref`, the export trap, header comment and help text |
| `.devcontainer/scripts/image-check.sh` | fix text, worktree folder, shorter `unverifiable` and `other-route` texts |
| `.devcontainer/scripts/devcontainer-start.sh` | the image TODO written once; the `unverifiable` TODO's lead-in |
| `templates/containers/.devcontainer/codeo`, `codeo.1` (+ copies) | help text and man page: the branch condition for `home` |
| `templates/containers.manifest` | restamped |
| `.devcontainer/Dockerfile` | `mandoc` |
| `examples/csharp-angular/scripts/host-run.sh` | unsets `CODEO_CHECKOUT` |
| `tests/cmd-mode.test.sh`, `tests/image-check.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `tests/codeo-command.test.sh`, `tests/example.test.sh`, `tests/manpage.test.sh`, `tests/codeo-help.test.sh` (only if a pinned help line moves) | cases below |
| `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `changelog.d/292.md` | Task 7 |

---

### Task 1: `home` builds locally only on the base branch; `CDPATH`; the reason text

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh` (`choose_context`, lines 385-427; its call at line 598; header comment lines 15-21; help text lines 95-102)
- Test: `tests/cmd-mode.test.sh`

**Interfaces:**
- Produces: `choose_context <ref> <image>` (the `fresh_only` argument is dropped: both commands follow one rule). Sets `build_context`, prints `codeo-container: building <image> from <build_context> (<why>)` on stderr, `<why>` one of the six reason strings in Global Constraints.

- [ ] **Step 1: Write the failing tests** in `tests/cmd-mode.test.sh`, after `issue_builds_locally_only_on_the_checkouts_branch`, and add each name to `cases`. Give `cm_local_clone` an optional second argument, the directory (default `$cm_dir/checkout`).
  - `home_off_the_base_branch_builds_from_the_remote`: `cm_with_git`, `cm_local_clone pr-branch`, `CM_CHECKOUT="$cm_dir/checkout" cm_run home` → rc 0; stderr contains `from $url#main:.devcontainer (the remote branch main: the local checkout is on pr-branch)`; no `build -t` call names `$cm_dir/checkout`. Then the same clone with `CM_CONTEXT="$cm_dir/checkout/.devcontainer"` → the `build -t` call ends in `$cm_dir/checkout/.devcontainer` and stderr has `(CODEO_CONTEXT)`.
  - `a_detached_head_reads_no_branch`: `cm_git_repo "$cm_dir/checkout" 'FROM scratch\n'`, `git -C … checkout -q --detach`, `home` → stderr contains `(the remote branch main: the local checkout is on (no branch))`.
  - `unusable_git_gives_a_readable_reason`: `cm_local_clone main` and no `cm_with_git`, `home` → stderr contains `(the remote branch main: git is not usable, so the local checkout's branch is unknown)` and does not contain `is on git is not usable`. Repeat with `cm_run issue 1 feat/1` and `the remote branch feat/1:`.
  - `a_checkout_path_with_a_space_builds_locally`: `cm_with_git`, `cm_local_clone main "$cm_dir/my clone"`, `CM_CHECKOUT="$cm_dir/my clone" cm_run home` → the `build -t` line ends in `$cm_dir/my clone/.devcontainer`; stderr has `(the local checkout)`.
  - `an_exported_cdpath_does_not_hide_a_relative_checkout`: `cm_with_git`, `cm_local_clone main`, then in a subshell `cd "$cm_dir"`, `export CDPATH="$cm_dir"`, `CM_CHECKOUT=checkout cm_run home`; read `$cm_dir/err` afterwards → contains `(the local checkout)`, not `no local checkout`.
  - Change two existing cases so they still mean what their names say: `home_builds_from_the_dockerfile_beside_the_script` adds `cm_with_git` and `git -C "$cm_dir" init -q -b main` (the script's directory `s/` is then in a work tree on `main`); `codeo_checkout_names_the_clone` uses `cm_with_git` and `cm_local_clone main`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh cmd-mode`. Expected: FAIL for `home_off_the_base_branch_builds_from_the_remote` (builds locally), `a_detached_head_reads_no_branch`, `unusable_git_gives_a_readable_reason` and `an_exported_cdpath_does_not_hide_a_relative_checkout` (`no local checkout`); the space case and the two changed cases pass already.
- [ ] **Step 3: Implement in the template.** `dir=$(CDPATH= cd -- "$dir" 2>/dev/null && pwd) || dir=''`. After the Dockerfile test, one branch for both commands: git not usable → the remote with the git reason; else `branch` from `git -C "$root" branch --show-current`, empty → `(no branch)`; equal to `$ref` → local, `the local checkout`; else the remote, `the remote branch $ref: the local checkout is on $branch`. Drop `fresh_only` from the function and from the call. Rewrite the function's comment, the header comment and the help text's `CODEO_CHECKOUT` entry to: "it counts when it holds a Dockerfile and is on the branch being built: the base branch for home, the issue's branch for issue; codeo sets it to the clone it was started in, or unsets it".
- [ ] **Step 4: Stamp and refresh**, as Global Constraints says (`--stamp`, `--force`).
- [ ] **Step 5: Run to see them pass.** Run: `bash tests/run.sh cmd-mode`. Expected: `all cases passed`, exit 0.
- [ ] **Step 6: Commit** the template, the copy, the manifest and the test with `fix: home builds from the local checkout only on the base branch (#292)`.

### Task 2: The export directory, a `.dockerignore` without a Dockerfile, and `core.sshCommand`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh` (`remote_ref` lines 456-461, `record_of` 467-490, `ensure_container` 564 and 605-606, top level after `created_now=0`)
- Test: `tests/cmd-mode.test.sh`

**Interfaces:**
- Produces: a global `export_dir` (empty when there is none; no longer a local of `ensure_container`) and `cleanup_export` (no arguments; removes `$export_dir` when set and empties it). Traps, set once at top level: `EXIT` → `cleanup_export`; `INT` → `cleanup_export; exit 130`; `TERM` → `cleanup_export; exit 143`.

- [ ] **Step 1: Extend the stubs** in `tests/cmd-mode.test.sh`. The stub `docker`: in the export branch, when `$d/remote-dockerfile` is absent write the default `FROM scratch` + newline to `$dest/Dockerfile`, unless `STUB_EXPORT_NO_DOCKERFILE` is set (then write none); in the final-build branch, before `: >"$d/image"`: `STUB_BUILD_KILL` set → `kill -s "$STUB_BUILD_KILL" "$PPID"` then `exit 1`; `STUB_BUILD_RC` set → `exit "$STUB_BUILD_RC"`. `l_build` becomes the line with `--label codeo.dockerfile.sha256=<hash of the default> --label codeo.ref=unknown TMPDIR`, and every case that spelled `--label codeo.ref=unknown TMPDIR` out uses the same expectation. `cm_stub_ls_remote`'s git answers `config --get core.sshCommand` with `$STUB_SSH_CONFIG` (exit 1 when unset). `cm_run` unsets `GIT_SSH` and passes `${CM_GIT_SSH:+GIT_SSH="$CM_GIT_SSH"}`.
- [ ] **Step 2: Write the failing tests**, added to `cases`:
  - `an_interrupted_build_leaves_no_export_directory`: for `TERM` (rc 143) and `INT` (rc 130): `STUB_BUILD_KILL=<sig> cm_run home` → that rc, `$cm_dir/tmp` empty, no `run ` line in the calls.
  - `a_failed_final_build_keeps_its_status_and_cleans_up`: `STUB_BUILD_RC=7 cm_run home` → rc 7, `$cm_dir/tmp` empty, no `run ` line.
  - `an_export_without_a_dockerfile_builds_from_the_remote`: `STUB_EXPORT_NO_DOCKERFILE=1 cm_run home` → rc 0; the `build -t` line is `build -t codeo-dev:codeo-tester-home --label codeo.ref=unknown $url#main:.devcontainer`; stderr contains `codeo-container: note: the fetched $url#main:.devcontainer holds no Dockerfile (a .dockerignore may exclude it); building from the remote, the image will carry no Dockerfile hash`; `$cm_dir/tmp` empty.
  - `remote_ref_uses_core_sshcommand`: `cm_stub_ls_remote`, `STUB_SSH_CONFIG='ssh -i /c' CM_REPO=https://example.com/r.git cm_run home` → `git-env` is `0|ssh -i /c -oBatchMode=yes`. With `CM_SSH='ssh -i /k'` as well → `0|ssh -i /k -oBatchMode=yes` (the environment wins, as in git).
  - `remote_ref_leaves_git_ssh_alone`: `CM_GIT_SSH=/opt/myssh`, no `CM_SSH`, no `STUB_SSH_CONFIG` → `git-env` is `0|unset`, and the ref label is still the stub's commit.
- [ ] **Step 3: Run to see them fail.** Run: `bash tests/run.sh cmd-mode`. Expected: FAIL for the interrupted build (directory left behind), the export without a Dockerfile (builds from `TMPDIR`), `remote_ref_uses_core_sshcommand` (`0|ssh -oBatchMode=yes`) and `remote_ref_leaves_git_ssh_alone`; `a_failed_final_build_keeps_its_status_and_cleans_up` passes already (it is the missing test of #271's deferred minors).
- [ ] **Step 4: Implement in the template.** The global, `cleanup_export` and the three traps; `ensure_container`'s `rm -rf "$export_dir"` becomes `cleanup_export`. In `record_of`, after a successful export with no `$export_dir/Dockerfile`: `cleanup_export`, leave `build_context` the remote, print the note above, return 0. In `remote_ref`: the ssh command is `$GIT_SSH_COMMAND`, else `git config --get core.sshCommand`, else, when `GIT_SSH` is set, none (run `ls-remote` with `GIT_TERMINAL_PROMPT=0` only), else `ssh`; when there is one, `GIT_SSH_COMMAND="<it> -oBatchMode=yes"`. Update the function comments.
- [ ] **Step 5: Stamp and refresh**, then run: `bash tests/run.sh cmd-mode`. Expected: `all cases passed`, exit 0.
- [ ] **Step 6: Commit** with `fix: remove the export directory on an interrupt, survive a .dockerignore, keep core.sshCommand (#292)`.

### Task 3: The image check's fix text, a worktree, and the deferred minors

**Files:**
- Modify: `.devcontainer/scripts/image-check.sh`, `.devcontainer/scripts/devcontainer-start.sh` (lines 281-292)
- Test: `tests/image-check.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `tests/codeo-command.test.sh`

**Interfaces:**
- Produces, from `image-check.sh`: `other-route: this image was not built by codeo-container.sh` · `unverifiable: the image records no Dockerfile hash: a rebuild adds the record (<fix>)` · `mismatch: …: rebuild it with <fix>`, `<fix>` as in Global Constraints. `scripts/doctor.sh` is not edited: its rows become `ok image: cannot verify, this image was not built by codeo-container.sh` and `ok image: cannot verify, the image records no Dockerfile hash: a rebuild adds the record (<fix>)`.
- Produces, from `devcontainer-start.sh`: for `unverifiable` the TODO `the image cannot be checked against this clone's Dockerfile: <text>`; for `mismatch` the text as it is.

- [ ] **Step 1: Write the failing tests.**
  - `tests/image-check.test.sh`: `mismatch_in_an_issue_folder_names_the_issue_form` expects `rebuild it with codeo issue 42 --container --rebuild`; `mismatch_in_another_folder_names_both` expects the third fix text; the unverifiable case expects exactly `unverifiable: the image records no Dockerfile hash: a rebuild adds the record (codeo home --rebuild)`; `no_cmd_mode_is_other_route` expects exactly `other-route: this image was not built by codeo-container.sh`. New `a_worktree_names_the_containers_own_command`: a real git repository in `…/codeo-42` with `.devcontainer/Dockerfile` committed (the three git variables set, identity on the command line), `git worktree add -q ../side`, run the script on `…/side` with a mismatching hash → `rebuild it with codeo issue 42 --container --rebuild`. New `a_folder_git_cannot_read_falls_back_to_its_own_name`: `ic_setup codeo-7` (no repository) with `PATH` holding no git → one line, exit 0, `codeo issue 7 --container --rebuild`.
  - `tests/devcontainer.test.sh`: the unrecorded-image case (line 1162) also asserts one TODO containing `the image cannot be checked against this clone's Dockerfile: the image records no Dockerfile hash`; `start_says_nothing_outside_cmd_mode` also asserts `ds_todos "Dockerfile"` is 0, as the sandbox case does.
  - `tests/doctor.test.sh`: the mismatch case asserts the whole fix (`rebuild it with codeo home --rebuild$`, or the form its project folder gives) and both 12-character hashes; the match case asserts the hash and `built from`; the two `cannot verify` cases assert the whole rows above, anchored with `$`.
  - `tests/codeo-command.test.sh`, new `t_the_image_check_fix_text_is_accepted_with_a_sandbox_default`: with the saved default `sandbox` (set as the case at line 324 sets it), `cm_run issue 5 --container --rebuild` → exit 0 and `codeo-container.sh` is the script run, with `--rebuild`. It passes already; it pins the criterion.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh image-check`, `bash tests/run.sh devcontainer`, `bash tests/run.sh doctor`. Expected: FAIL in each for the new texts and the worktree case (it names both commands).
- [ ] **Step 3: Implement.** `image-check.sh`: the folder is the basename of the main work tree, read with `git -C "$dir" rev-parse --path-format=absolute --git-common-dir` when that succeeds and ends in `/.git`, else the basename of `$top` as today; the three texts; the header comment's states and the rebuild-command paragraph. `devcontainer-start.sh`: the `the image check failed: … — fix it and re-run this script` text is built in one place and added once, for a failed run and for an unknown first word alike; the `unverifiable` arm adds the lead-in.
- [ ] **Step 4: Stamp** (`bash scripts/containers.sh --stamp`, then `--force`), then run: `bash tests/run.sh image-check`, `bash tests/run.sh devcontainer`, `bash tests/run.sh doctor`, `bash tests/run.sh codeo-command`. Expected: each ends `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: the image check names a rebuild command that works from a worktree and with a sandbox default (#292)`.

### Task 4: `host-run.sh` ignores `CODEO_CHECKOUT`

**Files:**
- Modify: `examples/csharp-angular/scripts/host-run.sh` (comment line 28, the loop at line 65)
- Test: `tests/example.test.sh` (`host_run_ignores_codeo_overrides`)

- [ ] **Step 1: Write the failing test.** In `host_run_ignores_codeo_overrides`, add `CODEO_CHECKOUT` to each `unset` list, add a run with only `CODEO_CHECKOUT=/c` exported → the output has the line `host-run: note: ignoring CODEO_CHECKOUT`, and `docker-env` has no `CODEO_CHECKOUT=`; extend the existing `docker-env` pattern with `CHECKOUT`.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh example`. Expected: FAIL, no `ignoring CODEO_CHECKOUT` line.
- [ ] **Step 3: Implement.** Add `CODEO_CHECKOUT` to the loop's list, after `CODEO_CONTEXT`, and to the comment's list.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh example`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: the example's host-run.sh ignores CODEO_CHECKOUT (#292)`.

### Task 5: Render the man page with `mandoc`

**Files:**
- Modify: `.devcontainer/Dockerfile` (codeo's own tools, lines 39-44)
- Test: `tests/manpage.test.sh`

- [ ] **Step 1: Write the failing test** `case_the_dev_image_has_a_renderer` in `tests/manpage.test.sh`: `.devcontainer/Dockerfile` has `mandoc` as a whole word on an `apt-get install` continuation line; `templates/containers/.devcontainer/Dockerfile` does not contain `mandoc`. Rewrite `case_renders_when_a_renderer_exists`: with `mandoc` on `PATH`, run `mandoc -T utf8 -W warning "$page"` with stdout discarded and fail on a non-zero exit or any stderr; else with `man` and `nroff` on `PATH`, the present `man -l` check; else `skip: no man renderer`. (`man` alone is not enough: Ubuntu's minimised image ships a `man` that only prints a notice.)
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh manpage`. Expected: FAIL `case_the_dev_image_has_a_renderer`; the render case prints `skip: no man renderer`.
- [ ] **Step 3: Implement.** Add `mandoc` to the `apt-get install` list beside `shellcheck` and `python3`, and extend the comment above it: "mandoc renders codeo.1 in tests/manpage.test.sh".
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh manpage` and `bash tests/run.sh containers`. Expected: both end `all cases passed`; the render case still prints `skip: no man renderer` in this container (Global Constraints).
- [ ] **Step 5: Commit** with `test: render the man page with mandoc in the dev container (#292)`.

### Task 6: `codeo`'s help text and the man page

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (the five `CODEO_CONTEXT` help entries, at lines 165-168, 233-235, 338-340, 381 and 533 of the rendered copy), `templates/containers/.devcontainer/codeo.1` (ENVIRONMENT, line 189 of the rendered copy)
- Test: `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, `tests/man-embed.test.sh`

- [ ] **Step 1: Write the failing test.** In `tests/manpage.test.sh`, a case asserting the page's ENVIRONMENT section (read with the file's `section` helper) contains `on the base branch for` and `on the issue's branch for`.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh manpage`. Expected: FAIL for the new case.
- [ ] **Step 3: Write the text.** Each help entry's parenthesis `(for issue, on the issue's branch)` becomes `(on the base branch for home, on the issue's branch for issue)`. The man page sentence becomes: "…then the local checkout, when **codeo** runs in a clone of this repository that has **.devcontainer/Dockerfile** and is on the branch being built (the base branch for **codeo home**, the issue's branch for **codeo issue**), and **CODEO_REPO_URL** is not set; then the remote."
- [ ] **Step 4: Embed, stamp and refresh** (`bash tools/man-embed.sh`, `--stamp`, `--force`), then run: `bash tests/run.sh manpage`, `bash tests/run.sh man-embed`, `bash tests/run.sh codeo-help`. Expected: each ends `all cases passed`. A help line a test pins is updated in that test in this task.
- [ ] **Step 5: Commit** with `docs: codeo's help and man page give the branch condition for home (#292)`.

### Task 7: The pages and the changelog entry

**Files:**
- Modify: `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`
- Create: `changelog.d/292.md`

- [ ] **Step 1: `.devcontainer/README.md`.** What each place must say afterwards:
  - The `CODEO_CHECKOUT` row (line 111): the root of the local clone whose `.devcontainer` the image is built from; else the clone the script sits in. `codeo` always sets it (to the clone it was started in, when that clone qualifies) or unsets it, so a value exported by hand counts only when the script is run directly.
  - *Which Dockerfile a build uses*: item 2 requires the checkout to be on the branch being built, the base branch for `home` and the issue's branch for `issue`, and git to be usable. The paragraph after the list drops "`home` builds locally whatever branch the clone is on": on another branch, on a detached HEAD or without usable git, both commands build that branch from the remote and say why; to build a Dockerfile from another branch on purpose, set `CODEO_CONTEXT`. The flowchart is replaced by the one in this plan's Decisions. The example line uses `/home/me/src/codeo/.devcontainer`. The list of reasons is the six strings in Global Constraints.
  - *What the image records*: the `codeo.ref` row says the ssh command is `GIT_SSH_COMMAND`, else `core.sshCommand`, else `ssh`, run with prompts off, and that with only `GIT_SSH` set the script cannot turn ssh's prompts off. The fetch paragraph adds the second note (`the fetched <remote> holds no Dockerfile …`) for a `.dockerignore` that excludes the Dockerfile, and one sentence on the limit: an engine that cannot export a build context (the legacy builder, no `-o type=local`) gives every remote build no hash, so the check reads `unverifiable` there and cannot report a mismatch; a build from a local checkout or `CODEO_CONTEXT` records the hash. A temporary directory is removed when the build ends, fails or is interrupted.
  - The state table: `mismatch` names `codeo issue <N> --container --rebuild` and says a worktree inside the container gets the container's own command; `unverifiable` and `other-route` quote the new doctor rows and the start script's TODO lead-in.
  - The public-repository paragraph (line 601): "a clone with a Dockerfile" becomes "a clone that qualifies (see *Which Dockerfile a build uses*)".
- [ ] **Step 2: The three pages under `docs/`.**
  - `docs/setting-up.md:97`: the image is built from the clone the command runs in only when that clone is on the base branch; on another branch it is built from the base branch on the remote, so pull the change on the base branch first. Line 116: `codeo home` builds from such a clone only when it is on the base branch and its `origin` is this repository.
  - `docs/container-templates.md:224`: the same conditions for `home`, and the origin condition for `codeo`.
  - `docs/troubleshooting.md`, the `image` entry: `codeo issue <N> --container --rebuild`; the new `cannot verify` rows; the export limit in one sentence.
- [ ] **Step 3: `changelog.d/292.md`.** Header `Safe to bump mid-workflow: yes`, a blank line, then bullets, each ending `(#292)`: `home` builds from the local checkout only when it is on the base branch and otherwise builds the base branch from the remote and says which branch the checkout is on, and `codeo` passes a clone on only when its `origin` is this repository; an exported `CDPATH` no longer hides a relative checkout; the export directory is removed when a build is interrupted; a `.dockerignore` that excludes `Dockerfile` builds from the remote; `core.sshCommand` and `GIT_SSH` are honoured for the commit label; the image check's rebuild command is `codeo issue <N> --container --rebuild` and is right from a worktree. Same form as `changelog.d/303.md`.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh links`, `bash tests/run.sh readme`, `bash tests/run.sh changelog`, `bash tests/run.sh cmd-mode` (it holds `docs_readme_describes_codeo_context_as_the_devcontainer_directory`). Expected: each ends `all cases passed`, exit 0.
- [ ] **Step 5: Commit** the five files with `docs: which Dockerfile a build uses, and what the image check says (#292)`.

### Task 8: The templates agree, and the whole suite

**Files:** none changed.

- [ ] **Step 1: Check the copies.** Run: `bash scripts/containers.sh --check`. Expected: exit 0, no `edited`, `older` or `newer` line.
- [ ] **Step 2: Run the suite.** Run: `bash tests/run.sh`. Expected: no failing file, exit 0.
- [ ] **Step 3: Record** in `implement.md` that the man page render case printed `skip: no man renderer` in this container, and why.

---

## Round 2 — the findings of QC round 1

No code under `templates/` or `.devcontainer/scripts/` changes, so no stamp and no manifest change. Global Constraints of the plan still apply (tests run under `set -euo pipefail`; no statement ends in `grep -q` after a pipe; pages describe the system, never the issue).

**Documentation.** The pages that move in this round are `docs/quickstart.md`, `docs/updating.md`, `.devcontainer/README.md` and `docs/troubleshooting.md`.

### Task 9: Four pages and the changelog say what the code does (F1-F4)

**Files:**
- Modify: `docs/quickstart.md`, `docs/updating.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/292.md`

- [ ] **Step 1: `docs/quickstart.md:168`.** Replace `(the image is built from that clone, whatever branch it is on)` with `(the image is built from that clone when it is on the base branch; on another branch it is built from the base branch on the remote)`. Nothing else on the line changes (#299 edits the same line; keep the edit to this parenthesis).
- [ ] **Step 2: `docs/updating.md:126`.** `codeo issue <N> --rebuild` becomes `codeo issue <N> --container --rebuild`.
- [ ] **Step 3: The no-Dockerfile cause.** `.devcontainer/README.md`, the `unverifiable` row's "When" cell: `or a build whose fetch failed` becomes `or a build whose fetch failed or whose export held no Dockerfile`. `docs/troubleshooting.md`, the `image` entry: `or the fetch of a remote build failed` becomes `or the fetch of a remote build failed or its export held no Dockerfile`.
- [ ] **Step 4: `changelog.d/292.md`, first bullet.** Drop the clause `; `codeo` passes a clone on only when its `origin` is this repository`: that check existed before. The bullet ends `…says which branch the checkout is on (#292).`
- [ ] **Step 5: Prove it.** Run: `bash tests/run.sh links`, `bash tests/run.sh readme`, `bash tests/run.sh changelog`, `bash tests/run.sh cmd-mode`. Expected: every case passes. Then `grep -rn "whatever branch it is on" docs/quickstart.md` and `grep -n "issue <N> --rebuild" docs/updating.md`: both print nothing.
- [ ] **Step 6: Commit** the five files with `docs: the quickstart and updating pages follow the branch rule and the rebuild command (#292)`.

### Task 10: Two tests match the code and survive an ignored SIGINT (F5, F6)

**Files:**
- Modify: `tests/doctor.test.sh`, `tests/cmd-mode.test.sh`

- [ ] **Step 1: `tests/doctor.test.sh`, `doctor_image_fails_on_a_dockerfile_mismatch_with_the_fix`.** Choose the expected fix text the way `image-check.sh` does: `*-home` first, then `[[ $folder =~ -([0-9]+)$ ]]` giving `codeo issue ${BASH_REMATCH[1]} --container --rebuild`, else the combined text. Apply the same to any other case in the file that uses the `*-[0-9]*` glob for this.
- [ ] **Step 2: `tests/cmd-mode.test.sh`, `an_interrupted_build_leaves_no_export_directory`.** Before the INT half, probe: a child `bash -c` that sets `trap 'exit 42' INT`, sends itself `kill -INT $$` and then exits 0. Exit 42 means SIGINT can be trapped and the INT half runs as now; anything else prints `skip: SIGINT is ignored here, the INT half cannot run` and leaves the INT half out. The TERM half always runs.
- [ ] **Step 3: Prove it.** Run: `bash tests/run.sh doctor` and `bash tests/run.sh cmd-mode`. Expected: every case passes. Run: `bash -c 'bash tests/run.sh cmd-mode & wait $!'`. Expected: exit 0, with the `skip:` line when the probe finds SIGINT ignored. Run: `bash tests/run.sh pipefail-safe`. Expected: passes.
- [ ] **Step 4: Commit** the two files with `test: the doctor fix-text case uses the script's pattern; the interrupt case skips INT when it is ignored (#292)`.

### Not in this round

F7 (`tests/init.test.sh` fails inside any codeo container, on `main` too) is not this change's; it is promised under `qc.md`'s Notes for `/codeo:issue`.

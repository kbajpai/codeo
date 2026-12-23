# Quiet output keeps the real reason for a failed start Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A start that fails under quiet output (#556) names the failing step and its reason: the three un-`die`d docker commands in `codeo-container.sh`, and the `plugins.sh` TODO in `devcontainer-start.sh`.

**Architecture:** `codeo-container.sh` gets one helper, `docker_step`, that keeps Docker's stderr on screen and dies with the step's name plus Docker's last stderr line, so `cap_exit` repeats that message after the dumped build log. `devcontainer-start.sh` copies `plugins.sh`'s stderr as it streams and puts its last line in the TODO; TODO lines already pass both notice filters, so no filter changes.

```mermaid
flowchart LR
    A[plugins.sh stderr] -->|streams as today| T[terminal or launcher capture]
    A -->|copy| F[temp file]
    F -->|last line, only if plugins.sh failed| D[TODO line]
    D -->|passes cap_notices / go_notices| S[shown on a quiet start]
```

**Tech Stack:** bash; `codeo-container.sh` stays bash 3.2-clean (no `declare -A`, no array literals, no `${v,,}`). Tests use the docker stub in `tests/host-launch.test.sh` and the `ds_` harness in `tests/devcontainer.test.sh`.

**Spec:** issue #570 and `.codeo/570/plan.md` (Q1-Q7 answered).

## Global Constraints

- Edit `templates/containers/.devcontainer/codeo-container.sh`, never the rendered `.devcontainer/codeo-container.sh`. `.devcontainer/scripts/devcontainer-start.sh` has no template copy and is edited in place. After either edit, from the root: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check`. Never edit `templates/containers.manifest` by hand.
- Messages, exactly (the `: <reason>` suffix is left off when Docker's stderr is empty):
  - `could not remove the old container <name>: <reason>`
  - `could not create the volume <name>: <reason>`
  - `could not give dev the ownership of /workspaces and /home/dev/.gemini in <name>: <reason>`
  - `plugins.sh did not finish: <last stderr line> — run bash .devcontainer/scripts/plugins.sh to see its full output` (no `<last stderr line> — ` when stderr is empty)
- `<reason>` and the plugins line pass the `://user:password@` → `://` redaction.
- `devcontainer-start.sh` still always exits 0. stdout of every changed command is unchanged.
- `window-title.sh`'s TODO wording does not change.
- `cap_notices`, `go_notices`, `.sbx/codeo-sandbox.sh`, `docker start` and `docker run` are not changed.
- #568 also edits `devcontainer-start.sh`, `codeo-container.sh` and the manifest (Q5). On a conflict, merge the sources, then re-run the four render commands; the manifest is regenerated, never merged by hand.
- #566 also edits `docs/troubleshooting.md` (Q6): keep Task 3's edit to the one existing section.
- No invariants document, shared environment or wiki module: no `Needs lease:` task, no `Runs on:` task.
- The suite has no single-test filter: a task is proved by its test file run directly, the last task by `bash tests/run.sh`.
- Documentation moved by this change: `docs/troubleshooting.md` ("printed no build output" section) and `changelog.d/570.md` (Task 3).

## Review Focus

- `plugins.sh` failing with its error on **stdout** only: the TODO has no reason segment and names the command to run. Test in Task 2.
- A docker command that **succeeds** but warns on stderr: the warning still reaches the captured log. Test in Task 1.
- `plugins.sh` succeeds but codeo is not found (another project's install): the lock TODO must not point at a `plugins.sh` TODO that was never listed. Test in Task 2.
- `mktemp` fails: `plugins.sh` still runs, and its failure still lists a TODO (code path only, no test).
- A credential in Docker's or `plugins.sh`'s last line: redacted. Tests in Tasks 1 and 2.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-container.sh` | `docker_step`, three call sites |
| `.devcontainer/codeo-container.sh` | rendered copy |
| `.devcontainer/scripts/devcontainer-start.sh` | plugins step, lock TODO, comment on the window-title line |
| `templates/containers.manifest` | regenerated |
| `tests/host-launch.test.sh`, `tests/devcontainer.test.sh` | cases |
| `docs/troubleshooting.md`, `changelog.d/570.md` | documentation |

### Task 1: Name the docker step that failed

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh` (and render); test `tests/host-launch.test.sh`.

**Interfaces:** Produces `docker_step <failure message> <docker arguments...>`, defined beside `cap_exit`: stdout untouched; Docker's stderr, redacted with `redact_stream`, goes to stderr either way; on a non-zero exit it calls `die "<message>[: <last stderr line>]"` (trailing CR stripped).

- [ ] **Step 1: Extend the `pv_setup` docker stub.** `rm)` fails when `$d/fail_rm` exists; `volume)` `create` fails when `$d/fail_volume` exists; `exec)` gets a `*" chown "*` case that fails when `$d/fail_chown` exists. A failing branch exits 1 and prints to stderr the content of its marker file (nothing when the file is empty).
- [ ] **Step 2: Write the failing cases** and add them to the list at the end of the file. Each run sets `build_noise` (which holds `#6 CACHED` lines) so the log is not empty.
  - `t_quiet_failed_rm_names_the_step`: state `running`, `fail_rm` = `Error response from daemon: boom`, `pv_run "" issue 7 feat/x --rebuild --yes`. Exit 1; last stderr line equals `codeo-container: could not remove the old container codeo-tester-7: Error response from daemon: boom`.
  - `t_quiet_failed_volume_create_names_the_step`: `fail_volume` = `Error: no space https://u:s3cret@example.test/x`, `pv_run "" issue 7 feat/x --yes`. Last line equals `codeo-container: could not create the volume codeo-tester-7: Error: no space https://example.test/x`; `s3cret` is nowhere in stderr.
  - `t_quiet_failed_chown_names_the_step`: `fail_chown` empty, same call. Last line equals `codeo-container: could not give dev the ownership of /workspaces and /home/dev/.gemini in codeo-tester-7`.
  - `t_docker_step_keeps_a_success_warning`: `fail_volume` absent, marker `warn_volume` makes `volume create` print `WARNING: from volume create` to stderr and exit 0. Exit 0 and that line is in stderr.
- [ ] **Step 3: Run** `bash tests/host-launch.test.sh`. Expected: exit 1; the three failure cases fail on the last line. The warning case passes already (it pins today's behaviour).
- [ ] **Step 4: Implement `docker_step`** and use it for `docker rm -f`, `docker volume create` (keep its `>/dev/null`) and the `chown` exec. Capture stderr without moving stdout: `{ err=$(docker "$@" 2>&1 1>&3) || rc=$?; } 3>&1`.
- [ ] **Step 5: Render** with the four commands in Global Constraints, then run `bash tests/host-launch.test.sh`. Expected: `all cases passed`.
- [ ] **Step 6: Commit** the template, the rendered copy, the manifest and the test by name: `fix: name the docker step that failed after a build (#570)`.

**Proof of done:** `bash tests/host-launch.test.sh` prints `all cases passed`; `bash scripts/containers.sh --check` exits 0.

### Task 2: The plugins TODO carries the reason

**Files:** Modify `.devcontainer/scripts/devcontainer-start.sh` (step "3. Plugins", the `codeo is not installed` TODO, the window-title line) and re-stamp; test `tests/devcontainer.test.sh`.

**Interfaces:** Consumes nothing from Task 1.

- [ ] **Step 1: Let the stub `plugins.sh` in `ds_setup` print** `STUB_PLUGINS_OUT` to stdout and `STUB_PLUGINS_ERR` to stderr when set, before `exit "${STUB_PLUGINS_RC:-0}"`.
- [ ] **Step 2: Write the failing cases** and add them to `cases`:
  - `start_plugins_todo_carries_the_last_stderr_line`: `STUB_PLUGINS_RC=1`, `STUB_PLUGINS_ERR=$'first\njq: error: bad https://u:s3cret@example.test/x\n\n'`. `ds_err` has a line equal to `devcontainer-start: TODO — plugins.sh did not finish: jq: error: bad https://example.test/x — run bash .devcontainer/scripts/plugins.sh to see its full output`, and still has the raw line `first` (the output streams as before).
  - `start_plugins_todo_without_stderr_has_no_blank_reason`: `STUB_PLUGINS_RC=1`, `STUB_PLUGINS_OUT=boom`. The line equals `devcontainer-start: TODO — plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh to see its full output`; `ds_out` holds `boom`.
  - `start_lock_todo_points_at_the_plugins_todo`: branch `feat/x`, no codeo installed, `STUB_PLUGINS_RC=1`. One TODO matches `codeo is not installed, so no lock was taken: see the plugins.sh TODO above, then re-run this script`, and no line holds `printed above`.
  - `start_lock_todo_without_a_plugins_failure`: the same with `STUB_PLUGINS_RC=0`. One TODO matches `codeo is not installed, so no lock was taken: run bash .devcontainer/scripts/plugins.sh, then re-run this script`.
  - `start_cmd_mode_never_lists_the_window_title_todo`: `window-title.sh` stubbed to `exit 1`, `DS_CMD_MODE=1`. No TODO names `window-title.sh`. (The existing case without cmd mode already pins that the TODO is listed there.)
- [ ] **Step 3: Run** `bash tests/devcontainer.test.sh`. Expected: exit 1; the first four fail; the window-title case passes already (it pins today's behaviour).
- [ ] **Step 4: Implement.** At step 3, `mktemp "${TMPDIR:-/tmp}/codeo-plugins.XXXXXX"` and copy stderr as it streams with `{ bash .devcontainer/scripts/plugins.sh 2>&1 1>&3 | tee "$plugins_log" >&2; } 3>&1 || plugins_rc=${PIPESTATUS[0]}`; without a temp file run it as today with `|| plugins_rc=$?`. When `plugins_rc` is not 0, take the last non-blank line, replace control characters with spaces, redact with `sed 's#://[^/]*@#://#g'`, and add the TODO. Remove the temp file. The lock TODO chooses its wording by `plugins_rc`. Above the window-title line add a comment: its output is on screen wherever this TODO can print (cmd mode skips it), so "fix what it printed" holds; anything that runs it under a capture must carry the reason in the TODO, as step 3 does.
- [ ] **Step 5: Stamp** with the four commands, then run `bash tests/devcontainer.test.sh`. Expected: `all cases passed`.
- [ ] **Step 6: Commit** the script, the manifest and the test by name: `fix: the plugins TODO carries plugins.sh's error (#570)`.

**Proof of done:** `bash tests/devcontainer.test.sh` prints `all cases passed`; `bash scripts/containers.sh --check` exits 0.

### Task 3: Documentation, changelog and the whole suite

**Files:** Modify `docs/troubleshooting.md`; create `changelog.d/570.md`.

- [ ] **Step 1:** In the section "`codeo go`, `codeo issue` or `codeo home` printed no build output", add to the **Fix** bullet: a failed `docker rm -f`, `docker volume create` or ownership change ends with `codeo-container: could not …` and Docker's own reason; and a failed `plugins.sh` shows on a quiet start as a `TODO` with its last error line, with `bash .devcontainer/scripts/plugins.sh` in the container showing the rest.
- [ ] **Step 2:** `changelog.d/570.md`, one bullet and no header lines: `- A start that fails under quiet output names the failing step and its reason: a failed docker rm, volume create or ownership change, and a failed plugins.sh (#570).`
- [ ] **Step 3: Run** `bash tools/changelog.sh cat` (prints the `(#570)` bullet), then `bash scripts/containers.sh --check` and `bash tests/run.sh` (both exit 0).
- [ ] **Step 4: Commit** both files by name: `docs: the quiet-output failure messages (#570)`.

**Proof of done:** `bash tests/run.sh` exits 0.

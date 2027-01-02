# Plan: A pool update reports a worker updated only when it was (#757)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

## Goal

A pool update finds the `codeo` the pool scripts use, counts a worker updated only after that `codeo` reports the requested tag, and shows the worker's failed steps on the controller, under `-q` too.

## Architecture

All behaviour is in the host command `codeo`. The controller's side is `upd_remote` (the worker's `PATH`) and `upd_worker` (the command sent, the version read back, what is shown). The worker's side is the same file run under `CODEO_UPDATE_REMOTE=1`, which prints failed-step notes even under `-q`.

```mermaid
sequenceDiagram
    participant C as controller
    participant W as worker
    C->>W: codeo --version
    C->>W: codeo update --version <tag> -q, then codeo --version
    W-->>C: notes for failed steps (stderr), version after the update (stdout)
    C->>C: updated or unchanged only if that version is <tag>, else failed
```

## Tech Stack

Plain bash (3.2 and BSD safe), roff, Markdown.

**Spec:** [issue #757](https://github.com/kbajpai/codeo/issues/757), and the answers to Q1-Q3 in `.codeo/757/plan.md`.

## Global Constraints

- Edit the sources under `templates/containers/.devcontainer/`, never `.devcontainer/codeo` or `codeo.1` directly. The tests run `.devcontainer/codeo`, so regenerate before testing:
  `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
- `codeo update --check` and interrupt handling behave as before (out of scope). The `PATH` order applies to every worker command, `--check` included.
- The command sent over `ssh` holds no single quote.
- A failed step alone never changes a worker's count or the exit status (Q1).
- Workers on v1.1.0 or later keep working; nothing is sent to a worker that its `codeo` could not run before (Q2: no second update).
- Tests never write a system directory into a `PATH` assignment: use `$worker_dirs`.
- Release notes go in `changelog.d/757.md`. No wiki pages. No shared environment.

## Review Focus

- A login banner or the update's own output holding a `codeo <version>` line: the version is read only after the marker.
- A failed update must keep its own status (`codeo update exited 3`), not the status of the version read.
- A home sync that prints a success line and then a failure line: only the failure is noted.
- Login-script noise on a worker's stderr must not reach a `-q` controller.
- `--check` must send no version read-back.

## File Structure

- `templates/containers/.devcontainer/codeo` — behaviour and `codeo help update`
- `templates/containers/.devcontainer/codeo.1` — man page
- `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1` — regenerated
- `tests/codeo-command-update-3.test.sh` — pool update cases
- `docs/updating.md`, `.devcontainer/README.md` — documentation
- `changelog.d/757.md` — new

Each new test is a `t_*` function added to the `cases=( ... )` array at the end of `tests/codeo-command-update-3.test.sh`.

---

### Task 1: Find the worker's `codeo` on its login `PATH` first

**Files:** Modify `templates/containers/.devcontainer/codeo` (`upd_remote` and its comment); test `tests/codeo-command-update-3.test.sh`.

**Interfaces:** Produces the test helper `real_shell_worker`, used by Task 2.

- [ ] **Step 1: Write the failing test**

`real_shell_worker` follows `pool_setup` and replaces the `ssh` stub for w1 and w2 with one that runs the sent command in a real shell:

```bash
real_shell_worker() {
    local a
    for a in 10.0.0.2 10.0.0.3; do
        mkdir -p "$cm_dir/w_$a/login" "$cm_dir/w_$a/.local/bin"
        # shellcheck disable=SC2016 # expanded by the worker's login shell
        echo 'PATH="$HOME/login:$PATH"' >"$cm_dir/w_$a/.profile"
    done
    cat >"$cm_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
args=("$@")
n=${#args[@]}
a=${args[n - 2]#*@}
printf '%s|%s\n' "$a" "${args[n - 1]}" >>"$d/ssh_calls"
HOME="$d/w_$a" exec bash -c "${args[n - 1]}"
STUB
}

# worker_codeo <path> <version>: a codeo there that keeps its version in <path>.ver; its update exits <path>.rc.
worker_codeo() {
    cat >"$1" <<'FAKE'
#!/bin/bash
case "$*" in
    --version) echo "codeo $(cat "$0.ver")" ;;
    "update --version v"*)
        [[ ! -e "$0.rc" ]] || exit "$(cat "$0.rc")"
        v=${*#update --version v}
        echo "${v%% *}" >"$0.ver"
        ;;
esac
FAKE
    chmod +x "$1"
    echo "$2" >"$1.ver"
}
```

`t_pool_update_updates_the_codeo_the_login_path_finds`: both workers get `login/codeo` and `.local/bin/codeo` at 1.0.10. After `cm_run update`: status 0, both `login/codeo.ver` are `1.0.14`, both `.local/bin/codeo.ver` still `1.0.10`.

`t_pool_update_finds_codeo_outside_the_login_path`: only `.local/bin/codeo`. After `cm_run update`: status 0, its `.ver` is `1.0.14`.

In `t_pool_update_brings_both_workers_to_the_release`, the `PATH` assertion becomes `PATH=\$PATH:\$HOME/.local/bin:$worker_dirs; export PATH …`.

- [ ] **Step 2:** `bash tests/codeo-command-update-3.test.sh` fails on the first and third (the `.local/bin` copy is updated).
- [ ] **Step 3:** In `upd_remote`, send `PATH=\$PATH:\$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin`; the comment says the three directories are a fallback after the login `PATH`.
- [ ] **Step 4:** Regenerate, then run the test file: `all cases passed`.
- [ ] **Step 5:** Commit `fix(update): find a worker's codeo on its login PATH first (#757)`.

**Proof of done:** `bash tests/run.sh` exits 0.

---

### Task 2: Count a worker only when it reports the requested version

**Files:** Modify `templates/containers/.devcontainer/codeo` (`upd_worker`); test `tests/codeo-command-update-3.test.sh`.

**Interfaces:** Consumes `real_shell_worker`, `worker_codeo`. Produces the marker line `codeo-after-update` and the `pool_setup` stub files `after_<address>`.

- [ ] **Step 1: Write the failing tests**

In the `pool_setup` stub, move the `codeo update` case above the `codeo --version` case (the sent command now holds both), and on success without `--check`, when `$cmd` holds `codeo-after-update`, print `banner_<a>`, then `codeo-after-update`, then `codeo <v>`, with `<v>` from `after_<a>` if it exists, else `ver_<a>`.

| Test | Setup | Assertions |
|---|---|---|
| `t_pool_update_fails_a_worker_left_on_another_version` | `after_10.0.0.2` = `1.0.10`; run plain, then `-q` | status 1; stderr has `w1: failed: its codeo is v1.0.10 after the update, not v1.0.14`; plain: stderr has `2 workers: 1 updated, 0 unchanged; failed: w1`, stdout has no `w1: codeo` |
| `t_pool_update_fails_a_worker_whose_version_cannot_be_read` | `after_10.0.0.2` empty | status 1; `w1: failed: could not read its version after the update` |
| `t_pool_update_reads_the_version_after_the_marker` | `banner_10.0.0.2` = `codeo 9.9.9 build` | status 0; `w1: codeo v9.9.9 → v1.0.14` (the first read is unchanged) |
| `t_pool_update_keeps_the_status_of_a_failed_update` | `real_shell_worker`, `login/codeo.rc` = `3` on w1 | status 1; `w1: failed: codeo update exited 3` |

Also: `t_pool_update_brings_both_workers_to_the_release` asserts `-q || exit; hash -r; echo codeo-after-update; codeo --version || true` in `ssh_calls`, and `t_check_writes_no_man_page_on_a_worker` asserts `ssh_calls` has no `codeo-after-update`.

- [ ] **Step 2:** Run the test file; the two `fails_a_worker` cases and the command assertion fail.
- [ ] **Step 3:** In `upd_worker`, unless `--check`, append to the command and keep its stdout in `$upd_tmp/worker.out`:

```bash
cmd+=" || exit; hash -r; echo codeo-after-update; ${env}codeo --version || true"
```

`hash -r` makes the shell look `codeo` up again, so the newly installed one answers. On status 0 without `--check`, set `new` to `upd_version_of` of the text after the last `codeo-after-update` (empty when the marker is missing). `new` empty or `v$new` not equal to `$tag` goes to the existing failure output with the reasons above. Otherwise `current` when `v$old == $tag`, else `updated`, with the existing lines.

- [ ] **Step 4:** Regenerate, run the test file: `all cases passed`.
- [ ] **Step 5:** Commit `fix(update): read a pool worker's version back before counting it (#757)`.

**Proof of done:** `bash tests/run.sh` exits 0.

---

### Task 3: Show a worker's failed steps, under `-q` too

**Files:** Modify `templates/containers/.devcontainer/codeo`; test `tests/codeo-command-update-3.test.sh`.

**Interfaces:**
- `upd_step_note <text>` — `upd_plugin_note` renamed: prints `codeo: note: <text>` when `CODEO_UPDATE_REMOTE` is set, else as `upd_note`.
- `upd_sync_report <home-sync output> <checkout or container>` — new, beside `upd_sync_homes`.

- [ ] **Step 1: Write the failing tests**

Worker side, run through the `remote-run` wrapper of `t_remote_run_reports_a_failed_host_plugin_update_under_quiet`, each with `update -q` and status 0:

| Test | Setup | stderr must hold |
|---|---|---|
| `t_remote_run_reports_a_checkout_not_synced` | `CODEO_HOME_CLONE` whose `home-sync.sh` prints `home: fast-forwarded main (a → b)` and `home: plugins.sh did not finish: run x`; then one printing `home: not synced: could not fetch origin/main` | `codeo: note: home: plugins.sh did not finish: run x (<clone>)`, not `fast-forwarded`; `codeo: note: home: not synced: could not fetch origin/main (<clone>)` |
| `t_remote_run_reports_a_failed_home_sync` | `home-sync.sh` prints `boom` to stderr, exits 1 | `codeo: note: home sync failed (<clone>): boom` |
| `t_remote_run_reports_a_failed_completion_and_man_page` | `$cm_dir/h/.local/share/bash-completion` and `…/man` are files | a line ending `the bash completion was not updated` and one ending `the man page was not updated` |

In the first case, the same run without the wrapper (not remote) prints nothing on stderr.

Controller side: `t_pool_update_shows_a_successful_workers_stderr` adds the line `motd noise` to `err_10.0.0.2`. Plain: both lines shown with the `  w1: ` prefix. Under `-q`: the `codeo: note:` line is shown and `motd noise` is not (this replaces the assertion that `-q` hides the note).

- [ ] **Step 2:** Run the test file; the new cases fail.
- [ ] **Step 3:** Worker side:
  - Rename `upd_plugin_note` to `upd_step_note` (three calls) and use it for: both `home sync failed` notes; the non-`--check` branches of `upd_man_note`, `upd_comp_note` and the `HOME is not set` note in `upd_completions`.
  - Replace both `upd_say "$out"` of a successful sync with `upd_sync_report`. It says the output as before, except under `-q` with `CODEO_UPDATE_REMOTE`, where each line starting `home: not synced: ` or `home: plugins.sh did not finish` goes to `upd_step_note "<line> (<where>)"`. `home-sync.sh` exits 0 for these, so the status alone misses them.
  - The `--check` branches and the two "downloads were not verified" notes stay as they are.
- [ ] **Step 4:** Controller side, in `upd_worker`'s success path: without `-q`, all of the worker's stderr as now; under `-q` and without `--check`, only its lines starting `codeo: ` (filter into `$upd_tmp/worker.notes`, then `upd_worker_stderr`). Update the function comment.
- [ ] **Step 5:** Regenerate, run the test file: `all cases passed`.
- [ ] **Step 6:** Commit `fix(update): show a pool worker's failed steps on the controller (#757)`.

**Proof of done:** `bash tests/run.sh` exits 0.

---

### Task 4: Documentation and release note

**Files:** Modify `docs/updating.md`, `.devcontainer/README.md`, `templates/containers/.devcontainer/codeo.1`, the `update)` page of `cmd_help` in `templates/containers/.devcontainer/codeo`; create `changelog.d/757.md`.

Every page below says the same facts:

1. The worker's `codeo` is the one on its login `PATH`; `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin` are searched after it.
2. After the update the controller reads the version again. A worker not on the requested release is failed (`its codeo is v<x> after the update, not <tag>`, or `could not read its version after the update`) and the run exits 1.
3. A failed or skipped home checkout sync, completion, man page or host plugin update leaves the worker counted as it was; its `codeo: note:` line follows on stderr, under `-q` too. Under `-q` only the worker's `codeo:` lines follow a success.
4. A worker on v1.15.0 or older runs that update with its old `codeo`, which under `-q` does not report a home checkout, completion or man page failure (and, on releases without the plugin note, a plugin one). Run `codeo update --host <name>` again to see them.

- [ ] **Step 1:** `docs/updating.md`, "Updating a pool": facts 1-4; the two new reasons in the failure list; in the sequence diagram, show the version read after the update and the failed branch when it differs. In the `-q` paragraph, add that a run started by a pool controller still prints the notes for failed steps.
- [ ] **Step 2:** `.devcontainer/README.md`, "Updating the pool": facts 1-3, and a sentence for 4 linking to `../docs/updating.md#updating-a-pool`.
- [ ] **Step 3:** `codeo.1` and `codeo help update`: facts 1-4, replacing "after a success too unless `-q` is given" and the old `PATH` sentence.
- [ ] **Step 4:** `changelog.d/757.md`, one bullet in the form of `git show aff2e66f~1:changelog.d/749.md`: a pool update verifies each worker's version, shows its failed steps and updates the `codeo` on its login `PATH`.
- [ ] **Step 5:** Regenerate, then commit `docs(update): pool update reporting (#757)`.

**Proof of done:** `bash tests/run.sh`, `bash scripts/containers.sh --check` and `bash tools/shellcheck.sh` each exit 0.

## Round 2 — after QC round 1

Supersedes the `PATH` order and `hash -r` of Task 1 and Task 2. The global constraints above still hold.

### Task 5: Find `codeo` login-first, run it with the old `PATH`

**Files:** Modify `templates/containers/.devcontainer/codeo` (`upd_remote`, `upd_worker_env`, `upd_worker`); tests `tests/codeo-command-update-3.test.sh`, `tests/codeo-command-update-2.test.sh` (sent-command assertion); regenerated copies.

**Interfaces:**
- `upd_worker_env` also sets `upd_path`, the validated `serve.conf` `path=` value, empty when there is none; it is reset for each worker.
- The command `upd_remote` sends, in this order: export `CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0`; `d=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin`; `c=$(PATH=[$upd_path:]$PATH:$d; command -v codeo)`; `PATH=$d:$PATH`; export `PATH`; then `$4`. No single quote anywhere.
- Every worker command names the found file, `"$c"`, never `codeo`: `serve env`, `--version`, `update`, the read-back, and the `--project` form. The `${env}` prefix stays, so what runs sees the `PATH` it saw before #757.
- `hash -r` is removed. A worker with no `codeo` still exits 127 (`codeo not found on its PATH`).

- [ ] **Step 1: Failing tests** in the real-shell fake worker:
  - `t_pool_update_runs_codeo_with_a_new_enough_bash`: `login/codeo` starts `#!/usr/bin/env bash`; `login/bash` prints nothing and exits 2; `.local/bin/bash` execs the real bash. Assert exit 0 and `login/codeo.ver` is the tag.
  - `t_pool_update_updates_the_codeo_serve_conf_path_finds`: `serve env` answers `path=<home>/tools`; `codeo` in `tools` and in `login`. Assert `tools/codeo.ver` is the tag and `login/codeo.ver` is unchanged.
  - The existing login-`PATH`, outside-the-login-`PATH`, codeo-not-found and failed-update cases still pass.
- [ ] **Step 2:** `bash tests/codeo-command-update-3.test.sh` fails on the first new case.
- [ ] **Step 3:** Implement; regenerate with `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`.
- [ ] **Step 4, proof:** `bash tests/codeo-command-update-3.test.sh && bash tests/codeo-command-update-2.test.sh && bash scripts/containers.sh --check` exits 0.

### Task 6: Cover the home container's notes (F7)

**Files:** test `tests/codeo-command-update-3.test.sh`.

- [ ] **Step 1:** With `CODEO_UPDATE_REMOTE=1` and `-q`, a running home container whose `home-sync.sh` prints `home: not synced: …`, then `home: plugins.sh did not finish: …`. Assert each is a `codeo: note:` line that names the container, and that another `home:` line is not shown.
- [ ] **Step 2, proof:** `bash tests/codeo-command-update-3.test.sh` exits 0. The behaviour exists, so check the test can fail: it must fail with `upd_sync_report`'s note line removed (restore it afterwards).

### Task 7: Documentation (F2, F5, F6, F8, F9, Q7)

**Files:** `docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, `codeo help update` (template `codeo`), `changelog.d/757.md`, regenerated copies.

- [ ] **Step 1:** Make each page say:
  1. The worker's `codeo` is found in the `path=` directories of its `serve.conf`, then on its login `PATH`, then in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`. It runs with those last three directories ahead of the login `PATH`.
  2. A worker on v1.15.0 or older may run that first update without reporting a failed step. Once it is on a newer release, `codeo update --host <name>` shows them; a worker moved to v1.15.0 or older shows nothing on a rerun either.
  3. For `plugins.sh did not finish`, run the command the line names inside the worker's home container.
  4. A worker updated to a release older than v1.0.12 is reported as failed, because its version cannot be read.
  5. `codeo.1`'s `-q, --quiet` entry notes the exception for a run a pool controller started.
- [ ] **Step 2:** No help line in the changed text is longer than its neighbours (about 120 columns); `changelog.d/757.md` says "finds the worker's `codeo` on its login `PATH`".
- [ ] **Step 3, proof:** `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check && bash tests/man-embed.test.sh` exits 0, and `grep -rn "home checkout" docs/updating.md | grep plugins.sh` finds no advice to run `plugins.sh` there.

## Round 3 — after QC round 2

Rounds 1 and 2 stand except where a task below says otherwise. `tests/update-live.sh` and `tests/update-live.test.sh` arrived on `main` with #759 and join the File Structure.

### Task 8: Look `codeo` up as a file (F11, F14, F15)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`upd_remote` and its comment); tests `tests/codeo-command-update-3.test.sh`, `tests/codeo-command-update-2.test.sh` (sent-command assertions); regenerated copies.

**Interfaces:** the lookup in the sent command is `c=$(PATH=[$upd_path:]$PATH:$d; type -P codeo || echo codeo)`; nothing else in the command changes. `type -P` finds files only, so a function or alias named `codeo` is passed over.

- [ ] **Step 1: Failing tests** in the real-shell fake worker:
  - `t_pool_update_passes_over_a_function_named_codeo`: the profile defines `codeo() { command codeo "$@"; }`; `codeo` in `login` and in `.local/bin`. Assert `login/codeo.ver` is the tag and `.local/bin/codeo.ver` is unchanged.
  - `t_pool_update_passes_over_an_alias_named_codeo`: the profile runs `shopt -s expand_aliases` and `alias codeo=codeo`. Assert exit 0 and both workers updated.
  - `t_pool_update_names_a_worker_without_codeo_under_set_e` no longer returns early: its fake `ssh` replaces `/opt/homebrew/bin:/usr/local/bin` in the command with two empty directories under `$cm_dir` before running it.
- [ ] **Step 2:** `bash tests/codeo-command-update-3.test.sh` fails on the first new case.
- [ ] **Step 3:** Implement. The comment above `upd_remote` says `"$c"` is the `codeo` that `codeo-pool.sh` runs for `list`, `issue`, `shell`, `open` and `rm`; its `serve` calls use the login `PATH` alone.
- [ ] **Step 4, proof:** `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check && bash tests/codeo-command-update-3.test.sh && bash tests/codeo-command-update-2.test.sh` exits 0.

### Task 9: The live run reads the `codeo` that the update updates (F10)

**Files:** Modify `tests/update-live.sh`, `tests/update-live.test.sh`.

**Interfaces:**
- `worker_ssh <user> <address> <port> <command> [<path>]` sends the same words as `upd_remote` after Task 8: the two exports, `d=…`, the `c=` lookup with `<path>` ahead when given, `PATH=$d:$PATH; export PATH`, then `<command>`.
- `worker_version` passes the `path=` value it read as `<path>` and sends `[PATH=<path>:$PATH ]"$c" --version`.
- The three comments say what the code does; the one on `remote_dirs` names them as searched after the login `PATH` and put first for the run.

- [ ] **Step 1: Failing tests** in `tests/update-live.test.sh`:
  - the ssh-call case pins the whole prefix (`d=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin; c=$(PATH=$PATH:$d; type -P codeo || echo codeo); PATH=$d:$PATH; export PATH;`) and `"$c" --version`;
  - a case whose worker answers `path=/opt/tools` pins `c=$(PATH=/opt/tools:$PATH:$d;` and `PATH=/opt/tools:$PATH "$c" --version`.
- [ ] **Step 2:** `bash tests/update-live.test.sh` fails on them.
- [ ] **Step 3:** Implement.
- [ ] **Step 4, proof:** `bash tests/update-live.test.sh && bash tests/gnu-free.test.sh && bash tests/pipefail-safe.test.sh && bash tests/system-path.test.sh` exits 0.

### Task 10: Documentation (F12, F13)

**Files:** `docs/updating.md`, `.devcontainer/README.md` if it repeats either sentence, `codeo.1`, `codeo help update`, regenerated copies.

- [ ] **Step 1:** Make each page say:
  1. On a rerun, a worker moved to v1.15.0 shows only a failed plugin update; one moved to an older release shows only a plugin failure that makes its `codeo update` exit 1, as `failed: codeo update exited 1`.
  2. In the paragraph on workers named as on another version: that check reads a worker's `codeo` from its login `PATH` and the install directories, without the `path=` directories, so a worker with another `codeo` there can be named after a pool update brought it to the release.
  3. The lookup sentence says `codeo` is found as a file, so a shell function or alias of that name is passed over.
- [ ] **Step 2, proof:** `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check && bash tests/man-embed.test.sh && bash tests/codeo-command.test.sh` exits 0.

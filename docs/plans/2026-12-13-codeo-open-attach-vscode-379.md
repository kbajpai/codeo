# codeo open attaches VS Code to dev containers — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo open <N>` / `codeo open home` opens VS Code attached to the dev container at its clone folder in one window load, and a container made by `codeo-container.sh` carries the Dev Containers metadata (user, folder, extensions, settings) and the `codeo` window title.

**Architecture:** `codeo` routes `open` for a container to a new `open` verb of `codeo-container.sh`, which does what its `shell` verb does (owner gate, `--override` record, start a stopped container) and then runs `window-title.sh` in the container and starts `code --folder-uri vscode-remote://attached-container+<hex>/workspaces/codeo-<N>`. At image build, `codeo-container.sh` adds a `devcontainer.metadata` label built from the clone's `devcontainer.json` by `jq` inside the freshly built image (the host has no `jq`), so an attach installs the extensions and applies the settings.

**Tech Stack:** bash 3.2 (`codeo-container.sh`), bash 4.3+ (`codeo`), Docker, `jq` in the image, VS Code Dev Containers.

**Spec:** issue #379 and `.codeo/379/plan.md` (Q1–Q4 answered there). No separate reference document: the choices are recorded under *Approaches* below.

## Approaches

| Choice | Picked | Rejected, and why |
|---|---|---|
| How a container gets extensions and settings | `devcontainer.metadata` image label, built from `devcontainer.json` at image build | A `LABEL` in the Dockerfile (a second copy of the extension list that drifts); a per-image attach-configuration file in VS Code's storage on the client (not reachable from a Remote-SSH host, and one file per client) |
| How the label is built without `jq` on the host | `docker run --rm -i --entrypoint jq <new image>` reading `devcontainer.json` on stdin, then a one-line `FROM` rebuild that adds the label | Parsing JSON in bash 3.2 (fragile); requiring `jq` on the host (macOS has none) |
| How the folder is chosen | In the URI (`/workspaces/codeo-<N>`): one window load. The label's `workspaceFolder` is there for the acceptance criterion and hand attaches | The label alone (the Dev Container specification does not list `workspaceFolder` for the label; an attach may open an empty window) |
| How the title is set | `codeo open` runs `window-title.sh` in the container before launching, and the label's `postAttachCommand` runs it on every attach | Removing the `CODEO_CMD_MODE` skip in `devcontainer-start.sh` (that script is Issue B's; the title would also go stale as the lock changes) |
| Remote-SSH | URI carries `@ssh-remote+<host>`; `<host>` is `CODEO_SSH_HOST`, required in an SSH session (Q1) | Guessing `hostname` (opens a window that fails) |

## Global Constraints

- `.devcontainer/codeo-container.sh` stays bash 3.2 clean: no array literals (indexed assignments only), no `${v^^}`, no associative arrays, no `[[ -v ]]`; `tests/cmd-mode.test.sh`'s portability scan enforces it. `.devcontainer/codeo` stays bash 4.3+.
- Edit the **templates** (`templates/containers/.devcontainer/…`), never the checked-in copies by hand; refresh the copies with `bash scripts/containers.sh --force`. Stamps are bumped once, in Task 6 (`CONTRIBUTING.md` → *Editing a container template*).
- `codeo open` for a container applies the same ownership gate and `--override "<words>"` record as `codeo shell` (`owner_gate`, `commit_override`), and a missing, other-owner or other-repo container refuses before anything is touched.
- `codeo open` on an sbx sandbox behaves as today; `--override` with a sandbox stays a usage error.
- A remote pool host's container: one line, exit 1, nothing changed (the holder is found with `pool_holder`, as `shell` does).
- Workspace Trust is not touched: no `security.workspace.trust.*` key in `devcontainer.json` or in the label.
- Nothing is shared between owners; no `.vscode-server` volume (Q4 of the issue's intake).
- `.devcontainer/scripts/devcontainer-start.sh` and `CODEO_CMD_MODE` are not changed (Issue B).
- Existing containers cannot gain a label: `open` still opens them and prints one note naming `codeo issue <N> --rebuild` / `codeo home --rebuild` (Q3).
- Handled hosts: macOS, Linux, Remote-SSH to a Linux host; WSL2 is treated as local (Q2). `@wsl+` is a follow-up if needed.
- Invariants: none configured. Documentation: the pages named in Task 5 change; no wiki module, so no wiki page.
- Order: no task needs a shared environment, so there is no `Needs lease:` task; every task but the last is proved in this checkout. Task 8 runs on the engineer's host.

## Review Focus

- `CODEO_SSH_HOST` holding something that is not a host name (space, `/`, `@`): refused in one line, nothing launched (Task 3).
- A `devcontainer.json` `jq` cannot read (JSONC): the build goes on, one note, no label (Task 2).
- `CODEO_CODE` naming a path with spaces: run quoted, not word-split (Task 3).
- A stopped container whose clone is missing: `window-title.sh` fails; `open` warns and still launches (Task 3).
- `codeo open home` with no home container: the same "create it with" line `shell` prints (Task 3).

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-container.sh` (+ copy) | `ready_container`, `hex_of`, `attach_uri`, `find_code`, `cmd_open`, `devcontainer_metadata`, `add_metadata`; `open` in usage, help, `main` |
| `templates/containers/.devcontainer/codeo` (+ copy) | `cmd_open` routing, `open` help and overview text, `CODEO_SSH_HOST` in the environment list |
| `templates/containers/.devcontainer/codeo.1` (+ copy, embedded copy in `codeo`) | `open` and `CODEO_SSH_HOST` entries |
| `templates/containers/.devcontainer/devcontainer.json`, `.devcontainer/devcontainer.json` | add `Google.google-antigravity` |
| `templates/containers.manifest` | new revisions (Task 6) |
| `tests/cmd-mode.test.sh`, `tests/owner.test.sh`, `tests/codeo-command.test.sh`, `tests/devcontainer.test.sh` | new cases (below) |
| `.devcontainer/README.md`, `lib/issue-start.md` | documentation (Task 5) |
| `changelog.d/379.md` | release note |

```mermaid
sequenceDiagram
    participant U as engineer (terminal)
    participant C as codeo
    participant S as codeo-container.sh open
    participant D as docker
    participant V as code (VS Code CLI)
    U->>C: codeo open 379
    C->>C: pool_holder (remote host: one line, stop)
    C->>S: open 379 [--override words]
    S->>D: owner_gate, docker start if stopped
    S->>D: exec window-title.sh in /workspaces/codeo-379
    S->>V: --folder-uri vscode-remote://attached-container+hex[@ssh-remote+host]/workspaces/codeo-379
    V->>D: attach; read devcontainer.metadata (extensions, settings, postAttachCommand)
```

---

### Task 1: Antigravity extension, and a guard that Workspace Trust is untouched

**Files:**
- Modify: `.devcontainer/devcontainer.json`, `templates/containers/.devcontainer/devcontainer.json`
- Test: `tests/devcontainer.test.sh`

**Interfaces:** Produces: both files list `Google.google-antigravity` after `anthropic.claude-code`.

- [ ] **Step 1: Write the failing cases** in `tests/devcontainer.test.sh`, listed in its `cases=( … )`: `devcontainer_json_lists_claude_and_antigravity` (for both files, `jq -e '.customizations.vscode.extensions | index("anthropic.claude-code") and index("Google.google-antigravity")'`) and `no_workspace_trust_setting_in_devcontainer_json` (for both files, `grep -q 'workspace.trust'` must find nothing).
- [ ] **Step 2: Run, expect the first to fail.** `bash tests/run.sh devcontainer` → `FAIL devcontainer_json_lists_claude_and_antigravity`.
- [ ] **Step 3: Add the id** to the `extensions` array in both files.
- [ ] **Step 4: Run.** `bash tests/run.sh devcontainer` → `all cases passed`.
- [ ] **Step 5: Commit** (`feat: list the Antigravity extension in devcontainer.json (#379)`).

### Task 2: A `devcontainer.metadata` label on every image `codeo-container.sh` builds

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh`, then `bash scripts/containers.sh --force`
- Test: `tests/cmd-mode.test.sh`

**Interfaces:**
- Produces: `devcontainer_metadata <image> <devcontainer.json> <folder>` prints the label's JSON on stdout (exit 1 and nothing on stdout when `jq` fails): `[{"remoteUser":…,"workspaceFolder":"<folder>","customizations":{"vscode":{"extensions":…,"settings":…}},"postAttachCommand":"bash .devcontainer/scripts/window-title.sh || true"}]`, built with `docker run --rm -i --entrypoint jq <image> -c --arg wf <folder> '<filter>' < <file>`.
- Produces: `add_metadata <name> <folder>`, called in `ensure_container` right after a successful build (`built=1`): it needs `$build_context/devcontainer.json` (a local directory only), and on success runs `printf 'FROM codeo-dev:<name>\n' | docker build -t codeo-dev:<name> --label "devcontainer.metadata=<json>" -`. A missing file (an unexported remote build) or a `jq` failure prints one `codeo-container: note: no devcontainer.metadata: <why>; extensions and settings arrive only after a rebuild` on stderr and the build goes on.

- [ ] **Step 1: Write the failing cases** in `tests/cmd-mode.test.sh` (stub docker already logs every call; extend its stub so `run --rm -i --entrypoint jq` prints a fixed JSON): `build_adds_the_devcontainer_metadata_label` (a fresh `issue 5 feat/x` logs a `build … --label devcontainer.metadata=` call after the first build and before `docker run`; the label starts with `[{"remoteUser":"dev","workspaceFolder":"/workspaces/codeo-5"`), `metadata_is_skipped_with_one_note_when_jq_fails`, and `a_reused_image_is_not_rebuilt_for_metadata`. Update every existing case that asserts the exact docker call list so it expects the two extra calls.
- [ ] **Step 2: Run, expect failures.** `bash tests/run.sh cmd-mode` → `FAIL build_adds_the_devcontainer_metadata_label`.
- [ ] **Step 3: Implement** the two functions in the template and call `add_metadata` after the build; the filter takes `remoteUser`, `customizations.vscode.extensions` and `.settings` from the file. Then `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run.** `bash tests/run.sh cmd-mode` → `all cases passed`.
- [ ] **Step 5: Commit** (`feat: label container images with devcontainer.metadata (#379)`).

### Task 3: The `open` verb of `codeo-container.sh`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh`, then `bash scripts/containers.sh --force`
- Test: `tests/cmd-mode.test.sh`, `tests/owner.test.sh`

**Interfaces:**
- Produces: `ready_container <suffix> [--override <words>]` — the front half of today's `cmd_shell` (validate `home`|number, `require_docker`, `resolve_name`, "no container … create it with" die, `owner_gate`, `commit_override`, start when stopped, `ensure_record`); sets `ready_name` and `ready_folder` (`codeo-<suffix>`). `cmd_shell` calls it and keeps its behaviour (its tests stay green first).
- Produces: `hex_of <string>` → lowercase hex, `printf %s "$1" | od -An -v -tx1 | tr -d ' \n'`.
- Produces: `attach_uri <name> <folder>` → `vscode-remote://attached-container+$(hex_of '{"containerName":"/<name>"}')[@ssh-remote+<host>]/workspaces/<folder>`. The `@ssh-remote+<host>` part is added when `SSH_CONNECTION` is non-empty; `<host>` is `CODEO_SSH_HOST`; unset → `die "codeo-container: in an SSH session, set CODEO_SSH_HOST to the name your VS Code uses for this host"`; a value outside `[A-Za-z0-9._-]` → one-line refusal. Remote-SSH nesting is the best reading of VS Code's documentation and is proved in Task 8; if it is wrong, only this function changes.
- Produces: `find_code` → prints `$CODEO_CODE`, else `code` when on `PATH`; exit 1 otherwise.
- Produces: `cmd_open <home|N> [--override <words>]`: `ready_container`; one note when the container's `Config.Labels` has no `devcontainer.metadata`; `docker exec -w /workspaces/<folder> <name> bash .devcontainer/scripts/window-title.sh` (a failure is a warning); `find_code` (none: print the fallback — "attach VS Code to <name> and open /workspaces/<folder>" — and exit 1); then `"$code" --folder-uri "$(attach_uri …)"`. `open` joins usage, `help_text` and `main`.

- [ ] **Step 1: Prove the refactor first.** `bash tests/run.sh cmd-mode` and `bash tests/run.sh owner` are green on the unchanged scripts; extract `ready_container`; both stay green.
- [ ] **Step 2: Write the failing cases** in `tests/cmd-mode.test.sh` (stub `code` through `CODEO_CODE`, logging its arguments): `open_attaches_at_the_clone_folder` (one launch; argument 1 is `--folder-uri`; the URI is `vscode-remote://attached-container+<hex of {"containerName":"/codeo-tester-5"}>/workspaces/codeo-5`), `open_starts_a_stopped_container_first` (`docker start` precedes the launch), `open_writes_the_window_title_in_the_container`, `open_of_a_container_without_metadata_prints_one_rebuild_note`, `open_over_ssh_without_codeo_ssh_host_stops_in_one_line` (exit 1, no launch), `open_over_ssh_names_the_host_in_the_uri` (`…@ssh-remote+devbox/workspaces/codeo-5`), `open_rejects_a_bad_codeo_ssh_host`, `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`, `open_runs_a_codeo_code_path_with_spaces_quoted`, `open_of_a_missing_container_names_the_create_command`. In `tests/owner.test.sh`: `open_of_another_owners_container_is_refused` (exit 1, text as for `shell`, no `docker start`, no launch) and `open_override_is_recorded_before_the_launch`.
- [ ] **Step 3: Run, expect failures.** `bash tests/run.sh cmd-mode` and `bash tests/run.sh owner` → the new cases FAIL.
- [ ] **Step 4: Implement** the functions above in the template; `bash scripts/containers.sh --force`.
- [ ] **Step 5: Run.** both commands → `all cases passed` (this includes the bash 3.2 portability scan).
- [ ] **Step 6: Commit** (`feat: codeo-container.sh open attaches VS Code to a container (#379)`).

### Task 4: `codeo open` routes containers

**Files:**
- Modify: `templates/containers/.devcontainer/codeo`, then `bash scripts/containers.sh --force`
- Test: `tests/codeo-command.test.sh` (the `t_open_container_refused` case is replaced)

**Interfaces:**
- Consumes: `codeo-container.sh open` (Task 3).
- Produces: `cmd_open [home|<N>] [--container|--sandbox] [--override <words>]`: `home` → `ensure_home`, `run_script codeo-container.sh open home` (no flag, no override, as for `shell`); a number → `valid_number`, `--override` with `--sandbox` is a usage error, `ensure_home`, `pool_holder`, a non-local holder → `die "codeo-<N> is on pool host <host>; open does not support pool hosts"`, then `detect_kind`: sandbox → `run_script codeo-sandbox.sh open <N>` exactly as today; container → `run_script codeo-container.sh open <N> [--override <words>]`. The `open` help text, the overview line (`open the issue's container or sandbox in VS Code`) and the environment list (`CODEO_SSH_HOST`) change.

- [ ] **Step 1: Write the failing cases** (the file's `t_` style, `cm_run` / `expect_call`): `t_open_container_runs_codeo_container_open`, `t_open_home_runs_codeo_container_open_home`, `t_open_container_passes_override`, `t_open_pool_host_is_not_supported` (one line on stderr, exit 1, the pool stub is asked, nothing run), `t_open_sandbox_is_unchanged` (the existing `t_open_sandbox` stays), `t_open_home_with_a_flag_is_usage`, `t_open_sandbox_with_override_is_usage`. Replace `t_open_container_refused` and add the new names to the file's `cases=( … )`.
- [ ] **Step 2: Run, expect failures.** `bash tests/run.sh codeo-command` → `FAIL t_open_container_runs_codeo_container_open`.
- [ ] **Step 3: Implement** `cmd_open` and the help text in the template; `bash scripts/containers.sh --force`.
- [ ] **Step 4: Run.** `bash tests/run.sh codeo-command` → `all cases passed` (this includes `codeo-command-cases`, which keeps each `t_` function listed once).
- [ ] **Step 5: Commit** (`feat: codeo open opens a container in VS Code (#379)`).

### Task 5: Documentation, man page and release note

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, `lib/issue-start.md`
- Create: `changelog.d/379.md`

Documentation the change moves, and what each must say afterwards:

- `.devcontainer/README.md` — the command table row for `open` (line ~241: container or sandbox; one window load; `--override`); the cmd-mode paragraph (line ~101): the start script still writes no `.vscode/settings.json`, and `codeo open` and the label's `postAttachCommand` write the title; the environment table (line ~301): `CODEO_SSH_HOST` (used only in an SSH session; required there); a short section *Opening a container in VS Code* with the sequence diagram above, the `devcontainer.metadata` label, what an existing container lacks, and that Workspace Trust still prompts once.
- `codeo.1` — `codeo open` takes `home|N`, `--override`, containers and sandboxes; `CODEO_SSH_HOST` under ENVIRONMENT.
- `lib/issue-start.md` step 5 — `codeo open <N>` opens the container or the sandbox.
- `changelog.d/379.md` — in the form of `changelog.d/409.md`: `Config schema: unchanged`, `Shared state: none`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files; a project's own devcontainer.json is a seed and is not rewritten, so add Google.google-antigravity to its extensions by hand`, and one bullet naming #379.

- [ ] **Step 1: Edit** the files above.
- [ ] **Step 2: Prove.** `bash tools/man-embed.sh` then `bash tests/run.sh man-embed` and `bash tests/run.sh changelog` → `all cases passed`; `bash tests/run.sh links` (the documentation's links resolve) → `all cases passed`.
- [ ] **Step 3: Commit** (`docs: document codeo open for containers (#379)`).

### Task 6: Stamps and checked-in copies

**Files:** `templates/containers.manifest`, the managed copies under `.devcontainer/`.

- [ ] **Step 1: Run, in order:** `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 2: Prove.** `bash scripts/containers.sh --check` → exit 0, every line `ok`; `bash tests/run.sh template-manifest` and `bash tests/run.sh containers` → `all cases passed`.
- [ ] **Step 3: Commit** (`chore: bump container template revisions (#379)`).

### Task 7: Whole suite

- [ ] **Step 1:** `bash tests/run.sh` → exit 0. Any failure is fixed in the task that owns it.
- [ ] **Step 2:** `bash scripts/containers.sh --check` → exit 0.

### Task 8: Attach check on the engineer's host

Runs on: the engineer's host
Shell: bash or zsh (the engineer's two machines are a Mac and a Linux host over Remote-SSH; the commands below are the same in both)

The container has no VS Code, so this is the one task that proves what the documentation could not: that an attach reads `devcontainer.metadata`, and the Remote-SSH URI. Run it from a checkout of this branch on the host, after the session that built this change has ended (it rebuilds `codeo-<you>-379`, whose volume is kept), or with another issue's number and branch.

- [ ] **Step 1 (macOS terminal).** `bash .devcontainer/codeo issue 379 feat/379-make-codeo-open-attach-vs --rebuild --yes`; then `bash .devcontainer/codeo open 379`. Expected: one VS Code window at `/workspaces/codeo-379` with no second reload; the window title reads `codeo [#379]`; the extensions panel (in the container) lists Claude Code and Google Antigravity; `files.insertFinalNewline` is on; Workspace Trust asks once.
- [ ] **Step 2 (VS Code terminal on the Linux host over Remote-SSH).** `bash .devcontainer/codeo open 379` — expected: one line telling you to set `CODEO_SSH_HOST`, no window. Then `export CODEO_SSH_HOST=<the Host name in your client's ~/.ssh/config>` and `bash .devcontainer/codeo open 379` — expected: the window attaches to the Linux host's container, same four checks as Step 1.
- [ ] **Step 3 (an older container).** With a container made before this change: `bash .devcontainer/codeo open <N>` — expected: opens at the folder, with one note naming `--rebuild`.
- [ ] **Step 4: Record** each result in `.codeo/379/implement.md`. If a window opens but the extensions, settings or title are missing, the label is not read on attach: stop and return to `/codeo:plan`. If the Remote-SSH window fails to attach, record the form that works (VS Code's *Attach to Running Container* shows the URI in its window's remote indicator) and change `attach_uri` only.

---

## Self-review

- Spec coverage: criteria 1–3 (Tasks 3, 4, 8), 4 (Task 4), 5 (Task 3), 6–8 (Tasks 1, 2, 8), 9 (Task 1), 10 (Tasks 6, 7). Attach reading the label and the SSH URI are proved only by Task 8, stated above.
- Names: `ready_container`, `hex_of`, `attach_uri`, `find_code`, `cmd_open`, `devcontainer_metadata`, `add_metadata` are used with the same signatures in every task.

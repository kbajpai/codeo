# Keep Docker CLI plugins in the macOS service config, and have `serve check` prove Docker and `gh` work under `sshd` — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On macOS, `codeo serve install` and `authorize` write a credential-free Docker config that still lists the existing Docker CLI plugin directories, and `codeo serve check` fails with a clear line when Docker, `docker buildx` or a `gh` token usable under `sshd` is missing (#381).

**Architecture:** `write_conf` in `codeo-serve.sh` keeps writing `docker-config/config.json` with no `credsStore`, adding `cliPluginsExtraDirs` for the candidate directories that exist. `cmd_check` gains two probes, written as small functions: `check_docker` runs `docker info` (and, on macOS, `docker buildx version`) under the `PATH`, `DOCKER_HOST` and `DOCKER_CONFIG` that `serve.conf` records, imitating `sshd`'s environment; `check_gh_token` (macOS only) reads `gh`'s `hosts.yml` for a stored token. Both run for controllers and workers, before a worker's early return. `tests/serve-live.sh` gains a macOS case, and the last task is one run of it on the engineer's Mac.

**Tech Stack:** bash 3.2 and BSD tools (macOS `/bin/bash`), the `shell` suite (`bash tests/run.sh [pattern]`), `scripts/containers.sh --stamp`, Markdown.

**Spec:** none; the issue (`.codeo/381/issue.md`, `init.md`) and the answers to Q1-Q6 in `.codeo/381/plan.md` are the design: Q1 read `hosts.yml`, not `gh auth status`; Q2 imitate `sshd`'s `PATH`; Q3 bound `docker info` by `timeout 20`, else `gtimeout 20`, else nothing; Q4 `check` fails when `buildx` is not found on macOS; Q5 a macOS case in `tests/serve-live.sh` and a last task that runs it on the Mac; Q6 proceed beside #367.

```mermaid
flowchart TD
    C[serve check] --> L[gh login matches serve.conf]
    L --> P{serve.conf present?}
    P -- no --> V[role-specific checks as before]
    P -- yes --> D["check_docker: docker info under the recorded environment, 20 s bound"]
    D -- answers --> M{macOS?}
    M -- yes --> X["docker buildx version, same environment"]
    M -- no --> G
    X --> G{macOS?}
    D -- fails --> G
    G -- yes --> H["check_gh_token: oauth_token in gh's hosts.yml"]
    G -- no --> W
    H --> W{worker?}
    W -- yes --> R[return]
    W -- no --> V
```

## Global Constraints

- **Managed files.** `codeo-serve.sh` is edited in `templates/containers/.devcontainer/codeo-serve.sh` only. Each code task ends with `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (next revision, rewrites `templates/containers.manifest`) and `bash scripts/containers.sh --force` (renders `.devcontainer/codeo-serve.sh`, which the tests read); `tests/template-manifest.test.sh` and the own-files case of `tests/containers.test.sh` fail otherwise. The man page is not edited.
- **Bash 3.2 and BSD.** No `${v,,}`, no associative arrays, no `readlink -f`, no GNU-only flags, empty arrays expanded as `${a[@]+"${a[@]}"}`; no `jq` on the host. `tests/serve-portable.test.sh` scans the script for violations and must keep passing. Tests run under `set -euo pipefail`: no statement ends in `grep -q` after a pipe (`tests/pipefail-safe`).
- **`config.json` has no `credsStore`, ever.** Its exact bytes are `{}` plus a newline when no candidate directory exists, else `{"cliPluginsExtraDirs":["<d1>","<d2>"]}` plus a newline, directories in the order below. It is written on macOS only, by `write_conf`, so `install` and `authorize` both write it; `uninstall` and `forget_worker` already remove it.
- **Candidate directories**, listed only when they exist as directories when `write_conf` runs, in this order: `$HOME/.docker/cli-plugins`; `<root>/Applications/Docker.app/Contents/Resources/cli-plugins`; `$HOME/Applications/Docker.app/Contents/Resources/cli-plugins`; `<root>/opt/homebrew/lib/docker/cli-plugins`; `<root>` is `${CODEO_HOST_ROOT:-}`, an undocumented test seam in the way `CODEO_PROC_VERSION` is (empty in real use). `/usr/local/lib/docker/cli-plugins` is not listed: Docker searches it whatever `DOCKER_CONFIG` is. A candidate that fails `valid_conf_setting` is left out with `serve: warning: <dir> has characters that cannot be recorded; its Docker plugins are not available to the service` on stderr, and `install` goes on.
- **The service's environment.** `service_path` is `<serve.conf's path=>:/usr/bin:/bin:/usr/sbin:/sbin` (just the four system directories when `path=` is absent). `check_docker` runs `docker` as the absolute path `command -v docker` finds under that `PATH`, in a subshell that sets `PATH` to it, unsets `DOCKER_HOST` and `DOCKER_CONFIG`, then exports each of them that `serve.conf` records (`docker_host=`, `docker_config=`), and nothing else from the terminal. The bound is the absolute path of `timeout`, else `gtimeout`, found on the terminal's `PATH` before the subshell, with `20`; with neither, `docker` runs unbounded. The lookup is written inline here and does not wait for #367.
- **Messages, exactly** (each is one line on stdout of `check`; `<fix>` is `run codeo serve install` on a controller or unconfigured host, and on a worker `run codeo serve uninstall here, then codeo serve remove <name> and codeo serve add on the controller`, the string `cmd_check` already holds in `fix`; `<last>` is the last non-empty line of the command's stderr, or `no output`):
  - `docker: answers`
  - `docker: not found on the service's PATH (<service_path>); <fix>`
  - `docker: Docker did not answer in 20 s; start Docker Desktop (or the engine) and run codeo serve check again` (exit 124 or 137 of the bound)
  - `docker: Docker does not answer under the PATH, DOCKER_HOST and DOCKER_CONFIG serve.conf records: <last>; start Docker Desktop (or the engine) and run codeo serve check again`
  - macOS only, and only when `docker info` answered: `docker buildx: found`, or `docker buildx: not found under the service's Docker config (<DOCKER_CONFIG or unset>); <fix>`
  - macOS only: `gh token: stored in gh's hosts file`, or `gh token: not in gh's hosts file (<path>), so a session under sshd cannot read it; run gh auth login --insecure-storage`
  Any line but the success ones sets `ok=1`, so `check` exits 1. The probes run only when `serve.conf` exists, after the `serve.conf login:` lines and before a worker's early return, in the order docker, buildx, gh token.
- **The `gh` token test.** `hosts.yml` is `${GH_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/gh}/hosts.yml`. A token is stored when a line matches `^[[:space:]]+oauth_token:[[:space:]]*[^[:space:]"']`; a missing file, or one with no such line, means it is not. `GH_TOKEN` in the terminal does not count: `sshd` does not have it. The test never calls `gh`.
- **Read-only.** `check` writes nothing; the `snap` comparison in `t_check_reports_a_second_codeo_serve_line_on_a_controller` (`check changed a file`) keeps passing, and the new cases that seed a stale `{}` config assert it unchanged.
- **Existing cases that must change, and why.** `t_check_*` fixtures that hand-write a `serve.conf` with no `path=` (`worker_fixture` and the like) now have `docker` missing from the imitated `PATH`, so they gain `path=$scratch/bin`; the exact-output assertion of the installed-controller case (`volume codeo-serve-tester…: present\nhome container: not found`) gains the line `docker: answers` after `serve.conf: present`. No other assertion is touched; Task 2 runs the whole serve family to find any other.
- **Order with #367 (`feat/367-use-gtimeout-fallback-across-all`).** It changes `git_t` in the same script, the same manifest row and the same `cases=( … )` list. Whoever merges second rebases, runs `bash scripts/containers.sh --stamp` and `--force` again and keeps both case lists.
- **No invariants document, no shared environment, no `wiki` module** are configured: no invariant check, no `Needs lease:` marker. The `skill` exclusive resource is not touched.
- **Tasks 1-5 run in this checkout. Task 6 `Runs on: the engineer's host`** and is the last; its command is one neutral command, so no shell question is needed.
- **Documentation moved:** `.devcontainer/README.md` (*The keychain over SSH on macOS*, step 6 of *Starting an issue's container from the home container*, *Per platform → macOS*), `docs/troubleshooting.md` (the owner entry and one new entry; the entry count), `docs/setting-up.md` (the line that lists what `serve check` prints). Task 5.

## Review Focus

- A Mac whose `~/.docker/cli-plugins` is absent but Docker Desktop's directory is present, and the reverse: Task 1 proves each file lists only what exists, and that none exists gives `{}` byte for byte.
- A plugin directory whose path holds a space or a quote: Task 1 proves it is left out with the warning and `install` still exits 0 and writes a file `docker-config/config.json` that no longer names it.
- A `docker` that the terminal finds but `sshd` would not (`serve.conf`'s `path=` names no `docker`): Task 2 proves `check` says `docker: not found on the service's PATH` and exits 1, where reusing the terminal's `PATH` would pass.
- A Docker that hangs, and one that is stopped: Task 2 proves the 20 s wording through a stand-in for `timeout` that exits 124, the stopped wording through a failing `docker info`, and that with neither `timeout` nor `gtimeout` the probe still runs.
- A `serve.conf` written before this change (`docker_config=` pointing at a `{}` file) on a Mac with no `buildx`: Task 2 proves `check` fails with the `codeo serve install` line and does not rewrite the file.
- A Mac where `gh` answers in the terminal because `GH_TOKEN` is exported, or the token is in the keychain: Task 3 proves `check` still fails; a worker gets the same line.

---

### Task 1: `write_conf` keeps the Docker CLI plugin directories

Runs in this checkout.

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-serve.sh` (rendered), `templates/containers.manifest` (stamped)
- Test: `tests/serve.test.sh`

**Interfaces:**
- Produces: `docker_cli_plugin_dirs` — prints each existing candidate directory (Global Constraints), one per line, in order, with the warning of Global Constraints for an unrecordable one; always exits 0. `write_docker_config <dir>` — writes `<dir>/config.json` with the exact bytes of Global Constraints, `mkdir -p`'d. `write_conf` calls it on macOS in place of its `printf '{}\n'`.

- [ ] **Step 1: The cases.** In `tests/serve.test.sh`, listed in `cases=( … )` after `t_install_macos_writes_a_credential_free_docker_config`. Each runs `HOME="$scratch/hhome" CODEO_HOST_ROOT="$scratch/root" inst install` after `inst_reset` and `echo Darwin >"$SERVE_CTL/uname"`, reads `$scratch/ihome/docker-config/config.json`, and ends with `rm -f "$SERVE_CTL/uname"`:
  - `t_install_macos_lists_existing_cli_plugin_dirs`: creates `$scratch/hhome/.docker/cli-plugins` and `$scratch/root/Applications/Docker.app/Contents/Resources/cli-plugins`. Asserts the file equals `{"cliPluginsExtraDirs":["$scratch/hhome/.docker/cli-plugins","$scratch/root/Applications/Docker.app/Contents/Resources/cli-plugins"]}` and does not contain `credsStore`.
  - `t_install_macos_lists_only_the_dirs_that_exist`: creates only the per-user `$scratch/hhome/Applications/Docker.app/Contents/Resources/cli-plugins` and the Homebrew `$scratch/root/opt/homebrew/lib/docker/cli-plugins`. Asserts those two, in that order, and no other.
  - `t_install_macos_with_no_plugin_dirs_writes_an_empty_config`: none created. Asserts the file is exactly `{}`.
  - `t_install_macos_leaves_out_an_unrecordable_plugin_dir`: `HOME="$scratch/h h"` with `$scratch/h h/.docker/cli-plugins` created, plus the Homebrew directory. Asserts exit 0, `err` contains `serve: warning: $scratch/h h/.docker/cli-plugins has characters that cannot be recorded`, and the file lists only the Homebrew directory.
  - `t_authorize_macos_lists_existing_cli_plugin_dirs`: the same first setup, but the call is `verb authorize ssh-ed25519 AAAAPOOLKEY1 box1` as in `t_authorize_adds_one_restricted_line`, with the same `HOME` and `CODEO_HOST_ROOT` and a Darwin host. Asserts the same file content.
- [ ] **Step 2: Run, expect failure.** `bash tests/serve.test.sh` — expected: `FAIL t_install_macos_lists_existing_cli_plugin_dirs`, `…only_the_dirs_that_exist` and `t_authorize_macos_lists_existing_cli_plugin_dirs` (the file is `{}`); the empty-config and the unrecordable cases fail on the missing warning or pass by accident for the empty one; no other case fails.
- [ ] **Step 3: The code.** In the template, add `docker_cli_plugin_dirs` and `write_docker_config` above `write_conf`, each with a comment line in the file's style, and replace `mkdir -p "$dcfg"; printf '{}\n' >"$dcfg/config.json"` by `write_docker_config "$dcfg"`. Build the JSON with `printf` and string concatenation only; the characters `valid_conf_setting` allows need no JSON escaping.
- [ ] **Step 4: Stamp and refresh.** `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 5: Run.** `bash tests/run.sh serve` exits 0, and `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 6: Commit** `feat: keep the Docker CLI plugin directories in the macOS service config (#381)` — the four files above, staged by name.

**Proof of done:** `bash tests/run.sh serve` exits 0 and `bash scripts/containers.sh --check` exits 0.

### Task 2: `check` runs Docker, and `buildx` on macOS, under the service's environment

Runs in this checkout.

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-serve.sh`, `templates/containers.manifest`
- Test: `tests/serve.test.sh`

**Interfaces:**
- Consumes: `conf_value`, `valid_conf_path`, `valid_conf_setting`, `host_platform`, `cmd_check`'s `fix` string.
- Produces: `service_path` — prints the `PATH` of Global Constraints. `service_docker <docker args…>` — runs `docker` under the service's environment (Global Constraints), bounded, returning docker's exit status, 124 or 137 on the bound, and 127 when `docker` is not found; stderr is left for the caller to capture. `check_docker <fix>` — prints the `docker:` and `docker buildx:` lines, returns 0 or 1. `cmd_check` calls it as Global Constraints orders.

- [ ] **Step 1: The stubs.** In `tests/serve.test.sh`'s docker stub, `info` already answers from `$SERVE_CTL/os`; add that `$SERVE_CTL/docker_info_rc` (when present) is its exit status after printing a stderr line from `$SERVE_CTL/docker_info_err`, and a `buildx` branch (`buildx version`) that exits `$SERVE_CTL/buildx_rc`, default 0. Update the fixtures named in Global Constraints (`worker_fixture` and each hand-written `serve.conf` of a `t_check_*` case) to record `path=$scratch/bin`, and the installed-controller exact-output assertion to include `docker: answers`.
- [ ] **Step 2: The cases**, listed in `cases=( … )`. Each uses `inst check` after `inst_reset; inst install` unless it says otherwise:
  - `t_check_docker_answers_under_the_recorded_environment`: `serve.conf` rewritten with `path=$scratch/bin`, `docker_host=unix:///h/d.sock`, `docker_config=/h/docker-config`. Asserts exit 0, the line `docker: answers`, and a `$calls` line `docker_env HOST=unix:///h/d.sock CONFIG=/h/docker-config PATH=$scratch/bin` (the stub's own log) written by the `docker info` call.
  - `t_check_docker_does_not_use_the_terminals_path`: `serve.conf` records `path=/nonexistent-codeo-dir`; the terminal's `PATH` still holds the stub. Skips (prints nothing, returns) when `PATH=/usr/bin:/bin:/usr/sbin:/sbin command -v docker` finds a docker on this machine. Asserts exit 1 and `docker: not found on the service's PATH (/nonexistent-codeo-dir:/usr/bin:/bin:/usr/sbin:/sbin); run codeo serve install`.
  - `t_check_docker_stopped_fails_with_its_message`: `docker_info_rc` 1 and `docker_info_err` `Cannot connect to the Docker daemon`. Asserts exit 1 and the line `docker: Docker does not answer under the PATH, DOCKER_HOST and DOCKER_CONFIG serve.conf records: Cannot connect to the Docker daemon; start Docker Desktop (or the engine) and run codeo serve check again`.
  - `t_check_docker_timeout_says_20_seconds`: `PATH` gets a directory holding `timeout` (a symlink to `tests/fixtures/stub-timeout.sh`), `TIMEOUT_STUB_EXIT=124`, `TIMEOUT_STUB_LOG=<file>`. Asserts exit 1, the `did not answer in 20 s` line, and a log line `timeout 20 …/docker info`.
  - `t_check_docker_bound_falls_back_to_gtimeout_then_none`: only a `gtimeout` stand-in (path built with `path_without`, `tests/fixtures/path-without.sh`, hiding `timeout`): the log line starts `gtimeout 20 `. With neither on `PATH`: `check` still prints `docker: answers` and exits 0.
  - `t_check_macos_buildx_missing_fails_and_names_install`: `echo Darwin >"$SERVE_CTL/uname"`, `buildx_rc` 1, a seeded `hosts.yml` token (Task 3 is not done yet: assert only on the lines below). Asserts `docker: answers` then `docker buildx: not found under the service's Docker config ($scratch/ihome/docker-config); run codeo serve install`, and that the config file is byte for byte unchanged.
  - `t_check_macos_buildx_found`: `buildx_rc` 0. Asserts `docker buildx: found` and a `$calls` line `docker buildx version`.
  - `t_check_linux_never_probes_buildx`: Linux. Asserts no `docker buildx` in `$calls`.
  - `t_check_worker_runs_the_docker_probe_with_its_own_fix`: a worker fixture, `docker_info_rc` 1. Asserts the line starts `docker: Docker does not answer` and, with `docker` hidden from `path=`, the `<fix>` text ends `then codeo serve remove box1 and codeo serve add on the controller`. Asserts no `docker volume`, `docker run` or `docker inspect` in `$calls`.
  - `t_check_without_serve_conf_skips_the_docker_probe`: `inst_reset`, no install. Asserts no `docker:` line and `$calls` has no `docker info`.
- [ ] **Step 3: Run, expect failure.** `bash tests/serve.test.sh` — expected: every case above except `t_check_linux_never_probes_buildx` and `t_check_without_serve_conf_skips_the_docker_probe` fails (no `docker:` line).
- [ ] **Step 4: The code.** In the template add `service_path`, `service_docker` and `check_docker`, and call `check_docker "$fix"` in `cmd_check` as Global Constraints orders; hoist `fix` and `nofix` out of the `if [[ -f "$conf" ]]` block so the call sees them. `check_docker` captures stderr to a temp file under `$tmp_dir` machinery the script already has, or to a command substitution; it must leave nothing behind.
- [ ] **Step 5: Stamp and refresh** as Task 1 Step 4.
- [ ] **Step 6: Run.** `bash tests/run.sh serve` exits 0; `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 7: Commit** `feat: serve check proves Docker and buildx answer under the service's environment (#381)` — the five files, staged by name.

**Proof of done:** `bash tests/run.sh serve` exits 0 and `bash scripts/containers.sh --check` exits 0.

### Task 3: `check` fails on macOS when `gh` keeps its token only in the keychain

Runs in this checkout.

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-serve.sh`, `templates/containers.manifest`
- Test: `tests/serve.test.sh`

**Interfaces:**
- Produces: `gh_hosts_file` — prints the path of Global Constraints. `check_gh_token` — prints the `gh token:` line, returns 0 or 1; it runs only when `host_platform` is `macos`.

- [ ] **Step 1: The cases**, listed in `cases=( … )`. Each sets `GH_CONFIG_DIR="$scratch/gh"` for `inst check`, `echo Darwin >"$SERVE_CTL/uname"`, `buildx_rc` 0, and ends by removing `uname`:
  - `t_check_macos_gh_token_in_hosts_file_passes`: `hosts.yml` is `github.com:\n    user: tester\n    oauth_token: gho_abc\n`. Asserts exit 0 and `gh token: stored in gh's hosts file`.
  - `t_check_macos_gh_token_only_in_the_keychain_fails`: `hosts.yml` holds `github.com:\n    user: tester\n` (what the keychain default writes). Asserts exit 1 and `gh token: not in gh's hosts file ($scratch/gh/hosts.yml), so a session under sshd cannot read it; run gh auth login --insecure-storage`, although the `gh` stub answers `tester`.
  - `t_check_macos_gh_token_ignores_gh_token_in_the_terminal`: `GH_TOKEN=gho_x` exported and no `hosts.yml`. Asserts the same failure line.
  - `t_check_macos_gh_empty_token_value_fails`: `oauth_token: ""`. Asserts the failure line.
  - `t_check_gh_config_dir_falls_back_to_xdg_then_home`: with `GH_CONFIG_DIR` unset, `XDG_CONFIG_HOME=$scratch/xdg` and the file at `$scratch/xdg/gh/hosts.yml` passes; with both unset and `HOME=$scratch/hhome`, the file at `$scratch/hhome/.config/gh/hosts.yml` passes.
  - `t_check_linux_does_not_look_at_gh_hosts`: Linux, no `hosts.yml`. Asserts exit 0 and no `gh token:` line.
  - `t_check_worker_on_macos_gets_the_gh_token_line`: a worker fixture on Darwin with no `hosts.yml`. Asserts the failure line and exit 1.
- [ ] **Step 2: Run, expect failure.** `bash tests/serve.test.sh` — expected: the five macOS cases fail on the missing line; the Linux case passes.
- [ ] **Step 3: The code.** In the template add `gh_hosts_file` and `check_gh_token`; `cmd_check` calls the latter after `check_docker` when `host_platform` is `macos`. Use `grep -Eq` on the file; no `gh` call.
- [ ] **Step 4: Stamp and refresh**, then **Step 5: Run** and **Step 6: Commit** `feat: serve check fails on macOS when gh's token is not readable under sshd (#381)` as in Task 2, with the same two commands.

**Proof of done:** `bash tests/run.sh serve` exits 0 and `bash scripts/containers.sh --check` exits 0.

### Task 4: `tests/serve-live.sh` proves the macOS config on a real host

Runs in this checkout (written here, run on the Mac in Task 6).

**Files:**
- Modify: `tests/serve-live.sh`

**Interfaces:**
- Consumes: the script's `pass`, `fail`, `skip`, `run`, `check_run`, `serve_cmd`, and the serve home it already resolves for `serve install`.

- [ ] **Step 1: The macOS block.** After `serve check after install`, a block guarded by `[[ "$(uname -s)" == Darwin ]]` (a `skip` line otherwise: `skip "macOS docker config" "not a macOS host"`), with these checks, each reported by `pass`/`fail`:
  - `docker-config/config.json has no credsStore` — the file under the serve home exists and does not contain `credsStore`; and when `$HOME/.docker/cli-plugins` is a directory, the file contains it.
  - `docker buildx under the service's config` — `DOCKER_CONFIG=<that dir> docker buildx version` exits 0.
  - `a public build never calls the credential helper` — a directory with an executable `docker-credential-desktop` that writes a marker file and exits 1 is put first on `PATH`; `DOCKER_CONFIG=<that dir> docker build -q` of a one-line Dockerfile `FROM busybox:1.36` (context from a fresh `mktemp -d`) exits 0 and the marker is absent. The image is removed afterwards, and the temporary directories on exit of the block.
  - `serve check prints the docker and gh lines` — `check_run … 0 'docker: answers'` on `serve_cmd check`, and the same output holds `docker buildx: found` and `gh token: stored in gh's hosts file`.
- [ ] **Step 2: The header.** The comment at the top of the file lists the macOS cases beside the other case lists, and says the `gh token:` line needs a token kept with `gh auth login --insecure-storage`.
- [ ] **Step 3: Verify without a Mac.** `bash -n tests/serve-live.sh` exits 0, `bash tests/serve-live.sh --help` exits 0 and prints the new header text, and `bash tests/run.sh serve` exits 0 (the live script is not in the suite, but `serve-portable.test.sh` may read it; run it to be sure).
- [ ] **Step 4: Commit** `test: serve-live proves the macOS Docker config and the check lines (#381)` — `tests/serve-live.sh`.

**Proof of done:** `bash -n tests/serve-live.sh` exits 0 and `bash tests/run.sh serve` exits 0.

### Task 5: Documentation and the changelog fragment

Runs in this checkout.

**Files:**
- Modify: `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/setting-up.md`
- Create: `changelog.d/381.md`

- [ ] **Step 1: `.devcontainer/README.md`.** (a) *The keychain over SSH on macOS*: replace the sentence "The cost is that Docker CLI plugins kept in `~/.docker` (buildx, compose) are not available to the service." with what the config does now: the file stays free of `credsStore` and lists `cliPluginsExtraDirs` for `~/.docker/cli-plugins`, Docker Desktop's `cli-plugins` directory (in `/Applications` or `~/Applications`) and Homebrew's `/opt/homebrew/lib/docker/cli-plugins` when they exist, so buildx and compose stay available; a Mac installed before this change runs `codeo serve install` again, and `codeo serve check` says so. (b) Step 6 of *Starting an issue's container from the home container*: add that `codeo serve check` on macOS now reads `gh`'s `hosts.yml` and fails with `gh token: not in gh's hosts file` when the token is only in the keychain. (c) *Per platform → macOS*: drop the "not available" sentence, add what `check` now proves (`docker: answers`, `docker buildx: found`, `gh token: stored…`) and, after Task 6, say what the real run covered. Any flow in these passages stays Mermaid if it was.
- [ ] **Step 2: `docs/troubleshooting.md`.** Extend the entry on `cannot tell who you are: gh could not answer` with the `gh token:` line. Add one entry in *During a workflow*, `**serve check says docker, docker buildx or gh token failed.**`, in the Symptom / Cause / Fix form of its neighbours: the lines of Global Constraints in the Symptom; the cause of each (Docker stopped, paused or slow; `path=` recorded before Docker moved; a config written before `cliPluginsExtraDirs`; `gh` token in the keychain); the fix of each (start Docker Desktop; `codeo serve install`; `gh auth login --insecure-storage`). Raise the count in `<summary>During a workflow (43 entries)</summary>` by one.
- [ ] **Step 3: `docs/setting-up.md`.** The sentence that lists what `codeo serve check` prints (around its step 3 of the host service) gains the new lines.
- [ ] **Step 4: `changelog.d/381.md`**, in the form of `changelog.d/382.md`: `Config schema: unchanged`, `Shared state: docker-config/config.json on macOS gains cliPluginsExtraDirs; serve.conf is unchanged`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files, and codeo update then codeo serve install on every Mac pool host, so its Docker config lists the plugin directories`, a blank line, and one bullet saying what a user sees.
- [ ] **Step 5: Run.** `bash tests/run.sh review-docs` exits 0 (it counts the entries), `bash tests/run.sh changelog` exits 0, and `bash tests/run.sh readme` exits 0.
- [ ] **Step 6: Commit** `docs: Docker CLI plugins in the macOS service config and the new serve check lines (#381)` — the four files, staged by name.

**Proof of done:** `bash tests/run.sh review-docs` exits 0, `bash tests/run.sh changelog` exits 0 and `bash tests/run.sh readme` exits 0.

### Task 6: Run the live check on the Mac

Runs on: the engineer's host

The Mac that runs `codeo serve` (Docker Desktop running, `gh` signed in with `--insecure-storage`, `sshd` on, the home image built), in a checkout of this branch (Tasks 1-5 are committed and pushed on it), with `codeo-serve.sh` installed from it: `codeo serve install` is run by the live script itself.

**Interfaces:**
- Consumes: `tests/serve-live.sh` from Task 4.

- [ ] **Step 1: Run** `bash tests/serve-live.sh`. Expected: `platform: macos`, `ok` for every line of the macOS block, a last summary line with no `FAIL`, exit 0.
- [ ] **Step 2: Record it.** In `.devcontainer/README.md` *Per platform → macOS*, the sentence that says `tests/serve-live.sh` has run on a real Mac gains the date and what this run covered (the config, buildx, the credential-helper probe and the `check` lines); a `FAIL` line is a finding to fix in Tasks 1-3, not to record. Commit `docs: serve-live has run the macOS Docker config check on a real Mac (#381)` — the README only.

**Proof of done:** `bash tests/serve-live.sh` exits 0 on the Mac and prints no `FAIL` line.

---

**Whole-change proof, once Task 5 is done:** `bash tests/run.sh` exits 0, `bash scripts/containers.sh --check` exits 0 and `bash tools/man-embed.sh --check` exits 0.

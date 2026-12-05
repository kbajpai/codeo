# Host launch service Implementation Plan (#267)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** With the service installed on a Linux host, `/codeo:init #<N>` run in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal. Without the service, init prints the manual commands exactly as today. The home container gains no container engine and no Docker socket.

**Architecture:** The host's `sshd` is the service; nothing of ours listens on a port. `codeo serve install` (on the host) makes a key pair, puts the private key, the host's key and a small config on a Docker volume `codeo-serve` that only `codeo-home` mounts (read-only), and adds one line to the engineer's `~/.ssh/authorized_keys`: `restrict,command="bash <home>/codeo-serve.sh request"` plus the key. That key can run nothing but `codeo-serve.sh request`, which reads `SSH_ORIGINAL_COMMAND`, accepts exactly `start <N> <branch>`, `status <N>` or `ping`, validates them, and runs only `codeo-container.sh issue <N> <branch>` or a read-only `docker inspect`/`docker exec ... test`. In the home container `home-launch.sh` makes the request and tells init one of three things by exit status: started (0), refused or failed (1, with the reason), or no service reachable (3, so init prints the manual commands). The request names no host, so #268 can later pick the host and reuse the protocol and the key-based authentication unchanged.

```mermaid
sequenceDiagram
    participant I as /codeo:init (home container)
    participant L as home-launch.sh
    participant S as host sshd (forced command)
    participant R as codeo-serve.sh request
    participant C as codeo-container.sh
    I->>L: start N branch
    L->>S: ssh -i key host "start N branch"
    S->>R: SSH_ORIGINAL_COMMAND (nothing else runs)
    R->>R: validate words, number, branch name
    R->>R: branch on origin holds .codeo/N/init.md?
    R->>C: issue N branch (stdin closed)
    C-->>R: build, run, clone, lock: took the lock for #N
    R-->>L: serve: started codeo-N (exit 0)
    L-->>I: exit 0, or 3 = no service (print manual commands)
```

**Tech Stack:** bash, `ssh`/`sshd`, Docker CLI on the host only, `git`, the suite `shell` (`bash tests/run.sh [pattern]`, plain-bash `tests/*.test.sh` with stub `docker`, `ssh` and `git` on `PATH`, as `tests/host-launch.test.sh` does).

**Spec:** the issue (#267), `.codeo/267/init.md`, and Q1-Q4 of `.codeo/267/plan.md`. The protocol and the setup are documented in `.devcontainer/README.md` (Task 8); no separate reference doc under `docs/`.

## Options considered (Q1)

| Option | Verdict |
|---|---|
| **A. SSH forced command** | **Chosen.** No daemon of ours; `sshd` authenticates; the same key-and-forced-command works against another machine, which is what #268 needs. Costs: host runs `sshd`; image gains `openssh-client`; the home container needs the host's address (`--add-host`). |
| B. Unix socket in a directory mounted only into home | Rejected: needs a listener kept running (systemd or `socat`), and cannot reach a second machine. |
| C. Host port plus a shared token | Rejected: the token and the wire become ours to protect. |
| D. Request through the repository | Rejected: a polling daemon and a push per answer. |

Other decisions (Q2-Q4): only a home container started by `codeo home` gets the volume and the host address (`devcontainer.json` unchanged); the new container's Claude login is a documented `claude auth login` step; this plan proceeds beside #199 (below).

## Global Constraints

- **Home has no engine (acceptance 5, rule `cleanup-03`).** Nothing mounts the Docker socket into the home container; the only thing added to it is `openssh-client`, the read-only `codeo-serve` volume and one `--add-host`. Task 5's test asserts the `docker run` line for `codeo-home` holds no `docker.sock` and no `--privileged`, and that an issue container gets neither the volume nor the host entry.
- **Only fixed operations run.** The request script's only mutating command is `bash <dir>/codeo-container.sh issue <N> <branch>` with both words already validated; no word of the request reaches a shell unquoted, and `eval` is never used. `valid_number` and `valid_branch` are the same rules as `.devcontainer/codeo` (`^[1-9][0-9]*$`; `^[A-Za-z0-9][A-Za-z0-9._/-]*$`, no `..`).
- **Branch checked against origin, with the service's own repository.** The repository URL is fixed at install in the volume's and the host's config (`CODEO_REPO_URL`, else the project's), never read from the request. The branch must exist there and hold `.codeo/<N>/init.md`.
- **Linux only.** `codeo-serve.sh install` refuses on any other `uname -s`, naming the scope; the docs say it too (acceptance 7).
- **Credentials.** The service never reads or writes a Claude or GitHub credential. The private key lives on a volume only the home container mounts. The `authorized_keys` line has `restrict` (no shell, forwarding, agent or pty), so a copy of the key still runs only the request script.
- **Existing container.** `start` for an existing `codeo-<N>` is refused exactly as `codeo-container.sh issue` refuses it (no `--rebuild`, no `--yes`); init then prints the manual commands with the reason.
- **#199 coordination (Q4: proceed and coordinate).** All new behaviour is in new files. The only edits to files #199 also changes are in `codeo-container.sh` (the `docker run` line for `codeo-home`) and `.devcontainer/codeo` (a `serve` dispatcher). The container name is built in one function, `serve_name`, in `codeo-serve.sh`; when #199 renames containers, that is the one place to follow.
- **Invariants.** None configured (`.invariants` is absent).
- **Order.** No task needs a shared environment (none is configured), so no task carries `Needs lease:`. Task 9 is the only task run on the engineer's host and is last.
- **Documentation moved:** `.devcontainer/README.md` (a new section, and the sentence at "Removing a finished container" that says the home container "cannot run the commands for you"), `.devcontainer/codeo.1` and `codeo help serve` (built-in help), `docs/first-workflow.md` and `docs/troubleshooting.md` where they describe the hand-off, the `init` overlay (`.codeo/overlays/init.md` and its template), `changelog.d/267.md`.

## File Structure

| File | Change |
|---|---|
| `.devcontainer/codeo-serve.sh` | New. Host side: `request` (the forced command), `install`, `uninstall`, `check`. Stamped as the other managed container files. |
| `.devcontainer/scripts/home-launch.sh` | New. Home-container client: `start <N> <branch>`, `status <N>`, `ping`. Stamped. |
| `.devcontainer/codeo-container.sh` | `ensure_container`: the `docker run` for `codeo-home` also gets `-v codeo-serve:/home/dev/.config/codeo-serve:ro --add-host=host.docker.internal:host-gateway`. |
| `.devcontainer/Dockerfile` | Add `openssh-client` to the apt line. |
| `.devcontainer/codeo`, `.devcontainer/codeo.1` | `codeo serve install|uninstall|check` dispatcher; `ensure_home` and `update` fetch `codeo-serve.sh`; help, completions, man page and its embedded copy. |
| `.codeo/overlays/init.md`, `templates/containers/.codeo/overlays/init.md` | host-workflow: try `home-launch.sh start` before printing the manual commands. |
| `tests/serve.test.sh`, `tests/home-launch.test.sh`, `tests/serve-live.sh` | New. |
| `tests/host-launch.test.sh`, `tests/init-overlay.test.sh`, `tests/codeo-command.test.sh`, `tests/completion.test.sh`, `tests/codeo-help.test.sh` | Extended. |
| `templates/containers.manifest`, `docs/first-workflow.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `changelog.d/267.md` | Stamps and docs. |

### Footprint

```
files:      .devcontainer/codeo-serve.sh, .devcontainer/scripts/home-launch.sh, .devcontainer/codeo-container.sh, .devcontainer/Dockerfile, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, .codeo/overlays/init.md, templates/containers/**, templates/containers.manifest, tests/serve.test.sh, tests/home-launch.test.sh, tests/serve-live.sh, tests/host-launch.test.sh, tests/init-overlay.test.sh, tests/codeo-command.test.sh, tests/completion.test.sh, tests/codeo-help.test.sh, docs/first-workflow.md, docs/troubleshooting.md, docs/plans/2026-12-04-host-launch-service-267.md, changelog.d/267.md
wiki:       none
exclusive:  none
sequenced:  beside #199 — both edit .devcontainer/codeo-container.sh and .devcontainer/codeo; this plan keeps its edits to the home docker run line and a serve dispatcher (Q4)
```

`sequenced:` records Q4. #199 is at `init` and has no footprint yet and no changed files, so `overlap.sh` is run once more when this plan is written down.

---

### Task 1: The request grammar and refusals

**Files:** Create `tests/serve.test.sh`, `.devcontainer/codeo-serve.sh`.

The script's `request` reads `SSH_ORIGINAL_COMMAND` (never `$@`), splits it with `read -ra` on whitespace only, and takes the grammar `start <N> <branch>`, `status <N>`, `ping`. Every refusal prints one `serve: refused: <reason>` line on stderr and exits 2; it runs no `docker` or `git` command.

- [ ] **Step 1: Write the failing test** `tests/serve.test.sh`, in the style of `tests/host-launch.test.sh` (a stub `docker` and `git` on `PATH` that log every call; each case a `t_*` function; final `cases=( ... )`). Cases: `t_ping_answers_ok`; `t_start_rejects_bad_number` (`0`, `007`, `-1`, `1;id`, empty); `t_start_rejects_bad_branch` (`../x`, `-x`, `a b`, `a;b`, `$(x)`, trailing `..`); `t_start_rejects_extra_words` (`start 5 b extra`, `start 5 b --rebuild`); `t_status_rejects_extra_words`; `t_unknown_verb_refused` (`shell 5`, `rm 5`, `docker ps`, `bash`); `t_empty_or_interactive_refused` (no `SSH_ORIGINAL_COMMAND`); `t_refusal_runs_nothing` (the stub logs are empty after every refusal above); `t_newline_and_control_chars_refused`.
- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh serve` → `failed: serve.test.sh` (the script does not exist).
- [ ] **Step 3: Write `request` and the two validators** (copy the two functions from `.devcontainer/codeo` verbatim, with the comment `keep in step with .devcontainer/codeo`), plus `refuse()`. Give the script a `--help` and usage like `codeo-container.sh` (`tests/script-help.test.sh` lists what it demands; follow it).
- [ ] **Step 4: Proof of done.** `bash tests/run.sh serve` → exit 0, `all cases passed`.

### Task 2: `start` and `status` on the host

**Files:** Modify `tests/serve.test.sh`, `.devcontainer/codeo-serve.sh`.

`start N branch`: (1) read the service's config (`$CODEO_SERVE_HOME/serve.conf`: `repo_url`, `container_script`); (2) `origin_has_branch` — `git ls-remote --exit-code --heads <repo_url> refs/heads/<branch>` then a blob-less depth-1 fetch of that ref into a throwaway bare repo and `git cat-file -e FETCH_HEAD:.codeo/<N>/init.md`; refuse `branch is not on origin` or `the branch holds no .codeo/<N>/init.md`; (3) run `bash <container_script> issue <N> <branch> </dev/null`, passing its output through; (4) on success, wait for the lock (`docker exec codeo-<N> test -s /workspaces/codeo-<N>/.codeo/active`, name from `serve_name`) and print `serve: started codeo-<N>`. A failure prints `serve: failed: <last line>` and exits 1. `status N`: prints `serve: codeo-<N> missing|stopped|running`, and for a running one `lock taken|not taken`, from `docker inspect`/`docker exec` only.

- [ ] **Step 1: Write the failing tests:** `t_start_branch_not_on_origin_refused` (stub `git ls-remote` exits 2); `t_start_branch_without_init_refused`; `t_start_runs_only_container_issue` (the logged calls contain exactly one `codeo-container.sh issue 5 feat/5-x` and no other mutating command); `t_start_existing_container_refused_like_issue` (stub container script exits 1 with its message; the reason is relayed and the exit is 1); `t_start_reports_started_when_lock_taken`; `t_start_stdin_is_closed` (the stub reads stdin and gets EOF); `t_status_reports_each_state`; `t_repo_url_comes_from_config_not_request` (a request cannot name another repository: `start 5 https://x/y.git` is refused as a bad branch).
- [ ] **Step 2: Run:** `bash tests/run.sh serve` → the new cases fail.
- [ ] **Step 3: Implement** `origin_has_branch`, `serve_name` (prints `codeo-<N>`; the single place that knows the name), `do_start`, `do_status`.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh serve` → exit 0.

### Task 3: `install`, `uninstall` and `check` (Linux only)

**Files:** Modify `tests/serve.test.sh`, `.devcontainer/codeo-serve.sh`.

`install` (on the host, as the engineer; `CODEO_SERVE_HOME` default `$CODEO_HOME`/`~/codeo`, `CODEO_SSH_DIR` default `~/.ssh`, `CODEO_SSHD_KEY` default `/etc/ssh/ssh_host_ed25519_key.pub` as seams for tests): refuse unless `uname -s` is `Linux` (`serve: Linux only: ...`); refuse without `ssh-keygen`, `docker` and a reachable `sshd` (`ssh-keyscan`/the host key file); `ssh-keygen -t ed25519 -N '' -f <tmp>`; append the line `restrict,command="bash <abs codeo-serve.sh> request" <pubkey> codeo-serve` to `authorized_keys` once (a second run changes nothing; mode 600); write `serve.conf` (`repo_url`, `container_script`, `user`, `port`); put `id_ed25519`, `known_hosts` (`host.docker.internal <hostkey>`) and `client.conf` (`user`, `host`, `port`) on the volume `codeo-serve` with `docker run --rm -i -v codeo-serve:/d --entrypoint bash codeo-dev:codeo-home -c ...` (the key travels on stdin, never in an argument); `uninstall` removes the line and `docker volume rm codeo-serve`; `check` prints whether the line, the config and the volume are there.

- [ ] **Step 1: Write the failing tests:** `t_install_refuses_off_linux` (stub `uname` prints `Darwin`; message names Linux; nothing written); `t_install_writes_one_restricted_line` (the line starts `restrict,command="bash ` and holds `codeo-serve.sh request`); `t_install_is_idempotent`; `t_install_key_not_in_arguments` (no stub call's arguments contain `BEGIN OPENSSH`); `t_install_needs_home_image` (no `codeo-dev:codeo-home` → one line telling to run `codeo home` first); `t_uninstall_removes_only_its_line`; `t_check_reports_missing_parts`.
- [ ] **Step 2: Run:** `bash tests/run.sh serve` → new cases fail.
- [ ] **Step 3: Implement** `cmd_install`, `cmd_uninstall`, `cmd_check`.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh serve` → exit 0.

### Task 4: The home-container client and the fallback

**Files:** Create `tests/home-launch.test.sh`, `.devcontainer/scripts/home-launch.sh`.

`home-launch.sh start <N> <branch>` (same validators; refusing locally first): with no `$CODEO_SERVE_DIR` (default `~/.config/codeo-serve`) or no `client.conf`/key in it, exit 3 and print `home-launch: no host service configured`. Otherwise `ssh -i <key> -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=<known_hosts> -p <port> <user>@<host> start <N> <branch>`; ssh exit 255 (could not connect or authenticate) → exit 3 with `home-launch: the host service did not answer`; the service's `serve: refused: ...` or `serve: failed: ...` → exit 1 with that line; `serve: started` → exit 0. The service's progress lines are passed through.

- [ ] **Step 1: Write the failing tests** (stub `ssh` on `PATH` logging its arguments and answering from a file): `t_no_config_falls_back` (exit 3, no `ssh` call); `t_unreachable_falls_back` (stub exits 255 → 3); `t_started_exits_0`; `t_refused_relays_the_reason_and_exits_1`; `t_bad_number_never_calls_ssh`; `t_ssh_options_pin_the_key_and_host` (the logged call has `BatchMode=yes`, `IdentitiesOnly=yes`, `StrictHostKeyChecking=yes`, the volume's `known_hosts` and key, and the words `start 5 feat/5-x` as the only remote command); `t_home_has_no_engine_calls` (the script text names no `docker`).
- [ ] **Step 2: Run:** `bash tests/run.sh home-launch` → fails.
- [ ] **Step 3: Implement** `home-launch.sh`.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh home-launch` → exit 0.

### Task 5: The home container's mount, the host entry and the image

**Files:** Modify `tests/host-launch.test.sh`, `.devcontainer/codeo-container.sh`, `.devcontainer/Dockerfile`.

- [ ] **Step 1: Write the failing tests** in `tests/host-launch.test.sh`: `t_home_run_mounts_serve_volume_read_only` (the logged `run` call for `codeo-home` holds `-v codeo-serve:/home/dev/.config/codeo-serve:ro` and `--add-host=host.docker.internal:host-gateway`); `t_issue_run_has_neither` (the `run` for `codeo-7` holds neither); `t_home_run_has_no_socket` (no `docker.sock`, no `--privileged`, no `--pid=host` in the home `run` call); and one `tests/devcontainer.test.sh`-style grep in the same file that `.devcontainer/Dockerfile` installs `openssh-client`.
- [ ] **Step 2: Run:** `bash tests/run.sh host-launch` → the four new cases fail.
- [ ] **Step 3: Implement.** In `ensure_container`, build `extra=()` and, `[[ $name == codeo-home ]]`, add the two arguments to the `docker run`; add `openssh-client` to the Dockerfile's `apt-get install` line.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh host-launch` → exit 0.

### Task 6: `codeo serve` in the host command

**Files:** Modify `tests/codeo-command.test.sh`, `tests/completion.test.sh`, `tests/codeo-help.test.sh`, `.devcontainer/codeo`, `.devcontainer/codeo.1`.

`codeo serve install|uninstall|check` runs `codeo-serve.sh` from the home directory like the other commands (`run_script`); `ensure_home`, `upd_swap`/`cmd_update`'s file lists and the `codeo update --check` list gain `codeo-serve.sh`. Add `serve` to the help text, the completion tables and the man page, then run `bash tools/man-embed.sh`.

- [ ] **Step 1: Write the failing tests:** in `tests/codeo-command.test.sh`, `codeo serve check` runs `codeo-serve.sh check` from the home directory with a stub; `codeo serve install extra` and `codeo serve start 5 x` are usage errors; `ensure_home` downloads `codeo-serve.sh`. In `tests/completion.test.sh` and `tests/codeo-help.test.sh`, whatever they list per command, for `serve`. (Read each file's existing cases and follow them.)
- [ ] **Step 2: Run:** `bash tests/run.sh codeo` and `bash tests/run.sh completion` → the new cases fail.
- [ ] **Step 3: Implement** `cmd_serve` and the list/help/completion/man edits.
- [ ] **Step 4: Proof of done.** `bash tools/man-embed.sh && bash tests/run.sh codeo && bash tests/run.sh completion && bash tests/run.sh man` → all exit 0.

### Task 7: Init tries the service first

**Files:** Modify `tests/init-overlay.test.sh`, `.codeo/overlays/init.md`, `templates/containers/.codeo/overlays/init.md`.

In `host-workflow`, before "Print the ways to open it": run `bash .devcontainer/scripts/home-launch.sh start <N> <branch>` from the project root. Exit 0 → say the container is running and its lock taken, print the VS Code attach steps (Task 8) and `claude auth login` as the one step left there, and print no manual command. Exit 3 → print the three routes as today, unchanged. Exit 1 → print its `serve:` line, then the three routes. The existing three routes and their wording stay (the test's needles still hold).

- [ ] **Step 1: Write the failing test:** in `tests/init-overlay.test.sh` add needles `home-launch.sh start <N> <branch>`, `exit 3`, `claude auth login`, and assert both overlay files carry the new paragraph and that every old needle still holds.
- [ ] **Step 2: Run:** `bash tests/run.sh init-overlay` → fails.
- [ ] **Step 3: Edit both files** the same way.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh init-overlay` → exit 0.

### Task 8: Documentation and changelog

**Files:** `.devcontainer/README.md`, `docs/first-workflow.md`, `docs/troubleshooting.md`, `changelog.d/267.md`.

- [ ] **Step 1:** README: a section "Starting an issue's container from the home container" after "Starting and finishing an issue with one command": what it is and **Linux only**, the diagram above, the setup (`codeo home`, then `codeo serve install` on the host, needs `sshd` running and reachable from containers at the Docker gateway address, then `codeo home --rebuild` only for a home container created before this), the protocol (the three requests and `serve:` lines), what refuses what, the fallback, and the VS Code attach steps (*Dev Containers: Attach to Running Container…* → `codeo-<N>`, folder `/workspaces/codeo-<N>`; over Remote-SSH to the host when it is another machine; then `claude auth login` in its terminal). Change the sentence at "Removing a finished container" that says the home container cannot run the commands for you, so it keeps saying that the home container has no engine and names this service as the only launch route. Add a troubleshooting entry for "init printed the manual commands" (service not installed, `sshd` down, firewall on the Docker gateway, home container created before the mount) to `docs/troubleshooting.md`, and one line to `docs/first-workflow.md` where it describes init's hand-off.
- [ ] **Step 2:** `changelog.d/267.md` in the form of `changelog.d/262.md` (`Config schema: none`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then bullets citing `(#267)`); `tests/changelog.test.sh` says whether it needs more.
- [ ] **Step 3: Proof of done.** `bash tests/run.sh links && bash tests/run.sh changelog && bash tests/run.sh readme` → all exit 0.

### Task 9: Stamp the managed files and run everything

**Files:** `templates/containers.manifest`, the stamped sources.

- [ ] **Step 1:** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force` (CONTRIBUTING.md has the order).
- [ ] **Step 2: Proof of done.** `bash tests/run.sh` → exit 0 (the whole `shell` suite, including `template-manifest`, `containers`, `man-embed`, `script-help` and shellcheck-based cases); `bash scripts/containers.sh --check` → exit 0.

### Task 10: End to end on a real host

Runs on: the engineer's host

**Files:** Create `tests/serve-live.sh`.

A script that, on a Linux host with Docker and `sshd`, runs `codeo serve install`, then from a throwaway container started from `codeo-dev:codeo-home` with the volume and host entry, runs `home-launch.sh ping`, `status 999999` (refused by the origin check, container untouched), a request with a bad branch (refused), `start` for a scratch issue branch the engineer names in `CODEO_LIVE_BRANCH`/`CODEO_LIVE_ISSUE`, and finally that `docker ps` inside that container fails (no engine) and `ls /var/run/docker.sock` fails. It prints one `ok`/`FAIL` line per check, then removes what it made with `codeo serve uninstall`. It is not part of `tests/run.sh` (it is not named `*.test.sh`).

- [ ] **Step 1:** Write `tests/serve-live.sh`; `shellcheck tests/serve-live.sh` → exit 0 here.
- [ ] **Step 2: Proof of done (the engineer, on the host).** `bash tests/serve-live.sh` → every line `ok`, exit 0. Then, in the home container, `/codeo:init #<a spare issue>` ends with `codeo-<N>` running and the lock taken, and VS Code attaches to it by the steps in the README.

## Self-review

Acceptance 1 → Tasks 2, 4, 7, 10. 2 → Tasks 4, 7. 3 → Tasks 1, 2. 4 → Tasks 1-3 (the key is the only way in; `restrict` and the forced command leave a copy of it nothing else to run; the unauthenticated path is `sshd`'s refusal, exercised in Task 10). 5 → Task 5 and Task 10. 6 → Task 8. 7 → Tasks 3, 8. 8 → Tasks 1-7.

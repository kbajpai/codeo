# One home environment: `codeo go` and `codeo done` run in the home container — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On a host with only the `codeo` command and Docker, `codeo go <N>` and `codeo done <N>` work through `codeo-<owner>-home`; `go` starts only a Ready issue, schedules the issue's container on the host pool and prints where it landed; `/codeo:close` points finished issues at `codeo done` (#405).

**Architecture:** The launcher (`codeo`) gains one idea, *the home*: a place to run the project's scripts, picked by `home_pick` (explicit `CODEO_HOME_CLONE`, else the home container, else the current directory when it is a home checkout) and entered by `home_exec <command…>`, which is `cd <clone> && <command>` for a clone and a new `codeo-container.sh exec home <command…>` for the container. `cmd_go` and `cmd_done` keep their steps and call `home_exec` instead of `cd "$clone"`, so there is one code path whichever home is picked. `go` stops `/codeo:init` from starting the issue's container (`CODEO_LAUNCH=caller`, read by `home-launch.sh`) and starts it itself with `home-launch.sh start`, which owns the pool round-robin, so the host is known and nothing waits on the headless run's time limit.

**Tech Stack:** bash 3.2/4.3 and BSD-compatible scripts, roff (man page), Markdown with Mermaid, bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none; the issue (`.codeo/405/init.md`, acceptance criteria verbatim) and the answers to Q1-Q9 in `.codeo/405/plan.md` are the design: Q1 explicit clone, then container, then current directory; Q2 a stopped home is started, a missing one stops the command; Q3 `go` starts the container itself (`CODEO_LAUNCH=caller`); Q4 `go` prints lease notes itself; Q5 `codeo issue` stays local, says so, and refuses when a pool host holds the issue; Q6 a `host:` line always; Q7 the close overlay's volume rule is fixed here; Q8 the quick start is home-container-first; Q9 one pull request.

```mermaid
flowchart TD
    A["codeo go N"] --> K["keychain (macOS)"] --> H{"home_pick"}
    H -- "CODEO_HOME_CLONE" --> CL["clone: cd clone && cmd"]
    H -- "home container exists" --> CT["container: codeo-container.sh exec home cmd (starts it if stopped)"]
    H -- "cwd role is home" --> CL
    H -- none --> HE["stop: go: home: run codeo home"]
    CL --> B["branch, board (Ready only), leases"]
    CT --> B
    B --> I["init: env CODEO_LAUNCH=caller claude -p /codeo:init #N --approved"]
    I --> V["verify: one branch on origin"]
    V --> L{"kind"}
    L -- sandbox --> S["codeo issue N branch --sandbox, host: local"]
    L -- container --> P["home-launch.sh start N branch (pool round-robin)"]
    P -- "exit 0: started on H" --> O["print container, branch, host: H"]
    P -- "exit 3: no service" --> LI["codeo issue N branch, host: local"]
    P -- "exit 1" --> F["stop: go: container: reason"]
```

## Global Constraints

- **Managed files.** `codeo`, `codeo-container.sh` and `codeo.1` are edited in `templates/containers/.devcontainer/` only; `.devcontainer/scripts/home-launch.sh` and the overlays in `.codeo/overlays/` are edited in place **and** in `templates/containers/` (overlays) as the existing tests expect. After each code task run `bash scripts/containers.sh --force` so this repository's own copies are rendered (the tests read them). The revision stamp is taken once, in the last task: `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `--force`.
- **Bash 3.2 and BSD.** No `${v,,}`, no associative arrays, no `mapfile` in `codeo-container.sh`, an empty array expands as `${a[@]+"${a[@]}"}`; no statement in a test ends in `grep -q` after a pipe (`tests/pipefail-safe.test.sh`). The `codeo` launcher already needs bash 4.3 and may use `mapfile`.
- **Home order (Q1), exactly:** (1) `CODEO_HOME_CLONE` non-empty → that clone, which must have role `home` (`.devcontainer/scripts/role.sh`), else today's `is not a codeo home checkout` line; (2) else a container named `codeo-<slug>-home` or the legacy `codeo-home` is listed by `docker ps -a` → the container; (3) else the current directory when its role is `home` → that clone; (4) else stop. A `docker` that is missing or does not answer is "no container", not an error.
- **Messages, exactly** (`<c>` is `go` or `done`):
  - nothing found: `codeo: <c>: no home container and no home checkout: run codeo home, sign in to claude in it with codeo shell home, then run this again` (for `go` it is the `home` step: `codeo: go: home: no home container and …`).
  - card not Ready (the `board` step; nothing is written to the board and `claude` is not started): `codeo: go: board: the card of #<N> is <state>, not <Ready>; nothing started: run /codeo:triage and mark it Ready`, where `<Ready>` is `board.statuses.ready` (default `Ready`) and `<state>` is the status word as `board.sh status` prints it, except `none` → `not on the board` and `unset` → `without a status`. A board read that fails keeps today's `could not read the card of #<N>: …`.
  - lease notes (stderr, one per other issue's row of `intake.sh lease list --tsv`, nothing when there are none): `codeo: note: #<M> holds <resource>` for `held`, `codeo: note: #<M> waits for <resource>` for `waiting`; a failed read is one `codeo: note: go: leases: could not read the leases: <first line>` and `go` carries on.
  - `go` prints on stdout, in this order and nothing else: `container: <name>` (or `sandbox: codeo-<N>`), `branch: <branch>`, `host: <name>` where `<name>` is the pool host's name from `home-launch: started on <name>`, or `local` when the container or sandbox was started on this machine.
  - `codeo issue <N>` on a controller whose serve home holds `pool.conf`: `codeo: note: starting on this machine; codeo go <N> or /codeo:init starts it on a pool host` (stderr, container kind only); when a pool host already holds the container: `codeo: issue: #<N>'s container is on <host>; enter it with codeo shell <N>`.
- **`CODEO_LAUNCH=caller`.** Read only by `home-launch.sh start`: it prints `home-launch: left to the caller` on stderr and exits 3 before reading any configuration. `status` and `ping` ignore it. With the variable unset or any other value, `home-launch.sh` behaves as before, so `/codeo:init` in `codeo shell home` is unchanged.
- **The Ready gate is the only gate.** No call to `board.sh set`, no `--from backlog`, no reading of `board.statuses.backlog` remains in `codeo`.
- **`go` keeps its stdout parseable:** everything else it says (the init result text on failure, `codeo issue`'s output, lease notes, home-launch's lines) goes to stderr.
- **Unchanged on purpose:** `codeo home`, `shell`, `rm`, `list`, `open`, the worker refusal of `home`, `go`, `done` (before the keychain check), `done`'s four proofs, its never passing `--force` and its removal on the pool host that holds the container, `codeo rm`'s lack of a ledger record. `/codeo:cleanup`'s own removal command (`codeo rm {N}` in `.codeo/overlays/cleanup.md`) is not changed here; see *Not in this plan*.
- **Order of tasks:** launcher before overlays before pages; every task ends green on its own test files, the last on the whole suite.
- **Documentation moved:** `docs/quickstart.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `.devcontainer/codeo.1` (and the copy embedded in `codeo`), the `codeo` help text for `go`, `done`, `issue` and the `CODEO_HOME_CLONE` entry, `lib/issue-start.md` (path 3), and the two close and two init overlays. No wiki module is configured, so no wiki page moves.
- **Overlap.** #391, #417 and #427 are at `init` or `plan` with no footprint and no changed files, so there is nothing to compare; the engineer has said #391 (the pin-check gaps left by #344) does not touch `/codeo:close` or an overlay. The `skill` exclusive resource is not touched (no `skills/**` file and no `tests/*-skill.test.sh` file changes). No shared environment is configured: no task carries a lease marker, and none runs on the engineer's host.
- **Proof of done:** the `shell` suite has no single-test filter; each task's proof is `bash tests/run.sh <pattern>` (runs the test files whose name contains the pattern; exit 0 is a pass) and, after a code task, `bash scripts/containers.sh --check` exits 0. Task 9 ends with the whole suite: `bash tests/run.sh` exits 0, `bash scripts/containers.sh --check` exits 0 and `bash tools/man-embed.sh --check` exits 0.

## Review Focus

- A stopped home container: `go` and `done` start it (`docker start`), never rebuild it; proved by Task 1 (`exec` starts a stopped home) and Task 3.
- Standing in a host home checkout while the home container exists, no `CODEO_HOME_CLONE`: the container is used (Q1 order); Task 3.
- A card in `Backlog`, `none` or `unset`, and a board whose Ready is renamed: `go` stops at `board` with the right words, and neither `board.sh set` nor `claude` is called; Task 4.
- `home-launch.sh` answering exit 3 (no service), exit 1 (refused, or `already on <host>`), and exit 0 on a named host or a single unnamed host; `--sandbox` and a saved sandbox default never call it; Task 4.
- `/codeo:init` run by hand in `codeo shell home` with `CODEO_LAUNCH` unset still starts the container: Task 2 pins `home-launch.sh start` unchanged without the variable.
- A home container that belongs to another login, or a legacy `codeo-home` with no owner label: `exec` refuses through `owner_gate` before running anything; Task 1.
- `claude` signed out in the home container: `go` stops at `init` with claude's own message and the `codeo shell home` hint, writing nothing to the board; Task 4.

---

### Task 1: `codeo-container.sh exec home <command…>`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh` (rendered to `.devcontainer/codeo-container.sh`)
- Test: `tests/cmd-mode.test.sh`

**Interfaces:**
- Produces: `codeo-container.sh exec home <command> [<arg>…]` — runs `<command>` non-interactively in `/workspaces/codeo-home` of the caller's home container and exits with its status. Everything after `home` is passed through verbatim, including words that start with `-` (`bash -c …`, `claude -p …`), so `exec` is dispatched in `main` before the `--` rotation and the `wants_help` check. Usage `usage: codeo-container.sh … | exec home <command> [<arg>…]` (exit 2) for any first word but `home` or no command.

- [ ] **Step 1: Write the failing tests** in `tests/cmd-mode.test.sh`, as functions listed in its `cases=( … )` array, in the style of `shell_*`: `exec_runs_the_command_in_the_home_clone` (state running; `cm_run exec home bash -c 'echo hi'`; the calls are those of `shell home` up to `ensure_record`, then exactly `exec -i -w /workspaces/codeo-home codeo-tester-home bash -c echo hi`), `exec_passes_dash_arguments_verbatim` (`exec home claude -p /codeo:init` reaches docker as `… claude -p /codeo:init`, exit 0), `exec_starts_a_stopped_home` (state stopped → a `start codeo-tester-home` call before the `exec`), `exec_on_a_missing_home_names_the_command` (exit 1, one stderr line containing `no container codeo-tester-home: create it with 'bash codeo-container.sh home'`, no `exec` call), `exec_refuses_another_owners_home` (label owner `someone-else` → `owner_gate`'s refusal, no `exec` call), `exec_takes_only_home_and_a_command` (`exec`, `exec home`, `exec 5 true`, `exec issue true` exit 2 with the usage line and no docker call), `exec_returns_the_commands_status` (the stub's exec exits 7 → the script exits 7).
- [ ] **Step 2: Run to verify it fails.** `bash tests/cmd-mode.test.sh` → `FAIL exec_…: exited 2` (usage: `exec` is not a verb).
- [ ] **Step 3: Implement** `cmd_exec <args…>` in the template: `[[ $# -ge 2 && "$1" == home ]] || usage`; `ready_container home` (it starts a stopped container, runs `owner_gate`, ensures the host record); `shift`; `exec docker exec -i -w "/workspaces/$ready_folder" "$ready_name" "$@"` (no `-t`: the output is parsed). In `main`, the `case "$cmd"` that admits verbs gains `exec`, which calls `cmd_exec "$@"` straight away; extend `usage` and `help_text` with the verb and one line saying it is how `codeo go` and `codeo done` run the project's scripts in the home container.
- [ ] **Step 4: Run to verify it passes.** `bash scripts/containers.sh --force && bash tests/run.sh cmd-mode && bash tests/run.sh devcontainer` → exit 0.
- [ ] **Step 5: Commit.** `git add templates/containers/.devcontainer/codeo-container.sh .devcontainer/codeo-container.sh tests/cmd-mode.test.sh` · `git commit -m "feat(codeo): codeo-container.sh exec runs a command in the home container (#405)"`.

---

### Task 2: `home-launch.sh` — `CODEO_LAUNCH=caller` and a named host on the single-host path

**Files:**
- Modify: `.devcontainer/scripts/home-launch.sh`
- Test: `tests/home-launch.test.sh`

**Interfaces:**
- Produces: `CODEO_LAUNCH=caller home-launch.sh start <N> <branch>` → stderr `home-launch: left to the caller`, exit 3, before the serve directory or ssh is looked at (argument validation still runs first, so a bad word is still refused with exit 1). The single-host path (`client.conf`), on success, prints `home-launch: started on <host>` where `<host>` is the `host=` value, as the pool path already does with the pool name. `go` reads exactly this line.

- [ ] **Step 1: Write the failing tests** in `tests/home-launch.test.sh` (its existing ssh stub and serve-directory fixtures): `caller_launch_leaves_start_to_the_caller` (a working pool fixture and `CODEO_LAUNCH=caller`: exit 3, stderr exactly the line above, **no ssh call logged**), `caller_launch_does_not_touch_status_or_ping` (same env: `status 5` and `ping` behave as without it), `other_launch_values_change_nothing` (`CODEO_LAUNCH=x` and unset: `start` reaches ssh as before), `caller_launch_still_validates_words` (`start 0 b` exits 1 `refused`), `single_host_start_names_the_host` (a `client.conf` with `host=build1`: stdout ends `home-launch: started on build1`).
- [ ] **Step 2: Run to verify it fails.** `bash tests/home-launch.test.sh` → the first and last cases fail (`exit 0` / missing line).
- [ ] **Step 3: Implement** in `home-launch.sh`: after the `start)` argument checks and before `dir=…`, `if [[ "$verb" == start && "${CODEO_LAUNCH:-}" == caller ]]; then echo 'home-launch: left to the caller' >&2; exit 3; fi`; at the end of the single-host path, for `start`, `echo "home-launch: started on $host"` after the `serve: started` check. Document `CODEO_LAUNCH` in the script's help (`ENVIRONMENT`) and the exit-3 line of `EXIT STATUS`.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh home-launch && bash tests/run.sh host-launch` → exit 0.
- [ ] **Step 5: Commit.** `git add .devcontainer/scripts/home-launch.sh tests/home-launch.test.sh` · `git commit -m "feat(codeo): home-launch.sh leaves the start to the caller on request (#405)"`.

---

### Task 3: the home — `home_pick`, `home_exec` — and `codeo done` through it

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (rendered to `.devcontainer/codeo`)
- Modify: `tests/fixtures/codeo-command-lib.sh` (a container-mode setup)
- Test: `tests/codeo-command-go-done-serve.test.sh`

**Interfaces:**
- Produces, in `codeo`:
  - `home_pick` — sets `hm_mode` to `clone` or `container` and, for a clone, `hm_clone` (absolute path); returns 0, or returns 1 with `hm_err` set to the one-line reason (it never calls `die`, so `go` can word it as a `go:` step). Applies the **Home order** of Global Constraints. The container check is `docker ps -a --format '{{.Names}}'` for `$(container_name home)` or `codeo-home`.
  - `home_exec <command> [<arg>…]` — container mode: `(cd "$(home_dir)" && bash codeo-container.sh exec home "$@")` after `ensure_home`; clone mode: `(cd "$hm_clone" && "$@")`. Always `</dev/null` unless the caller redirects; the status is the command's.
  - `home_root` — prints the plugin root: `home_exec bash .devcontainer/scripts/codeo-root.sh` (the same words in both modes, run in the clone).
- Consumes: `container_name`, `ensure_home`, `home_dir`, `role.sh`, `codeo-root.sh` (all present).

- [ ] **Step 1: Write the failing tests.** In `tests/fixtures/codeo-command-lib.sh` add `done_container_setup <name>`: `done_setup`'s stubs, no `CODEO_HOME_CLONE`, a stub `docker` whose `ps -a` lists `codeo-alice-home` (file `docker_ps`), and a stub `codeo-container.sh` in the home that logs `codeo-container.sh <args>` and, for `exec home <cmd…>`, runs `cd "$d/clone" && "$@"` (so every plugin-root stub answers as in clone mode). In `tests/codeo-command-go-done-serve.test.sh`: `t_done_runs_in_the_home_container` (no clone variable, cwd not a clone: the calls are `docker ps …`, then `codeo-container.sh exec home bash .devcontainer/scripts/codeo-root.sh`, `exec home git fetch -q origin`, `exec home bash <root>/scripts/cleanup.sh prove 5`, then the removal as today (`codeo-container.sh`/`docker` rm path of `t_done_removes_when_every_proof_passes`), then `exec home bash <root>/scripts/cleanup.sh record 5` and `exec home bash <root>/scripts/intake.sh commit cleanup …`; exit 0, nothing run on the host's PATH `claude`), `t_done_precedence_explicit_clone_beats_the_container` (`CODEO_HOME_CLONE` set and the container listed → no `exec home`), `t_done_precedence_container_beats_the_current_directory` (cwd is a role-home clone, no variable, container listed → `exec home`), `t_done_uses_the_current_directory_without_a_container` (empty `docker_ps`, cwd a home clone → clone mode), `t_done_stopped_home_is_started_by_exec` (the stub logs the call; `done` itself runs no `docker start`), `t_done_without_any_home_says_what_to_run` (exit 1, stderr exactly the *nothing found* line for `done`, no cleanup call), `t_done_docker_down_falls_to_the_clone` (`docker ps` fails, cwd a home clone → clone mode), `t_done_legacy_home_name_is_found` (`codeo-home` listed).
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh codeo-command-go-done-serve` → the new cases fail (`is not a codeo home checkout`).
- [ ] **Step 3: Implement** `home_pick`, `home_exec`, `home_root` as above and change `cmd_done`: replace `clone=$(home_clone)` / `plugin_root` with `home_pick done` (on 1: `die "done: ${hm_err}"`) and `root=$(home_root)`; run `git fetch -q origin`, `cleanup.sh prove`, `cleanup.sh record` and `intake.sh commit cleanup` through `home_exec`. `home_clone` keeps validating an explicit or current-directory clone (its messages are unchanged); `plugin_root` is replaced by `home_root` (delete it if nothing else calls it).
- [ ] **Step 4: Run to verify it passes.** `bash scripts/containers.sh --force && bash tests/run.sh codeo-command` → exit 0 (the existing `t_done_*` cases pass unchanged: they set `CODEO_HOME_CLONE`).
- [ ] **Step 5: Commit.** `git add templates/containers/.devcontainer/codeo .devcontainer/codeo tests/fixtures/codeo-command-lib.sh tests/codeo-command-go-done-serve.test.sh` · `git commit -m "feat(codeo): codeo done runs in the home container when there is one (#405)"`.

---

### Task 4: `codeo go` — Ready only, lease notes, init without launch, the pool launch, the host line

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (rendered to `.devcontainer/codeo`)
- Test: `tests/codeo-command-go-done-serve.test.sh`

**Interfaces:**
- Consumes: `home_pick`, `home_exec`, `home_root` (Task 3); `home-launch.sh start` and `CODEO_LAUNCH` (Task 2); `codeo-container.sh exec` (Task 1).
- Produces: the `go` steps, in order: `keychain`, `home`, `branch`, `board`, `leases` (notes only, never a failure), `init`, `verify`, `container`. `go_start_container <N> <branch> <yes> <kind>` sets `go_host` and `go_name` (see Global Constraints for the stdout).

- [ ] **Step 1: Write the failing tests** (rewrite the cases that assumed the Backlog move, keep the rest):
  - Replace `t_go_runs_the_steps_in_order`: Ready card; calls in order `security …` (Darwin), `board.sh status 5`, `intake.sh lease list --tsv`, `claude -p /codeo:init #5 --approved … ` run as `env CODEO_LAUNCH=caller claude …` in the clone, then `home-launch.sh start 5 feat/5-x`, stdout exactly `container: codeo-alice-5`, `branch: feat/5-x`, `host: <name>` (the stub prints `home-launch: started on pool2`) → `host: pool2`.
  - Replace `t_go_none_and_unset_cards_are_set_to_ready`, `t_go_moves_the_card_only_from_backlog`, `t_go_custom_backlog_name_is_still_moved`, `t_go_refusal_names_the_configured_names` with `t_go_refuses_a_card_that_is_not_ready` (loop over `Backlog`, `none`, `unset`, `In progress`: exit 1, stderr exactly the *card not Ready* line with the right `<state>` words, calls contain no `board.sh set`, no `claude`, no `home-launch.sh`), `t_go_custom_ready_name_is_named_in_the_refusal` (`board.statuses.ready` = `Go` → `…not Go…`), `t_go_never_reads_the_backlog_name` (the `config.sh` stub logs no `*backlog*` query). Keep `t_go_ready_card_is_not_moved`, `t_go_honours_a_custom_ready_name`, `t_go_without_a_board_skips_the_move`.
  - `t_go_prints_lease_notes_on_stderr` (stub rows `held\tmigrations\t7\t…` and `waiting\tskill:close\t9\t…`, plus a row for issue 5 itself → exactly two `codeo: note:` lines, stdout still three lines), `t_go_lease_read_failure_is_one_note` (exit 1 from the stub → one `note: go: leases:` line, `go` succeeds).
  - `t_go_init_runs_without_launching` (the `claude` stub records `CODEO_LAUNCH` from its environment → `caller`), `t_go_starts_the_container_through_home_launch` (stdout `host:` from the stub's line), `t_go_exit_3_falls_back_to_codeo_issue` (stub exits 3 with `home-launch: no host answered` → that line on stderr, then `codeo-container.sh issue 5 feat/5-x`, `host: local`), `t_go_exit_1_stops_at_container` (stub exits 1 with `home-launch: refused: #5 is already on pool1 (…)` → `codeo: go: container: …` containing that reason and `the branch is pushed`, no `codeo issue`), `t_go_sandbox_never_calls_home_launch` (`--sandbox` and a saved `default` of `sandbox`: `codeo-sandbox.sh issue`, stdout `sandbox: codeo-5`, `host: local`), `t_go_passes_yes_to_issue_on_the_fallback`.
  - Container mode: `t_go_runs_in_the_home_container` (via `done_container_setup`: every board/lease/claude/launch call arrives as `codeo-container.sh exec home …`; no host `claude`, `jq` still the host's), `t_go_missing_claude_in_the_home_stops_at_home` (`exec home bash -c command -v claude` fails → `codeo: go: home: claude is not installed in the home container; run codeo home --rebuild`), `t_go_signed_out_claude_stops_at_init_with_the_hint` (`claude` stub exits 1 with `Please run /login` → the `init` line ends with it and the next line says `sign in with codeo shell home`).
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh codeo-command-go-done-serve` → the rewritten cases fail (`board.sh set` still called, no `host:` line, no `lease` call).
- [ ] **Step 3: Implement** in `cmd_go`:
  1. `home` step: `home_pick go` (on 1 `go_fail home "${hm_err}"`); `root=$(home_root)`; the `jq` check stays on the host; the `claude` check is `home_exec bash -c 'command -v claude'` (message above); create `home_dir` as today.
  2. `board` step: same board read through `home_exec bash "$root/scripts/board.sh" status`; read `board.statuses.ready` through `config.sh`; any status but Ready → `go_fail board` with the exact line (map `none`, `unset`); delete the backlog read, the `--from backlog` call and the exit-4 note.
  3. `leases` step: `home_exec bash "$root/scripts/intake.sh" lease list --tsv`; for each row `held|waiting<TAB>resource<TAB>issue<TAB>…` whose issue is not `N`, print the note on stderr.
  4. `init` step: the same headless command, run as `home_exec env CODEO_LAUNCH=caller claude -p "/codeo:init #$n --approved" --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash`; on a non-zero exit or an unsuccessful result, when the home is a container, add a final stderr line `codeo: go: init: if claude is signed out, sign in with codeo shell home`.
  5. `container` step: new `go_start_container` — sandbox kind (flag, else `saved_default`) → today's `codeo issue … --sandbox` call, `go_host=local`; container kind → run `home_exec bash .devcontainer/scripts/home-launch.sh start "$n" "$branch"` with stdout and stderr captured, stderr echoed to the caller's stderr; exit 0 → `go_host` from the `home-launch: started on <name>` line, `go_name=$(container_name "$n")`; exit 3 → today's `codeo issue` call (with `--yes` as given), `go_host=local`, `go_name=$(find_container "$n")`; any other status → `go_fail container` with the last `home-launch:` / `serve:` line and `the branch is pushed: retry with codeo issue <N> <branch>`.
  6. Print the three stdout lines.
- [ ] **Step 4: Run to verify it passes.** `bash scripts/containers.sh --force && bash tests/run.sh codeo-command` → exit 0.
- [ ] **Step 5: Commit.** `git add templates/containers/.devcontainer/codeo .devcontainer/codeo tests/codeo-command-go-done-serve.test.sh tests/fixtures/codeo-command-lib.sh` · `git commit -m "feat(codeo): codeo go starts only Ready issues in the home and schedules the container on the pool (#405)"`.

---

### Task 5: `codeo issue` says where it starts, and will not duplicate a pool host's container

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (rendered to `.devcontainer/codeo`)
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Consumes: `pool_holder <N> force`, `serve_role`, `ensure_home` (present). Produces: in `cmd_issue`, for the container kind only, after `ensure_home` and before the script runs.

- [ ] **Step 1: Write the failing tests** (pool stub from `pool_stub`): `t_issue_notes_the_local_start_on_a_controller` (`serve.conf` role controller, a non-empty `pool.conf` in the serve home → the note on stderr, `codeo-container.sh issue …` still runs), `t_issue_prints_no_note_without_a_pool` (no `pool.conf`, or role unconfigured → no note), `t_issue_prints_no_note_for_a_sandbox`, `t_issue_refuses_when_a_pool_host_holds_it` (`holder` answers `pool2` → exit 1, the `codeo: issue: #5's container is on pool2; enter it with codeo shell 5` line, no `codeo-container.sh` call), `t_issue_goes_on_when_no_host_holds_it` (`holder` exit 3 and exit 4 → local start), `t_issue_stops_when_a_host_does_not_answer` (`holder` exit 5 → its message, exit 1, as `shell` does).
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh codeo-command` → the note and refusal cases fail.
- [ ] **Step 3: Implement.** In `cmd_issue`, when `kind == container`: `pool_holder "$n" force`; if `holder_host != local`, `die "issue: #$n's container is on $holder_host; enter it with codeo shell $n"`; then, when `serve_role` is `controller` and `<serve home>/pool.conf` is a non-empty file (`${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}`), print the note on stderr. `--rebuild` keeps working on the local container (the holder check only refuses a *pool* holder).
- [ ] **Step 4: Run to verify it passes.** `bash scripts/containers.sh --force && bash tests/run.sh codeo-command` → exit 0.
- [ ] **Step 5: Commit.** `git add templates/containers/.devcontainer/codeo .devcontainer/codeo tests/codeo-command.test.sh` · `git commit -m "feat(codeo): codeo issue notes where it starts and refuses a pool host's issue (#405)"`.

---

### Task 6: the overlays — `codeo done` after a merge, the owner-named volume, the launch left to the caller

**Files:**
- Modify: `.codeo/overlays/close.md`, `templates/containers/.codeo/overlays/close.md`, `.codeo/overlays/init.md`, `templates/containers/.codeo/overlays/init.md`
- Test: `tests/close-removal.test.sh`, `tests/init-overlay.test.sh`

**Interfaces:** the close overlay's `## host-workflow` finished-close paragraphs (container lock and sandbox lock) print `codeo done <N>`; the init overlay's exit-3 bullet learns the `left to the caller` line.

- [ ] **Step 1: Write the failing tests.** `tests/close-removal.test.sh`: the finished-close paragraph of both files (project and template) contains `codeo done <N>` and no `codeo rm <N>`; the stash and abandon paragraphs still say `codeo rm <N>` and print no command after a finished close's wording; the volume rule is `codeo-<N>` **or** `^codeo-([a-z0-9][a-z0-9-]{0,23}-)?<N>$` with `<N>` the lock's issue — a table of locks run through the overlay's stated rule (a small `case` helper in the test mirroring the regex): `codeo-405` ✔, `codeo-kbajpai-405` ✔, `codeo-bob-4-405` ✔, `codeo-kbajpai-404` ✘, `codeo-home` ✘, `unknown` ✘; the paragraph says `codeo done` proves the issue finished, removes it and records the removal for `/codeo:cleanup`, and runs on the host. Keep every needle the file pins today (the `docker rm -f codeo-<N>` fallback sentence is not edited). `tests/init-overlay.test.sh`: both init overlays say that on `home-launch: left to the caller` nothing is printed for the engineer to run, the caller (`codeo go`) starts the container, and that exit 3's other lines are unchanged.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh close-removal && bash tests/run.sh init-overlay` → missing needles.
- [ ] **Step 3: Implement** the four overlay edits (project copy and template copy identical apart from names the template already substitutes).
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh close-removal && bash tests/run.sh init-overlay && bash tests/run.sh containers && bash tests/run.sh overlay` → exit 0.
- [ ] **Step 5: Commit.** `git add .codeo/overlays/close.md .codeo/overlays/init.md templates/containers/.codeo/overlays/close.md templates/containers/.codeo/overlays/init.md tests/close-removal.test.sh tests/init-overlay.test.sh` · `git commit -m "docs(codeo): close recommends codeo done; init leaves the launch to go (#405)"`.

---

### Task 7: the quick start, first workflow, home checkout page and the issue's start text

**Files:**
- Modify: `docs/quickstart.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `lib/issue-start.md`
- Test: `tests/quickstart.test.sh`, `tests/issue-start.test.sh`, `tests/links.test.sh`, `tests/readme.test.sh`

**What each page must say afterwards:**
- `docs/quickstart.md`: the six steps keep their numbers. Step 1's table drops the `claude` row; step 2 is `gh auth login` only; step 3 (*Install the plugins*) is removed and the later steps renumber (`Contents`, `Before you start` and the Mermaid flow follow); step 5 ends with `codeo shell home`, then `claude` and sign in once there (the container's `claude` and its plugins live on the home volume); step 6 is `/codeo:issue` in that shell, then `codeo go <N>`, `codeo shell <N>`, `codeo done <N>` run on the host with **no clone and no `CODEO_HOME_CLONE`**. The paragraph that says `go` and `done` need a host clone is replaced by one that says they run in the home container, start it when stopped, and stop with the *nothing found* line when there is none. A final section *A home checkout on the host instead* holds: install `claude` and the plugins on the host (`install.sh`), `git clone … ~/codeo-home`, `export CODEO_HOME_CLONE=~/codeo-home`, and that `CODEO_HOME_CLONE` always wins over the container; it links `home-checkout.md`. The *When something fails* table gains the *nothing found* line and *card not Ready* line with their fixes. The paragraph on setting up the host service stays, edited only where it says `/codeo:init` in the home container starts the container "itself" (now also: `codeo go` does, through the same pool).
- `docs/first-workflow.md`: `--approved` paragraph unchanged; *It names leases* now ends: `codeo go` prints the same lines as `codeo: note:` on stderr, so a successful `go` shows them; the section on starting says `codeo go <N>` needs only Docker and `codeo`.
- `docs/home-checkout.md`: states that the home container is the home environment, the host `codeo-home` clone is the fallback (explicit `CODEO_HOME_CLONE`, or the current directory with no home container), and gives the Q1 order as a short list.
- `lib/issue-start.md`: path 3 becomes `**One command from the host.** Run codeo go <N>. It needs only the codeo command and Docker: it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.` The sentence "Start only when the issue is Ready" stays.

- [ ] **Step 1: Write the failing tests.** `tests/quickstart.test.sh`: the guide has no `git clone … ~/codeo-home` and no `export CODEO_HOME_CLONE` before the heading *A home checkout on the host instead*; it has that heading, and the `claude` row is absent from the prerequisites table; the Contents table lists exactly the headings that exist (the test already walks it — extend it for the renumbered steps); every `codeo` command in code blocks is one `codeo help` knows (existing check). `tests/issue-start.test.sh`: the default section's path 3 contains `needs only the codeo command and Docker` and still `codeo go 302` after `fill`.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh quickstart && bash tests/run.sh issue-start` → new assertions fail.
- [ ] **Step 3: Implement** the four pages as described.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh quickstart && bash tests/run.sh issue-start && bash tests/run.sh links && bash tests/run.sh readme` → exit 0.
- [ ] **Step 5: Commit.** `git add docs/quickstart.md docs/first-workflow.md docs/home-checkout.md lib/issue-start.md tests/quickstart.test.sh tests/issue-start.test.sh` · `git commit -m "docs(codeo): the quick start is home-container-first (#405)"`.

---

### Task 8: the reference pages — README, setting-up, troubleshooting

**Files:**
- Modify: `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md`
- Test: `tests/readme.test.sh`, `tests/env-docs.test.sh`, `tests/links.test.sh`

**What each must say afterwards:**
- `.devcontainer/README.md` *Starting and finishing an issue with one command*: the intro says `go` and `done` run in the home container (clone only as the fallback, Q1 order), need `docker` and `jq` on the host and no `claude`; the Mermaid flowchart is replaced by this plan's (home pick, Ready-only board, leases, init with `CODEO_LAUNCH=caller`, launch through `home-launch.sh`); the seven-steps paragraph becomes eight (`leases` added) with the exact messages of Global Constraints; the *Backlog is moved to Ready* sentence and the *a card that go moved to Ready stays Ready* sentence are deleted; the printed output is the three lines; `codeo done`'s paragraph says the proofs and the record run in the home; `codeo issue`'s paragraph (*Starting an issue's container from the home container* or the `issue` command entry) gains the note and the refusal; `CODEO_HOME_CLONE` is described as the explicit fallback.
- `docs/setting-up.md` (lines on `codeo go`/`codeo done` run "from the home clone"): reworded to the home container, with the fallback.
- `docs/troubleshooting.md`: *A `codeo go` that stopped at the card* — symptom `the card of #<N> is <state>, not Ready; nothing started`, cause *`go` starts only Ready issues; it never moves a card*, fix *run /codeo:triage and mark it Ready*; *A `codeo go` whose headless init or verify failed* — cause drops the host `claude`/`jq` wording (the home container's `claude` must be signed in: `codeo shell home`, then `claude`); a new entry for `no home container and no home checkout`.

- [ ] **Step 1: Write the failing tests.** `tests/readme.test.sh`: the README's *one command* section names `codeo-<owner>-home`, `CODEO_LAUNCH`, `host:`, `leases` and the exact card-not-Ready words, and no longer contains `moved to Ready`; `docs/troubleshooting.md` contains `not Ready; nothing started` and not `not Ready or Backlog`; `docs/setting-up.md` has no `from the home clone` for `go`/`done`.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh readme` → the new assertions fail.
- [ ] **Step 3: Implement** the three pages.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh readme && bash tests/run.sh env-docs && bash tests/run.sh links` → exit 0.
- [ ] **Step 5: Commit.** `git add .devcontainer/README.md docs/setting-up.md docs/troubleshooting.md tests/readme.test.sh` · `git commit -m "docs(codeo): go and done in the home container, Ready only (#405)"`.

---

### Task 9: help text, man page, stamp, changelog, whole suite

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (help text, completion words if a verb changed, the `CODEO_HOME_CLONE` entry), `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest` (by the tools), `changelog.d/405.md`
- Test: `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/template-manifest.test.sh`, `tests/changelog.test.sh`

**Interfaces:** help and man text for `go` (steps, `host:` line, Ready only, runs in the home container), `done`, `issue` (the note and refusal), `CODEO_HOME_CLONE` ("the explicit fallback home checkout; without it `go` and `done` use the home container"); `changelog.d/405.md` in the format of `changelog.d/382.md` (`Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes — run containers.sh --force, and codeo update on every pool host (go reads home-launch.sh in the home container's clone: pull it there)`, then the bullets).

- [ ] **Step 1: Write the failing tests.** `tests/codeo-help.test.sh`: `codeo help go` mentions `home container`, `host:` and `Ready`, not `Backlog`; `codeo help done` mentions the home container; `codeo help issue` mentions `pool`; `codeo help` environment lists `CODEO_HOME_CLONE` with the new wording. `tests/codeo-command.test.sh`: the existing help needles at lines ~1290 still hold.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh codeo-help` → fails.
- [ ] **Step 3: Implement** the help and man edits; then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`; write `changelog.d/405.md`.
- [ ] **Step 4: Run the whole suite.** `bash tests/run.sh` → exit 0; `bash scripts/containers.sh --check` → exit 0; `bash tools/man-embed.sh --check` → exit 0; `bash tools/shellcheck.sh` → exit 0.
- [ ] **Step 5: Commit.** `git add -A templates .devcontainer docs changelog.d tests` (stage by name the files `git status` lists as changed by this task) · `git commit -m "docs(codeo): help, man page and changelog for the single home (#405)"`.

---

## Acceptance criteria → tasks

| Criterion | Task |
|---|---|
| `go` and `done` run in `codeo-<owner>-home` with no host clone and no host `claude` | 1, 3, 4 |
| Ready-only gate, `Backlog` / `none` / `unset` refused before `claude`, message names the state and `/codeo:triage` | 4 |
| Pool scheduling via `go`, host and container printed | 2, 4 |
| `$CODEO_HOME_CLONE` / home checkout fallback still works | 3, 4 |
| `/codeo:close` recommends `codeo done <N>` (and the owner-named volume now counts) | 6 |
| Quick start home-container-first | 7 |
| `containers.sh --check`, `man-embed.sh --check`, `tests/run.sh` pass; tests cover all of the above | 9 |

## Not in this plan

- `.codeo/overlays/cleanup.md`'s `removal-command` still prints `codeo rm {N}`, which records nothing in the cleanup ledger — the same two-paths problem the issue names for `/codeo:close`. Changing it touches `tests/cleanup-skill.test.sh`, which the `skill` exclusive resource covers, so it is left for its own issue.
- `codeo list` pool-aware (#383), `codeo open` (#379), `agy` and `claude` sign-in persistence (#358).
- Removing host `codeo-home` support.

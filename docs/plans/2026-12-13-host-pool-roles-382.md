# Enforce one controller and worker-only hosts in the pool — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo serve` and `codeo` know three machine roles (`unconfigured`, `controller`, `worker`), refuse every transition and controller-only command that would break a pool, and `codeo serve check` reports the role it finds (#382).

**Architecture:** A role is read from `serve.conf` (an explicit `role=` line, else the legacy shapes) by one small function, `machine_role`, written in each of the three scripts that need it (`codeo-serve.sh`, `codeo-pool.sh`, the `codeo` dispatcher), the way `valid_pool_name` already is. `install` writes `role=controller`, `authorize` writes `role=worker`; nothing rewrites a legacy file on read. Each verb checks the role first and refuses, exit 1, before it reads a key, asks `gh` or `docker`, or writes a byte. A worker's teardown (`deauthorize` of its last key, `uninstall`) removes `serve.conf` and `docker-config`, which is what returns it to `unconfigured`.

**Tech Stack:** bash 3.2 and BSD-compatible scripts, roff (the man page), Markdown with Mermaid, bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none; the issue (`.codeo/382/issue.md`) and the answers to Q1-Q4 in `.codeo/382/plan.md` are the design: Q1 a same-key rename is refused; Q2 a legacy file is read by what is still on the host; Q3 a stray second key on a controller is reported by `check`, never removed; Q4 no live task.

```mermaid
stateDiagram-v2
    [*] --> unconfigured
    unconfigured --> controller: serve install
    controller --> unconfigured: serve uninstall
    unconfigured --> worker: serve authorize (run by serve add)
    worker --> unconfigured: serve remove / deauthorize of its last key / serve uninstall
    controller --> controller: serve install (no change)
    worker --> worker: serve authorize, same key and name (no change)
```

## Global Constraints

- **Managed files.** `codeo-serve.sh`, `codeo-pool.sh`, `codeo` and `codeo.1` are edited in `templates/containers/.devcontainer/` only. `bash scripts/containers.sh --force` renders this repository's `.devcontainer/` copies, which the tests read; every code task runs it after its edit. The revision stamp is taken once, in Task 7 (`bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`; `CONTRIBUTING.md`). Until Task 7 `tests/template-manifest.test.sh` fails, so Tasks 1-6 are proved by their own test files and Task 7 by the whole suite.
- **Bash 3.2 and BSD.** No `${v,,}`, no associative arrays, no `readlink -f`, no GNU-only `sed`, `date`, `stat` or `sha256sum` flags; an empty array is expanded as `${a[@]+"${a[@]}"}`. Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- **Where a role is read.** The serve home is `${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}`, as in all three scripts today. `machine_role` prints `unconfigured`, `controller` or `worker`, by these rules, first match wins: no `serve.conf` → `unconfigured`; `role=controller` or `role=worker` → that; any other `role=` value is ignored; `kind=installed`, or a `serve.known_hosts` file → `controller`; `name=local` → `controller`; any other `name=` → `worker`; no name: `codeo-serve.sh` says `worker` when `authorized_keys` still holds a codeo-serve line of this serve home and `unconfigured` otherwise, while `codeo-pool.sh` and the dispatcher, which do not read `authorized_keys`, say `unconfigured`. The three copies carry the comment `Keep in step with` the other two. Nothing rewrites a legacy file on read; `check` is read-only.
- **What a file records.** `install` writes `role=controller` and keeps `kind=installed`; `authorize` writes `role=worker` and no `kind=`. `write_conf` takes the role as its eighth argument and writes `kind=installed` itself when the role is `controller`. The key order stays `repo_url container_script user port owner name`, then `role`, then `kind`, `path`, `docker_host`, `docker_config`.
- **Messages, exactly** (`serve: ` is the prefix of `codeo-serve.sh`, `pool: ` of `codeo-pool.sh`, `codeo: ` of the dispatcher; `<name>` is `unnamed` when the worker has none):
  - install on a worker: `this host is a worker (<name>) of another controller's pool: run codeo serve remove <name> on that controller, or codeo serve uninstall here, before codeo serve install`
  - authorize on a controller: `this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first`
  - authorize on a worker, another key: `this host is already a worker for another controller's key: run codeo serve remove <name> on that controller, or codeo serve uninstall here, first`
  - authorize on a worker, same key, other name: `this host is already in the pool as <name>: run codeo serve remove <name> on the controller first`
  - authorize with the name `local`: `bad name: local is reserved for the controller` (a worker called `local` would read as a controller)
  - deauthorize on a controller: `this host is the controller: deauthorize is for workers; run codeo serve uninstall to remove the service here`
  - uninstall on a worker, after `serve: uninstalled`, a second stdout line: `serve: this host was the worker <name>: if its controller is reachable, run codeo serve remove <name> there`
  - `add`, `remove`, `hosts` on a worker: `this host is a worker (<name>): run codeo serve <verb> on the controller`; `add`, `remove` on an unconfigured host: `this host is not a controller: run codeo serve install here first`; `hosts` on an unconfigured host is unchanged
  - `home`, `go`, `done` on a worker: `<command>: this host is a worker (<name>); run codeo <command> on the controller`
  - `check` prints `role: controller`, `role: worker (<name>)` or `role: unconfigured` on the line after `platform:`.
- **A refusal touches nothing**: no write to `authorized_keys`, `serve.conf`, `pool.conf`, `docker-config` or the volume, and no `docker`, `gh`, `ssh` or `security` call, proved in each refusing test by comparing the files byte for byte and `$calls` empty.
- **Unguarded on purpose:** `codeo issue`, `shell`, `rm`, `list`, `open`, and `codeo-pool.sh run`, `holder`, `sync`, which a worker needs for the forced-command key, for `codeo-pool.sh run` over ssh and for local debugging.
- **Order with #381.** The Docker and `gh` readiness checks of `serve check` are not written here. A worker's `check` still asks `gh` for the login match, as today.
- **Documentation moved:** `.devcontainer/README.md` (*A pool of hosts*, its command table, *Other things to know*, the `codeo home`/`go`/`done` paragraphs), `docs/troubleshooting.md`, `docs/uninstalling.md`, `docs/setting-up.md` (the host-service paragraphs, only if they call a pool host's `install` a step), the man page and the `codeo serve` and `codeo-serve.sh` help. Sentences written into a page say what the system does: no issue numbers, no "now", "no longer", "yet" or "still". No wiki module is configured. Changelog: the fragment `changelog.d/382.md`, never `CHANGELOG.md`.
- **The shared sentence.** The `codeo serve` help, the man page and the README each carry, after stripping backticks and roff font escapes and collapsing whitespace: `a pool has one controller; every other host is a worker, and add, remove, hosts, home, go and done run only on the controller`. Task 7's test pins it in all three.
- **Overlap.** #377, #364 and #372 are at `init` with no footprint and no changed files; none was asked about. #381 and #383 are not in flight. No shared environment is configured: no task carries a lease marker and none runs on the engineer's host. The `skill` exclusive resource is not touched.
- **Proof of done:** each task names its test file (the `shell` suite has no single-test filter; `bash tests/run.sh <pattern>` runs the files whose name contains the pattern, and exits 0 when they pass). Task 7 ends with the whole suite: `bash tests/run.sh` exits 0, then `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0.

## Review Focus

- A legacy `serve.conf` of each shape (`kind=installed`; `serve.known_hosts` only; `name=local` only; `name=<x>` only; no name with and without a key line): Task 1 proves each gets the role Global Constraints names, through the guards it triggers.
- A worker asked to `authorize` a second key, or its own key under a new name, or `install`: Task 1 proves `authorized_keys` and `serve.conf` are byte for byte what they were (the original bug deleted the controller's key).
- A worker torn down with no `gh` and no `docker` on `PATH`: Task 2 proves `uninstall` exits 0, leaves no `serve.conf` or `docker-config`, and a fresh `install` or `authorize` then works.
- A controller whose `authorized_keys` holds a second `codeo-serve` line (a machine that was installed and then authorized by another controller): Task 3 proves `check` fails and names the line count, and that nothing removes it.
- `codeo home`, `go` and `done` on a worker on macOS: Task 5 proves the refusal comes before `keychain_check`, so `security` is never called.
- A `role=` value the scripts do not know, and `serve.conf` with CRLF or a blank `role=`: Task 1 proves it is ignored and the legacy rules decide.

---

### Task 1: the role, and the install and authorize guards

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh` (`write_conf`, `cmd_install`, `cmd_authorize`, `help_text`)
- Test: `tests/serve.test.sh` (new cases beside `t_authorize_*`, registered in `cases=( … )`; four existing cases change, see Step 1)

**Interfaces:**
- Produces: `machine_role` → prints `unconfigured|controller|worker`, always exits 0; `machine_name` → prints `name=` or `unnamed`; `our_line_count` → prints how many authorized_keys lines `our_line` accepts; `write_conf <home> <repo_url> <container_script> <user> <port> <name> <owner> <role>` where `<role>` is `controller` or `worker`.

- [ ] **Step 1: Failing tests** in `tests/serve.test.sh` through `inst_reset`, `inst` and `verb`. Add a helper `worker_fixture <name> <blob>` that writes `owner=tester`, `name=<name>`, `role=worker` to `$scratch/ihome/serve.conf` and one `restrict,command="CODEO_SERVE_HOME=$scratch/ihome bash $serve request" ssh-ed25519 <blob> codeo-serve` line to `$scratch/ssh/authorized_keys` (the line `add_key_line` writes). New cases, each asserting exit status, the exact message of Global Constraints, `$calls` empty and both files byte for byte unchanged: `t_install_refuses_on_a_worker`; `t_authorize_refuses_on_a_controller` (after `inst install`); `t_authorize_refuses_another_key_on_a_worker`; `t_authorize_refuses_a_rename_on_a_worker` (same key, other name); `t_authorize_same_key_and_name_on_a_worker_changes_nothing`; `t_authorize_repairs_an_unnamed_worker` (legacy file with no name but the key line: same key succeeds and records `name=`); `t_authorize_refuses_the_name_local`; `t_install_writes_role_controller` (`role=controller` and `kind=installed`); `t_authorize_writes_role_worker` (`role=worker`, no `kind=`); `t_legacy_serve_conf_shapes_get_their_role` (for each shape in Review Focus, `authorize` is refused for the three controller shapes, `install` is refused for the two worker shapes, and both go ahead for `no name, no key line`); `t_an_unknown_role_value_is_ignored`. Four existing cases change: `t_authorize_keeps_the_recorded_login`, `t_authorize_accepts_the_login_it_records` and `t_authorize_refuses_a_different_login` drop `name=local` from their fixture (it is a controller now); `t_install_records_kind_installed` loses its trailing `authorize` (it is refused on a controller; the new refusal case covers it).
- [ ] **Step 2: Run** `bash tests/run.sh serve`. Expected: FAIL on every new case and on the changed ones.
- [ ] **Step 3: Implement** in the template: `machine_role`, `machine_name` and `our_line_count` beside `has_line` (rules and the comment `Keep in step with` in Global Constraints); `write_conf` writes `role=` and `kind=installed` for `controller`, `cmd_install` and `cmd_authorize` pass the role. `cmd_install` calls `machine_role` before `init_names` and dies with the install message on `worker`. `cmd_authorize` checks the role after its argument checks and `need_platform` and before it reads the host key, `gh` or `docker`: `controller` → refusal; `worker` → if `has_key_line` for the sent key, the recorded name must be empty or equal to `<name>` (else the rename message), and if it is not that key and `our_line_count` is above 0, the other-key message; the name `local` is refused with the other bad-name checks. `help_text` lists the roles under DESCRIPTION in two lines.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh serve` exits 0.
- [ ] **Step 5: Commit** the template, its rendered copy and the test, staged by name: `feat: serve install and authorize refuse the wrong role (#382)`.

### Task 2: deauthorize and uninstall return a worker to unconfigured

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_deauthorize`, `forget_name` (removed with its one caller), `cmd_uninstall`)
- Test: `tests/serve.test.sh`

**Interfaces:**
- Consumes: `machine_role`, `machine_name`, `our_line_count` from Task 1.

- [ ] **Step 1: Failing tests:** `t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured` (the key line, `serve.conf` and `docker-config/config.json` are gone, the other lines of `authorized_keys` stay, and `authorize` of a new key then succeeds); `t_deauthorize_keeps_a_worker_that_holds_another_key` (a second codeo-serve line written by hand in the test: the first key goes, `serve.conf` stays); `t_deauthorize_refuses_on_a_controller` (message, nothing touched); `t_deauthorize_on_an_unconfigured_host_succeeds_and_touches_nothing`; `t_uninstall_on_a_worker_needs_neither_gh_nor_docker` (the `verb` run with `run_path` from `tests/fixtures/path-without.sh` hiding `gh` and `docker`, as `tests/serve.test.sh` already does near line 1612; exit 0, stdout is `serve: uninstalled` then the reminder line, every codeo-serve line, `serve.conf` and `docker-config` gone, `$calls` empty); `t_uninstall_on_a_controller_is_unchanged` (the existing uninstall cases stay green). Existing `t_deauthorize_forgets_the_pool_name` now expects `serve.conf` gone; `t_deauthorize_removes_only_that_key` writes its second key line by hand instead of a second `authorize`.
- [ ] **Step 2: Run** `bash tests/run.sh serve`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement.** `cmd_deauthorize`: `controller` → refusal; `unconfigured` → print `serve: deauthorized` and touch nothing; `worker` → `drop_line "$1" "$2"`, then when `our_line_count` is 0 remove `serve.conf`, `docker-config/config.json` and the then-empty `docker-config` directory (`rmdir … 2>/dev/null || true`). `cmd_uninstall`: after `need_platform`, a `worker` takes a branch that runs `drop_line`, removes the same three things, prints `serve: uninstalled` and the reminder line, and returns before `init_names`; `controller` and `unconfigured` run the existing body unchanged.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh serve` exits 0.
- [ ] **Step 5: Commit** staged by name: `feat: a worker returns to unconfigured through deauthorize or uninstall (#382)`.

### Task 3: serve check reports the role

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_check`)
- Test: `tests/serve.test.sh`

- [ ] **Step 1: Failing tests:** `t_check_on_a_healthy_worker` (`worker_fixture` plus the stub `gh` login equal to `owner=`: stdout holds `role: worker (box1)` on the line after `platform:`, exit 0, and `$calls` has no `docker volume`, no `docker run` and no `docker inspect`); `t_check_on_a_worker_without_a_name` (fails, names `serve.conf name: missing; run codeo serve add from the controller`); `t_check_on_a_worker_with_another_login` (fails with the worker wording `… run codeo serve uninstall here, then codeo serve add from the controller`); `t_check_on_a_controller_prints_its_role_and_keeps_every_check` (after `inst install`: `role: controller`, the volume and home-container lines as before); `t_check_on_an_unconfigured_host` (`role: unconfigured`, exit 1); `t_check_reports_a_second_codeo_serve_line_on_a_controller` (a second line written by hand: exit 1 and `authorized_keys line: present, and 1 other codeo-serve line(s): another controller's key; delete it from authorized_keys by hand`, and `authorized_keys` unchanged). The assertions in `t_two_projects_do_not_break_each_other` and `t_check_prints_platform` that pin the line after `platform:` take the new `role:` line.
- [ ] **Step 2: Run** `bash tests/run.sh serve`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement** in `cmd_check`: after the `platform:` line print the role line; `has_line` result prints the extra-lines wording when `our_line_count` is above 1 and a controller, and sets failure; a worker runs the key-line, `serve.conf`, name and login checks and skips the volume and home-container checks; the login-mismatch and no-login messages take the worker wording when the role is `worker`.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh serve` exits 0.
- [ ] **Step 5: Commit** staged by name: `feat: serve check is role-aware (#382)`.

### Task 4: add, remove and hosts run only on the controller

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-pool.sh` (`machine_role`, `machine_name`, `need_controller`, `local_entry`, `cmd_add`, `cmd_remove`, `cmd_hosts`, `help_text`)
- Test: `tests/codeo-pool.test.sh`

**Interfaces:**
- Produces: `need_controller <verb>`: dies with the pool messages of Global Constraints unless the role is `controller`; for `hosts`, an `unconfigured` host passes (its output is unchanged). `local_entry` prints the local line exactly when `machine_role` is `controller`.

- [ ] **Step 1: Failing tests** (`reset` writes a controller; a worker is `printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=box\nrole=worker\n'`): `t_add_remove_and_hosts_refuse_on_a_worker` (each exits 1 with its message, `pool.conf`, `pool.known_hosts` and `serve.conf` unchanged, `$POOL_CALLS` empty); `t_add_and_remove_refuse_on_an_unconfigured_host` (no `serve.conf`); `t_hosts_on_an_unconfigured_host_lists_the_pool_only` (the existing no-`serve.conf` cases stay green). `t_an_authorize_only_machine_has_no_local_entry` is rewritten: a legacy worker file (`name=box`, no `kind`, no `serve.known_hosts`) now makes `hosts` refuse, and the `kind=installed` half stays as the controller case.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-pool`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement** `machine_role` and `machine_name` as in Global Constraints (conf-only), `need_controller` as the first statement of `cmd_add`, `cmd_remove` and `cmd_hosts`, and `local_entry` as `[[ $(machine_role) == controller ]] || return 0` in place of its `kind` test. `help_text` names the controller-only rule in one line.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-pool` exits 0.
- [ ] **Step 5: Commit** staged by name: `feat: pool add, remove and hosts refuse on a worker (#382)`.

### Task 5: home, go and done run only on the controller

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`serve_role`, `need_not_worker`, `cmd_home`, `cmd_go`, `cmd_done`)
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Produces: `need_not_worker <command>`: reads `${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}/serve.conf` with the conf-only rules and dies with the dispatcher message when the role is `worker`; `unconfigured` and `controller` pass.

- [ ] **Step 1: Failing tests** (`cm_setup`, `cm_run`, `cm_keychain`, `cm_home` as the file's other cases use them; a worker `serve.conf` goes in `$cm_home`): `t_home_go_and_done_refuse_on_a_worker` (each exits 1 with its message, `expect_no_script`, no download, and under `cm_keychain` with `Darwin` the stub `security` is not called); `t_home_go_and_done_go_on_on_a_controller_and_an_unconfigured_host` (the existing home, go and done cases already cover unconfigured; add one with a controller `serve.conf` whose `kind=installed`); `t_a_worker_still_runs_issue_shell_and_rm` (none of the three prints the worker message); `t_serve_home_beats_codeo_home_for_the_role` (`CODEO_SERVE_HOME` names a worker home while `CODEO_HOME` has none).
- [ ] **Step 2: Run** `bash tests/run.sh codeo-command`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement** `serve_role` (conf-only `machine_role`, the same comment) and `need_not_worker`; call it first in `cmd_home` (before `ensure_home`), in `cmd_go` and in `cmd_done` (before `keychain_check`).
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command` exits 0.
- [ ] **Step 5: Commit** staged by name: `feat: codeo home, go and done refuse on a worker (#382)`.

### Task 6: the pages say what each role does

**Files:**
- Modify: `.devcontainer/README.md`, `docs/troubleshooting.md`, `docs/uninstalling.md`, `docs/setting-up.md` (only if Step 1 finds a sentence that needs it)
- Create: `changelog.d/382.md`

- [ ] **Step 1: Read** the code as Tasks 1-5 wrote it and each section below, so every sentence is true to it; `grep -n "serve install\|authorize" docs/setting-up.md docs/quickstart.md` for any sentence that calls `install` a step for a pool host.
- [ ] **Step 2: Edit `.devcontainer/README.md`.** *A pool of hosts*: a short *Roles* paragraph and the state diagram of the Architecture section (Mermaid, copied as is), the shared sentence, and a three-row table (`unconfigured`, `controller`, `worker`: what it owns, which commands run). The command table marks `add`, `remove` and `hosts` as controller-only and says what each does on a worker and on an unconfigured host. *Other things to know*: the first two bullets (an `install` on an authorized machine; a machine that is both) are replaced by what the system does now: `install` on a worker and `authorize` on a controller are refused and name the way out, a worker's own key is the only one `authorize` accepts again, and `check` reports a second `codeo-serve` line on a controller with the line to delete by hand; the `uninstall` bullet gains the worker case (no `gh` or Docker needed, `serve.conf` and `docker-config` removed, the reminder to run `remove`). The paragraphs that describe `codeo home`, `go` and `done` say they run on the controller. The `check` description lists the `role:` line and what a worker is not asked for.
- [ ] **Step 3: Edit `docs/troubleshooting.md`:** two entries in the page's Symptom, Cause, Fix form, one for `serve: this host is a worker …` / `serve: this host is the controller …` (the install, authorize and deauthorize refusals) and one for `codeo: home|go|done: this host is a worker …` and `pool: this host is a worker …`; `docs/uninstalling.md`: the pool-hosts bullet says a worker that cannot reach its controller is cleaned with `codeo serve uninstall` on the worker. `docs/setting-up.md`: only the sentence Step 1 found, if any.
- [ ] **Step 4: Create `changelog.d/382.md`** in the form of `changelog.d/371.md`: `Config schema: unchanged`, `Shared state: serve.conf gains role=controller or role=worker; older files are read as before`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files, and codeo update on every pool host`, then one bullet naming the three roles, the refusals and the role-aware `check`.
- [ ] **Step 5: Proof.** `bash tests/run.sh changelog` exits 0; `tr -d '`' <.devcontainer/README.md | grep -c 'a pool has one controller'` prints `1`; `grep -c 'authorize.*machine that was only authorized' .devcontainer/README.md` prints `0`.
- [ ] **Step 6: Commit** staged by name: `docs: the pool roles in the README, troubleshooting and uninstalling (#382)`.

### Task 7: the man page and help, the shared sentence, the stamp

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo` (the `serve`, `home`, `go`, `done` help text), `templates/containers.manifest`
- Test: `tests/codeo-help.test.sh`

- [ ] **Step 1: Failing test** `case_serve_roles_sentence_is_the_same_everywhere` in `tests/codeo-help.test.sh`, beside `case_serve_login_sentence_is_the_same_everywhere` and with the same normaliser: the sentence of Global Constraints is in `codeo help serve`, in the man page and in the README; the help of `home`, `go` and `done` each says `controller`.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-help`. Expected: FAIL naming the man page or the help.
- [ ] **Step 3: Edit** the `codeo serve` help (DESCRIPTION: the sentence, `check` printing `role:`, `uninstall` on a worker, `add`/`remove`/`hosts` on the controller), the `home`, `go` and `done` help (one sentence each: they run on the controller), and the man page at the same places in roff, its words in font escapes as the neighbours do.
- [ ] **Step 4: Embed, stamp, render.** In this order: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 5: Proof.** `bash tests/run.sh` exits 0; `bash scripts/containers.sh --check` exits 0; `bash tools/man-embed.sh --check` exits 0.
- [ ] **Step 6: Commit** staged by name: the template man page, `codeo`, the manifest, the rendered copies and the test: `docs: the man page and help say what each pool role runs (#382)`.

---

## Round 2 — after the send-back from `qc.md` round 4

> Appended to this plan after QC round 4 (F22 blocking). Tasks 1-7 are built and stay as they are; these three tasks change what they built. Decisions: Q9 (a) and Q10 (a) in `.codeo/382/plan.md`.

**Goal:** a controller whose `serve.conf` lacks a name (installed before the pool existed, or whose first `install` died after writing the key) is neither refused as a worker nor left holding a private key by `uninstall`; and three statements round 4 found untrue are corrected.

**Architecture:** the reading in `machine_role` does not change: a `codeo-serve` key line with no name and no `serve.known_hosts` is still `worker (unnamed)` (reading it as `unconfigured` would let `install` drop a real controller's key). What changes is what `install`, `uninstall` and `check` do on that host, and when `install` writes `serve.conf`. The one signal that separates a half-installed or pre-pool controller from a worker whose record was lost is the private key on the `codeo-serve-<owner>` volume (`has_volume`): a controller has it, a worker never does.

```mermaid
flowchart TD
    A[serve install, role = worker] --> B{serve.conf has a name?}
    B -- yes --> R1[refuse: run codeo serve remove NAME on the controller, or uninstall here]
    B -- no, unnamed --> C{docker answers and has_volume?}
    C -- yes --> D[a controller: complete the install, write role=controller and name=local]
    C -- no --> R2[refuse: run codeo serve uninstall here, then codeo serve install]
```

**Global Constraints (unchanged, restated where they bind):** bash 3.2 and BSD (no `sed -i`, `readlink -f`, `${v,,}`; no `grep -q` after a pipe in tests); edit only `templates/containers/.devcontainer/{codeo-serve.sh,codeo-pool.sh,codeo,codeo.1}` and render with `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`; pages in present tense with no issue numbers and none of "now", "no longer", "yet", "still"; `codeo-pool.sh` and the `codeo` dispatcher keep reading `serve.conf` alone (a nameless host is `unconfigured` to them). No invariants file; no shared environment; no wiki module.

**Review Focus (tests that pin each):**
- a controller installed before the pool (conf with `repo_url`, `container_script`, `user`, `port`, `owner`; one key line; the volume holding the key; no `name`, `kind` or `serve.known_hosts`): `install` completes and writes `role=controller`, `name=local`; it does not refuse.
- the same host with no volume (or no docker): `install` refuses and the message works when followed.
- `uninstall` on an unnamed worker with a volume removes the key line, `serve.conf` and the volume; with no docker or no `gh` it exits 0 and says the volume was not checked.
- an `install` that dies between the key line and `serve.conf` (a docker context host `ssh://me@box` that `write_conf` rejects) leaves nothing a second `install` cannot repair.
- a named worker's `install` and `uninstall` are unchanged.

### Task 8: install writes `serve.conf` first, and completes an unnamed host that holds the key

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_install`, about lines 836-885), then the rendered `.devcontainer/codeo-serve.sh`
- Test: `tests/serve.test.sh`

**Interfaces:**
- Consumes: `machine_role`, `machine_name`, `conf_value name`, `init_names`, `has_line`, `has_volume`, `write_conf <home_d> <repo_url> <container_script> <user> <port> local <owner> controller`.
- Produces: `cmd_install` behaviour: (1) `write_conf ... local "$(owner_raw)" controller` and the `serve.known_hosts` write move to just after `conf_inputs`, before the `has_line && has_volume` block, so `serve.conf` with `role=controller` exists before the volume and the key line; (2) a role of `worker` with `conf_value name` non-empty still dies first, exactly as today; (3) a role of `worker` with no name goes on to `command -v docker`, `init_names` and `choose_image`, then, before `read_hostkey`: when docker is missing or `has_volume` fails it dies with `this host holds a codeo-serve key and no record of its pool: run codeo serve uninstall here, then codeo serve install`; when `has_volume` succeeds it carries on as a controller (the install is already complete, so the existing `has_line && has_volume` branch prints `serve: already installed`).

- [ ] **Step 1: Write the failing tests** in `tests/serve.test.sh`, registered in the run list beside `t_authorize_repairs_an_unnamed_worker`:
  - `t_install_completes_a_pre_pool_controller`: scratch host with the key line, a stub docker whose volume holds `client.conf` and `id_ed25519`, and a `serve.conf` of only `repo_url`, `container_script`, `user`, `port`, `owner`; `install` exits 0, prints `serve: already installed`, and `serve.conf` then holds `role=controller` and `name=local`.
  - `t_install_refuses_an_unnamed_host_without_the_key_volume`: the same host with no volume; `install` exits 1 with the message above, and `authorized_keys` and `serve.conf` are byte-identical afterwards.
  - `t_a_half_done_install_is_repaired_by_the_next_install`: stub `docker context` to answer `ssh://me@box` so `write_conf` dies on the first run; assert `authorized_keys` has no key line and no volume write happened (the conf is written first); then a second `install` with the default context exits 0 and `check` prints `role: controller`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve`. Expected: the three tests fail (the first two with the old `run codeo serve remove unnamed` refusal).
- [ ] **Step 3: Implement** the `cmd_install` changes above in the template; the unnamed-worker volume check is one `if` after `choose_image`. Update the "keep in step" comment of `machine_role` where it says an unnamed worker is refused by `install`.
- [ ] **Step 4: Render and prove.** Run: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash tests/run.sh serve`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** the template, the rendered copy, the stamp files and the test, staged by name.

### Task 9: uninstall and check on an unnamed worker

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_uninstall` about line 1006, `cmd_check` about line 1049), the rendered copy
- Test: `tests/serve.test.sh`

**Interfaces:**
- Consumes: `machine_role`, `machine_name`, `conf_value name`, `drop_line`, `forget_worker`, `init_names`, `volume_exists`, `choose_image`, `empty_script`.
- Produces: `cmd_uninstall` branches on `worker` *with* a name only (today's worker branch, unchanged). An unnamed worker takes the controller path after `drop_line` and `forget_worker`, with `init_names` probed first as `(init_names) >/dev/null 2>&1`: when the probe fails (no `gh` login) it prints `serve: gh gave no login; the volume was not checked` and `serve: uninstalled`, exit 0; when it passes `init_names` runs for real and the existing docker and volume lines follow. `cmd_check` on an unnamed worker prints `serve.conf name: missing; run codeo serve uninstall here, then codeo serve install` (the name branch with a name keeps its remove-then-add text).

- [ ] **Step 1: Write the failing tests:**
  - `t_uninstall_on_an_unnamed_worker_removes_the_volume`: key line, conf without name, stub volume present; `uninstall` exits 0, the key line and `serve.conf` are gone, and the stub records `docker volume rm`.
  - `t_uninstall_on_an_unnamed_worker_needs_neither_gh_nor_docker`: with `gh` failing and `docker` absent from `PATH`, `uninstall` exits 0, the key line and `serve.conf` are gone, and the output says the volume was not checked.
  - `t_check_on_an_unnamed_worker_gives_advice_that_works`: `check` prints the new name line and exits 1; following it (`uninstall` then `install`) leaves `check` printing `role: controller`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve`. Expected: the three fail (the volume is untouched; the old advice is printed).
- [ ] **Step 3: Implement** in the template as above.
- [ ] **Step 4: Render and prove.** Run: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash tests/run.sh serve`. Expected: `all cases passed`.
- [ ] **Step 5: Commit**, staged by name.

### Task 10: the pages and messages round 4 found untrue

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_remove` warning, about line 469), `.devcontainer/README.md` (the roles table about line 440, the missing-`serve.conf` sentence about line 424, the login-mismatch line about line 379, the install-on-a-worker bullet about line 529), `docs/troubleshooting.md` and `docs/uninstalling.md` where they describe a host reading `worker (unnamed)`, `docs/quickstart.md` only if it repeats the old advice; the rendered copy of `codeo-pool.sh`
- Test: `tests/codeo-pool.test.sh`

**Interfaces:**
- Produces: the warning reads `pool: warning: $u@$a did not take the removal (it did not answer, or refused it); the entry is removed here, so run this there: codeo serve deauthorize $pk_type $pk_blob`. The README lists no `sync` among the controller's `serve` commands. Its missing-`serve.conf` sentence says only `install`, `authorize`, `uninstall` and `check` read such a host by its `authorized_keys` line, and `add`, `remove`, `hosts`, `home`, `go` and `done` read it as unconfigured. Its login-mismatch line gives the worker's advice (`codeo serve uninstall` there, then `remove <name>` and `add` on the controller) beside the controller's. A host that reads `worker (unnamed)` is described as completed by `install` when the volume holds the key, else cleaned by `uninstall`.

- [ ] **Step 1: Write the failing test** `t_remove_warns_that_the_host_did_not_take_the_removal` in `tests/codeo-pool.test.sh`: a stub `ssh` that exits 1 for `deauthorize`; `remove <name>` exits 0 and stderr holds `did not take the removal`.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh codeo-pool`. Expected: FAIL on the old `did not answer` text.
- [ ] **Step 3: Implement** the message, then edit each page as above.
- [ ] **Step 4: Render and prove.** Run: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash tests/run.sh codeo-pool`; then `bash tests/run.sh serve`, `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check`. Expected: `all cases passed` and exit 0 each. Also run `grep -nE '\\b(now|no longer|yet|still)\\b|#[0-9]+' ` over the added lines of the pages: no output.
- [ ] **Step 5: Commit**, staged by name; the stamp files change in each task.

**Not in this round (left to triage):** a command that removes one foreign key from a controller (F23's other half, F17), a worker `check` that works without `gh` (F26), and the reading of a legacy `name=box1` with a stale `serve.known_hosts` (F17).

**Self-review.** Spec coverage: F22 (a, b, uninstall, check, pages) → Tasks 8-10; F23 message, F24, F25 → Task 10. Names used across tasks (`has_volume`, `machine_name`, `forget_worker`, `init_names`) are the ones in `codeo-serve.sh`.

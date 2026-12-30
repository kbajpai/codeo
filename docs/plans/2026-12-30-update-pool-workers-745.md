# Update pool workers from the controller (#745) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo update` on a pool controller also updates every worker, and `codeo update --host <name>` updates one machine.

**Architecture:** After its own update, the controller runs each worker's own `codeo update --version <tag>` over the engineer's SSH login, one worker at a time, and reports one line per worker. Each worker downloads and verifies the release itself; no file and no token is sent.

**Tech Stack:** bash (3.2-safe), ssh, the stubbed-host tests in `tests/fixtures/codeo-command-lib.sh`.

**Spec:** issue #745 and `.codeo/745/plan.md` (Q1-Q5 and Notes).

## Decision

```mermaid
sequenceDiagram
    participant C as controller
    participant W as worker (each, in pool.conf order)
    C->>C: validate --host (before any fetch or SSH)
    C->>C: own update or --check, to <tag>
    C->>W: codeo serve env
    C->>W: codeo --version
    C->>W: codeo update --version <tag> -q [--cli-only] [--check]
    W-->>C: exit 0 / 100 / failure
    C->>C: one line per worker, summary, exit status
```

- **Chosen:** run the worker's own updater. Verification, atomic swap, rollback, completions, plugin and home sync are reused, and a worker on an older release needs no new option.
- **Rejected:** `scp` the verified files. It needs a second swap and rollback path and guesses the worker's install paths.
- **Rejected:** workers in parallel. Output would interleave; a pool is a few machines.
- **Consequence:** each worker needs its own network and, for a private repository, its own token. Revisit parallel runs if pools grow large.

## Global Constraints

- Edit `templates/containers/.devcontainer/codeo` and `codeo.1`, never the copies in `.devcontainer/`. After every template edit: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`. Commit the templates, `templates/containers.manifest` and the copies together.
- `codeo` runs under bash 3.2: no associative arrays in new code, `${a[@]+"${a[@]}"}` for possibly empty arrays.
- SSH options, verbatim: `-o BatchMode=yes -o ConnectTimeout=5 -o ForwardAgent=no -o ClearAllForwardings=yes`, `-p <port>`, `-- <user>@<address>`, stdin `/dev/null`.
- Remote command, verbatim shape: `bash -lc 'PATH=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH; export PATH; <command>'` (`$HOME` and `$PATH` expand on the worker).
- Workers are updated only when `serve_role` is `controller`. The controller's GitHub token is never sent.
- `--check` writes nothing on any machine.
- Each worker update is limited to 300 s (`timeout --foreground` or `gtimeout --foreground`, so Ctrl-C still reaches ssh; unlimited when neither exists).
- No invariants document and no shared environment: no lease, every task is proved in this checkout.
- Documentation moved: `codeo.1`, `codeo help update`, `docs/updating.md`, `.devcontainer/README.md` (Task 4).

## Review Focus

- A `pool.conf` entry that points back at the controller: it must not recurse (Task 1, `CODEO_UPDATE_REMOTE=1`).
- A worker whose stderr holds terminal control characters: they are stripped before printing (Task 1).
- A login banner or unknown line in `codeo serve env` output: ignored, never put into the remote command (Task 1).
- `CODEO_RAW_URL` set on the controller: workers are left alone with a note; `--host <worker>` refuses (Tasks 1, 2).
- A controller with workers but no `ssh` program: says the workers were not updated and exits 1 (Task 1).

---

### Task 1: A plain update on the controller updates the workers

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_drift_summary`, `cmd_update`, new `upd_*` functions beside them)
- Create: `tests/codeo-command-update-3.test.sh` (same header, sourcing and `cases=( )` runner as `codeo-command-update-2.test.sh`)
- Modify: `tests/codeo-command-update-2.test.sh` (`t_update_syncs_home_clone_and_reports_worker_drift`, `t_update_drift_validates_pool_conf_and_hardens_ssh`)

**Interfaces — produces:**
- `upd_pool_entries` — prints `name user address port` for each valid `pool.conf` line; an invalid one gets `upd_note "skipping invalid pool.conf entry"` (the checks now inside `upd_drift_summary`, moved here).
- `upd_remote <user> <address> <port> <command> <limit-seconds|"">` — runs the remote command shape above; returns ssh's status.
- `upd_worker_env <user> <address> <port>` — prints the `PATH=… DOCKER_HOST=… DOCKER_CONFIG=…` prefix from the worker's `codeo serve env`, each value checked by the same patterns as `valid_conf_path` / `valid_conf_setting` in `codeo-pool.sh`; other lines ignored.
- `upd_worker <name> <user> <address> <port> <tag>` — sets `upd_worker_state` to `updated`, `current`, `would` or `failed` and prints its line.
- `upd_workers <tag> <entries>` — loops over `upd_worker`; sets `upd_workers_failed` and `upd_workers_would` (0 or 1); prints the summary when there is more than one entry.
- `upd_exit_status <local-status>` — 1 if any worker failed or local is 1; else 100 if local is 100 or a worker would change; else 0.

Behaviour of `upd_worker`: read `codeo --version` first; then `CODEO_UPDATE_REMOTE=1 codeo update --version <tag> -q`, plus `--cli-only` and `--check` when the controller has them. Lines, with `<old>` the version read:

- success, `<old>` differs: `w1: codeo v<old> → <tag>`
- success, same: `w1: already <tag>`
- failure (stderr, shown even under `-q`): `w1: failed: <reason>`, then the worker's stderr lines prefixed `  w1: `. Reason: ssh 255 `could not connect`, 127 `codeo not found on its PATH`, 124 `timed out after 300 s`, else `codeo update exited <n>`.

Summary: `2 of 2 workers updated` on stdout (silent under `-q`); with failures `1 of 2 workers updated; failed: w2` on stderr.

Fan-out happens only when `serve_role` is `controller`, `CODEO_UPDATE_REMOTE` is empty, `pool.conf` has workers, and `upd_tag` is set. With `CODEO_RAW_URL`: note `CODEO_RAW_URL is set; pool workers were not updated`. Without `ssh`: stderr `codeo: ssh is not installed; pool workers were not updated`, exit 1. The fan-out sits where the "pool worker(s) behind" hint prints today, and runs under `-q` too (the home-image hint stays quiet under `-q`). Every exit point of `cmd_update` ends with `upd_exit_status`; `Done in …` is not printed on a non-zero status. The hint remains for an unconfigured machine that has a `pool.conf`.

- [ ] **Step 1: Write the failing tests.** A `pool_setup <name>` helper: `update_setup`, `role=controller` in `$cm_home/serve.conf`, `w1 eng 10.0.0.2 22` and `w2 eng 10.0.0.3 22` in `$cm_home/pool.conf`, `1.0.10` in `$cm_dir/ver_<address>`, the new codeo body at `1.0.14`, and an `ssh` stub that logs `<address>|<command>` to `$cm_dir/ssh_calls`, exits 255 when `$cm_dir/down_<address>` exists, prints `$cm_dir/env_<address>` for `codeo serve env`, `codeo <ver>` for `codeo --version`, and for `codeo update` exits with `$cm_dir/rc_<address>` (default 0; prints the file `err_<address>` to stderr; on success without `--check` writes the `--version` number into `ver_<address>`).

```bash
t_pool_update_brings_both_workers_to_the_release() {
    pool_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$cm_dir/ver_10.0.0.2") $(cat "$cm_dir/ver_10.0.0.3")" == "1.0.14 1.0.14" ]] || fail "versions"
    grep -qxF 'w1: codeo v1.0.10 → v1.0.14' <<<"$cm_out" || fail "w1 line: $cm_out"
    grep -qxF '2 of 2 workers updated' <<<"$cm_out" || fail "summary: $cm_out"
    grep -qF 'PATH=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH; export PATH; CODEO_UPDATE_REMOTE=1 codeo update --version v1.0.14 -q' "$cm_dir/ssh_calls" || fail "command: $(cat "$cm_dir/ssh_calls")"
}
```

The other cases, same style:
- `t_pool_update_version_moves_a_newer_worker_back`: `ver_10.0.0.2` is `9.0.0`; `update --version v1.0.13` leaves both at `1.0.13`.
- `t_pool_update_names_an_unreachable_worker`: `down_10.0.0.2`; status 1, `ver_10.0.0.3` is `1.0.14`, stderr has `w1: failed: could not connect` and `1 of 2 workers updated; failed: w1`, the installed codeo is the new one.
- `t_pool_update_shows_a_failed_workers_errors_without_control_characters`: `rc_10.0.0.2` is 1, `err_10.0.0.2` holds `codeo: boom` plus an ESC; stderr has `  w1: codeo: boom` and no ESC byte.
- `t_pool_update_quiet_and_cli_only_reach_the_workers`: `update -q --cli-only`; stdout empty; the calls contain `-q --cli-only`.
- `t_pool_update_from_a_remote_run_does_not_fan_out`: `CODEO_UPDATE_REMOTE=1`; `ssh_calls` has no `codeo update` (extend `cm_run`'s pass-through list in the fixture).
- `t_pool_update_only_on_a_controller`: `name=w9` in `serve.conf`, and separately no `serve.conf`; no `codeo update` call.
- `t_pool_update_ignores_unknown_env_lines`: `env_10.0.0.2` holds a banner, `docker_host=unix:///x.sock` and `path=/bad;rm`; the update call has `DOCKER_HOST=unix:///x.sock` and neither `banner` nor `;rm`.
- `t_pool_update_never_sends_the_token`: `GH_TOKEN` set; `ssh_calls` does not contain it.
- `t_pool_update_with_raw_url_leaves_workers_alone` and `t_pool_update_without_ssh_fails`: the note and message above.

In `update-2`: the drift test drops `role=controller` (its hint now belongs to an unconfigured machine); the hardening test keeps `role=controller` and asserts the new ssh argument list and that invalid entries still never reach ssh.

- [ ] **Step 2:** Run `bash tests/run.sh codeo-command-update`. Expected: the new cases FAIL (no `codeo update` call).
- [ ] **Step 3:** Implement the functions, then run the template cycle from Global Constraints.
- [ ] **Step 4:** Run `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 5:** Commit `feat(update): update pool workers after the controller (#745)`.

### Task 2: `--host <name>`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_parse_args`, `cmd_update`, the `update` help SYNOPSIS and OPTIONS)
- Modify: `tests/codeo-command-update-3.test.sh`, `tests/completion.test.sh` (the `update:` flag line gains `--host`)

**Interfaces:**
- Consumes: `upd_pool_entries`, `upd_workers`, `upd_exit_status`.
- Produces: `upd_host` (set by `upd_parse_args`: empty, `local` or a worker name); `upd_host_check` — sets `upd_host_entry` for a worker name, or dies.

`--host` without a value, or with a value `serve_valid_name` rejects: `short_usage` (exit 2). `upd_host_check` runs right after parsing, before any fetch or ssh, and dies with exit 1:
- not a controller: `--host <name>: only a pool controller can update another host; nothing changed`
- not listed, or its line is invalid: `--host <name>: no such host in pool.conf; nothing changed`
- `CODEO_RAW_URL` set: `--host <name>: CODEO_RAW_URL is set and is not used for workers; nothing changed`

`--host <worker>`: the controller downloads nothing and looks up no release; the tag is `--version`'s, else `v$CODEO_VERSION`; only that worker is run, with no summary line; a temporary directory for its output is made under `TMPDIR`. `--host local`: today's update with no fan-out; on a controller the hint reads `pool worker(s) behind v<x>: …; run codeo update to update them`.

OPTIONS row: `  --host <name>       update only that machine: local is this one, or a worker in pool.conf (controller only)`.

- [ ] **Step 1: Write the failing tests** (`installed=$(sed -n 's/^CODEO_VERSION=//p' "$script")`):

```bash
t_host_worker_gets_the_controllers_version_and_nothing_else_changes() {
    pool_setup "$current"
    cm_run update --host w1
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$cm_dir/ver_10.0.0.2")" == "$installed" ]] || fail "w1"
    [[ "$(cat "$cm_dir/ver_10.0.0.3")" == 1.0.10 ]] || fail "w2 changed"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "the controller changed"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "something was downloaded"
}
```

- `t_host_local_updates_only_this_machine`: status 0, installed codeo is new, no `codeo update` over ssh, the hint ends `run codeo update to update them`.
- `t_host_refusals_change_nothing`: `--host nope` on a controller, `--host w1` with `name=w9`, `--host w1` with no `serve.conf`, `--host w1` with `CODEO_RAW_URL`: each status 1 with its message, `inst/codeo` unchanged, `ssh_calls` absent.
- `t_host_usage_errors`: `--host` and `--host 'Bad Name'` exit 2.

- [ ] **Step 2:** Run `bash tests/run.sh codeo-command-update-3 completion`. Expected: FAIL with exit 2 (usage) for `--host`.
- [ ] **Step 3:** Implement, then the template cycle.
- [ ] **Step 4:** Run `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 5:** Commit `feat(update): add --host to codeo update (#745)`.

### Task 3: `--check` covers the workers

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_worker`, `upd_workers`)
- Modify: `tests/codeo-command-update-3.test.sh`

**Interfaces — consumes:** everything above. Plain `update --check` passes each worker the resolved latest tag (`upd_tag`), not the installed version; only `--host <worker>` without `--version` passes `v$CODEO_VERSION`.

Lines: exit 100 and version differs `w1: codeo v<old> → <tag> (would update)`; exit 100, same version `w1: <tag>, files, plugin or home checkout would change`; exit 0 `w1: already <tag>`. Summary `1 of 2 workers would change`, failures appended as `; failed: w2`. A failed worker makes the status 1 even when something would change.

- [ ] **Step 1: Write the failing tests:**

```bash
t_check_asks_workers_about_the_latest_release() {
    pool_setup "$current"
    echo 100 >"$cm_dir/rc_10.0.0.2"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'codeo update --version v1.0.14 -q --check' "$cm_dir/ssh_calls" || fail "command"
    grep -qxF 'w1: codeo v1.0.10 → v1.0.14 (would update)' <<<"$cm_out" || fail "line: $cm_out"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "--check wrote"
}
```

- `t_check_exits_0_when_nothing_would_change`: copy every installed file over its served `body_` file so the controller is current, workers at `1.0.14` with rc 0; status 0.
- `t_check_exits_100_for_a_worker_alone`: same, `rc_10.0.0.3` is 100; status 100.
- `t_check_failure_beats_would_change`: `down_10.0.0.2`, `rc_10.0.0.3` is 100; status 1.
- `t_check_host_worker`: `--check --host w1` sends `v$installed`; status 100 or 0 from `rc_10.0.0.2`; no call to `10.0.0.3`.

- [ ] **Step 2:** Run `bash tests/run.sh codeo-command-update-3`. Expected: FAIL on the line and status assertions.
- [ ] **Step 3:** Implement, then the template cycle.
- [ ] **Step 4:** Run `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 5:** Commit `feat(update): cover pool workers in update --check (#745)`.

### Task 4: Documentation

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1` (SYNOPSIS, the `codeo update` entry, EXIT STATUS), the `update` help DESCRIPTION and EXIT STATUS in `templates/containers/.devcontainer/codeo`
- Modify: `docs/updating.md` (a new "Updating a pool" subsection under "Updating the codeo host command"; fix the drift-hint sentence), `.devcontainer/README.md` (the `codeo update` table row and the pool section)
- Create: `changelog.d/745.md`

Each says: a controller's plain update also updates every worker to the same release; `--host <name>`; each worker downloads its own files with its own token; one line per worker; unreachable or failed workers give exit 1; `--check` covers workers and failure beats 100; `CODEO_RAW_URL` leaves workers alone; the worker needs `codeo` in `~/.local/bin`, `/opt/homebrew/bin` or `/usr/local/bin`, or on its login `PATH`. `docs/updating.md` carries the sequence diagram above. The changelog fragment: `Shared state: none`, `Safe to bump mid-workflow: yes`, one bullet naming #745.

- [ ] **Step 1:** Write the text, then the template cycle.
- [ ] **Step 2:** Run `bash tests/run.sh && bash scripts/containers.sh --check && grep -q -- '--host' docs/updating.md && bash tools/changelog.sh cat | grep -q '#745'`. Expected: exit 0.
- [ ] **Step 3:** Commit `docs(update): document updating pool workers (#745)`.

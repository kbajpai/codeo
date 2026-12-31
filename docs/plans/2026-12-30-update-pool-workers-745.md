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

## Round 2 (after QC round 2)

Tasks 1-4 are built (`bb669217`..`e0f424de`); only Tasks 5-7 remain. Where this section and an earlier one differ, this section holds.

**Added decisions** (`.codeo/745/plan.md` Q6, Q7 and Notes):
- A worker on codeo v1.9.x or v1.10.x is sent `codeo --project codeo update …`. Those releases choose a project before `update`; v1.8.0 and earlier reject `--project`, and v1.11.0 and later do not need it.
- An invalid `pool.conf` line, or an unreadable file, is a failed worker (exit 1) on a controller.
- Every worker `ssh` gets keepalives, and the time limit no longer depends on `timeout` being installed.

```mermaid
flowchart TD
    V[read worker's codeo --version] --> C{--cli-only and older than v1.6.0?}
    C -- yes --> F[failed: nothing sent]
    C -- no --> P{v1.9.x or v1.10.x?}
    P -- yes --> A[codeo --project codeo update]
    P -- no --> B[codeo update]
```

**Changed constraints:**
- SSH options, verbatim: `-o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ForwardAgent=no -o ClearAllForwardings=yes`, `-p <port>`, `-- <user>@<address>`, stdin `/dev/null`.
- Remote command, verbatim shape: `bash -lc 'PATH=$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH; export PATH CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0; <command>'`.
- Template edits and bash 3.2 rules as before. Nothing here is tried on a real worker or a Mac; the tests stub `ssh`.

### Task 5: Old workers, bad `pool.conf` lines, and what is reported

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_pool_entries`, `upd_host_check`, `upd_worker`, `upd_workers`, `upd_drift_summary`)
- Modify: `tests/codeo-command-update-3.test.sh`, `tests/codeo-command-update-2.test.sh`

**Interfaces:**
- `upd_pool_entries` prints `name user address port` per valid line, and `! <line-number> <first-word>` per invalid one (`! 0 -` when `pool.conf` exists but is not a readable file). It prints no note itself; every caller handles the `!` lines. A missing file is no workers.

**Behaviour:**
- Plain fan-out and `--check`: each `!` line prints on stderr, under `-q` too, `codeo: pool.conf line <n> (<word>): invalid, worker not updated` (`not checked` under `--check`), or `codeo: cannot read <path>; pool workers were not updated` (`would not be updated`). It counts as a failed worker named `line <n>`. Valid workers still run. `<word>` goes through `upd_printable`.
- `--host <worker>`, `--host local` and the hint: a bad line elsewhere is `upd_note` only, not a failure. `--host` naming a bad line keeps the `no such host` refusal.
- Worker version `<old>` of `0.x` or `1.0`-`1.5` with `--cli-only`: nothing is sent; `<name>: failed: its codeo v<old> has no --cli-only; update it without --cli-only`.
- Worker version `1.9.x` or `1.10.x`: the update command is `codeo --project <builtin codename> update …`. An unreadable version sends plain `codeo update`.
- Already on the tag, without `--check`: `<name>: <tag>, no version change`. `--check` keeps `already <tag>`.
- Summary (more than one entry): `2 workers: 1 updated, 1 unchanged`; with failures, `3 workers: 1 updated, 1 unchanged; failed: w3` on stderr. `--check` keeps `1 of 2 workers would change`.
- Hint (`--host local`, a controller that cannot update workers, an unconfigured host): `codeo: pool worker(s) on another version than v<x>: <list>; <advice>`. Advice: `run codeo update --host <name> to update one` on a controller that can update workers, else `run codeo update on each`.
- A controller running an adopted project's command (`upd_tag` empty) prints that hint after a plain update.

- [ ] **Step 1: Write the failing tests:**

```bash
t_old_worker_with_projects_is_sent_the_codeo_project() {
    pool_setup "$current"
    echo 1.9.0 >"$cm_dir/ver_10.0.0.2"
    echo 1.11.0 >"$cm_dir/ver_10.0.0.3"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^10\.0\.0\.2|.*codeo --project codeo update --version' "$cm_dir/ssh_calls" || fail "w1: $(cat "$cm_dir/ssh_calls")"
    ! grep -q '^10\.0\.0\.3|.*--project' "$cm_dir/ssh_calls" || fail "w2 got --project"
}
t_bad_pool_line_fails_the_run_even_under_quiet() {
    pool_setup "$current"
    echo 'Build_2 eng 10.0.0.4 22' >>"$cm_home/pool.conf"
    cm_run update -q
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qxF 'codeo: pool.conf line 3 (Build_2): invalid, worker not updated' <<<"$cm_err" || fail "$cm_err"
    [[ "$(cat "$cm_dir/ver_10.0.0.2")" == 1.0.14 ]] || fail "valid worker skipped"
}
```

The other cases, same style: `1.10.0` is sent `--project`, `1.8.0` is not; an unreadable `pool.conf` (skip when running as root) exits 1; a bad line with `--check` exits 1 over a worker's 100; a bad line with `--host w1` exits 0; `--cli-only` with `ver_10.0.0.2` at `1.5.1` fails w1 with the message, sends it no update and updates w2; the `no version change` and summary lines; each of the three hint advices; an adopted project's controller prints the hint.

- [ ] **Step 2:** Run `bash tests/run.sh codeo-command-update`. Expected: the new cases FAIL.
- [ ] **Step 3:** Implement, then the template cycle.
- [ ] **Step 4:** Run `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 5:** Commit `fix(update): cover old workers and bad pool.conf lines (#745)`.

### Task 6: Stalled workers, `--check` and terminal safety

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_remote`, new `upd_bounded`, `upd_printable`, `upd_worker_env`, the drift probe, the `update` help EXIT STATUS), `templates/containers/.devcontainer/codeo.1` (EXIT STATUS)
- Modify: `tests/codeo-command-update-3.test.sh`, `tests/codeo-command-update-2.test.sh` (the verbatim ssh arguments)

**Interfaces:**
- `upd_bounded <seconds> <command...>`: runs the command; status 124 when it ran past the limit, else its own status. Start from `bounded` in `codeo-pool.sh` (a watchdog in a fresh bash, stopped with its `sleep` when the command ends first). The whole body runs in a subshell, so its traps do not replace the caller's: on INT or TERM it kills the command and the watchdog and exits 130 or 143. This matters because a background command ignores Ctrl-C.

**Behaviour:**
- `upd_remote` with a limit: `timeout --foreground`, else `gtimeout --foreground`; where `timeout` rejects `--foreground` (BusyBox), `timeout` without it; with neither program, `upd_bounded`.
- The `codeo --version` probe behind the hint has a limit of 20 s.
- `upd_printable` repeats its C1 removal until nothing changes (`sed -e ':a' -e <substitution> -e 'ta'`, which BSD sed accepts).
- Under `--check`, a `serve.conf` with any invalid `path`, `docker_host` or `docker_config` value passes no settings, as `codeo serve env` fails on it. When reading `codeo serve env`'s output, the last line for a key wins again.
- EXIT STATUS for 130 and 143 adds: `with a pool, workers already done stay updated and the current one may still be updating`.

- [ ] **Step 1: Write the failing tests.** For the watchdog, build a PATH without `timeout` or `gtimeout` as `t_pool_update_without_ssh_fails` does without `ssh`, run a copy of the script with `UPD_WORKER_LIMIT=2`, and make the ssh stub record its pid and `exec sleep 60` for one address.
  - a stalled w1: exit 1, `w1: failed: timed out after 2 s`, w2 updated;
  - nothing left behind, after a stall and after a normal run: the recorded pids are gone, and no `sleep` started by a watchdog is running (give the watchdog a distinctive limit and check `ps` for it);
  - interrupt: start the run with `set -m` in its own process group, `kill -INT -- -<pgid>` once the stub has written its pid; status 130 and neither the stub nor the watchdog survives.
  - Also: the two keepalive options are in the ssh arguments; doubled C1 lead bytes (`\302\302\233\233`) leave no `\302\233` in the output; one bad `serve.conf` value under `--check` sends no `PATH=` prefix; `GIT_OPTIONAL_LOCKS=0` is in the command.
- [ ] **Step 2:** Run `bash tests/run.sh codeo-command-update`. Expected: the new cases FAIL.
- [ ] **Step 3:** Implement, then the template cycle.
- [ ] **Step 4:** Run `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check`. Expected: exit 0.
- [ ] **Step 5:** Commit `fix(update): bound and harden pool worker calls (#745)`.

### Task 7: Documentation

**Files:**
- Modify: `docs/updating.md` ("Updating a pool"), `.devcontainer/README.md` (the `codeo update` row and pool paragraph), `docs/quickstart.md` if a sentence became untrue, `templates/containers/.devcontainer/codeo.1` and the `update` help DESCRIPTION, `changelog.d/745.md`

"Updating a pool" says, in the present tense: which workers are sent `--project`, and that `--cli-only` needs a worker on v1.6.0 or later; an invalid or unreadable `pool.conf` exits 1; the keepalives, and that the 300 s limit applies on every controller (drop "unlimited with neither"); the new worker and summary lines and hint; a worker's error output is shown after a success too, unless `-q`; `--check` installs and downloads nothing on a worker, and git's index cache in a running home container's checkout may be refreshed. The diagram gains the version branch above. The sentence about the hint on a host with no role is updated.

- [ ] **Step 1:** Write the text, then the template cycle.
- [ ] **Step 2:** Run `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check && ! grep -q 'unlimited with neither' docs/updating.md && grep -q -- '--project' docs/updating.md`. Expected: exit 0.
- [ ] **Step 3:** Commit `docs(update): document old workers and pool failures (#745)`.

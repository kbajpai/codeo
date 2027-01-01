# `codeo update`: `--check` leaves git's index alone, and an interrupt keeps cleanup errors (#758) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo update --check` never rewrites a git index it reads, and an error from cleanup after Ctrl-C or TERM during a worker call reaches stderr.

**Architecture:** The two `git status` calls that `--check` makes (host home checkout, home container's checkout) get git's `--no-optional-locks`. The run's stderr is kept on a spare descriptor before the first worker call, and `upd_cleanup` (the EXIT trap) puts it back before it does anything else, so a redirect that was in effect at the exit no longer swallows what cleanup prints.

**Tech Stack:** bash (`.devcontainer/codeo` needs 4.3+, BSD tools), git, the stubbed-host tests in `tests/fixtures/codeo-command-lib.sh`.

**Spec:** issue #758 and `.codeo/758/plan.md` (Notes); the findings are F34 and F36 in `.codeo/done/745/qc.md`.

## Decision

```mermaid
sequenceDiagram
    participant U as engineer (Ctrl-C / TERM)
    participant R as codeo update (run's shell)
    participant J as worker call (background ssh)
    R->>R: keep stderr on upd_err_fd
    R->>J: upd_remote … 2>/dev/null (or 2>errf)
    U->>R: INT or TERM
    R->>J: upd_remote_stop: stop the job, wait
    R->>R: exit 130 / 143, stderr still redirected
    R->>R: EXIT trap upd_cleanup: exec 2>&upd_err_fd, then remove
    R-->>U: any cleanup error, on stderr
```

**Fault 1 (the index).**
- **Chosen:** `git --no-optional-locks status --porcelain` on the two calls. It is the form `codeo list` already uses, it travels inside `docker exec` without an `-e`, and only `status` refreshes an index (`symbolic-ref`, `rev-parse` and `merge-base` do not).
- **Rejected:** `export GIT_OPTIONAL_LOCKS=0` for the whole `--check` run. `docker exec` does not pass the host's environment on, so the container call would still need its own change; two mechanisms for one rule.

**Fault 2 (the lost errors).** Reproduced in a plain script of the same shape: nothing from the EXIT trap without the fix, the line with it (bash 5.3).
- **Chosen:** restore stderr in `upd_cleanup`, from a descriptor opened once per run. One place covers every exit under a redirect: the poll loop's `{ … } 2>/dev/null` in `upd_remote` (F36) and the redirect on each of its four call sites (`2>/dev/null` twice, `2>"$errf"` twice), which F36 did not name but which lose the same output.
- **Rejected:** removing the group redirect in `upd_remote` and silencing `kill -0` and `wait` one by one. It leaves the four call-site redirects, so the criterion would hold for none of the real calls, and it risks bringing back bash's `Terminated` job message that the group exists to drop.
- **Rejected:** restoring in `upd_remote_stop` only. It fixes the same exits today, but a later exit path under a redirect would lose its errors again.
- **Consequence:** the descriptor is inherited by the run's children (ssh, the watchdog, the sleeps). They are all stopped before the run exits, which `expect_nothing_left` already checks.

## Global Constraints

- Edit `templates/containers/.devcontainer/codeo`, never the copy in `.devcontainer/`. After every template edit, in order: `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check`. (`codeo.1` does not change, so `tools/man-embed.sh` is not needed.) Commit the template, `templates/containers.manifest` and the copy together.
- Plain bash, no Python. `.devcontainer/codeo` may use bash 4.3 forms (`exec {var}>&2`); the tests must stay Bash 3.2, BSD and `set -euo pipefail` safe: no `sed -i`, `stat -c`, `date -d`; no pipe into `grep -q` (use `grep -q … <<<"$v"` or a file); no system directory in a `PATH`.
- A fixed timestamp makes a file stat-dirty: `touch -t 202001010000 <file>`. No `sleep` for that.
- Exit statuses do not change: 130 for INT, 143 for TERM, 100 and 0 for `--check`.
- Out of scope: worker result reporting (#757); the real update's home sync (`home-sync.sh`); the exit status of a run whose cleanup itself fails (see `.codeo/758/plan.md` Notes).
- #757 is in flight and will edit the same files, `upd_remote`'s command line among them. Keep each edit to the lines named here so the two merge cleanly.
- No invariants document and no shared environment: no lease, every task is proved in this checkout.
- Release note: `changelog.d/758.md`, never `CHANGELOG.md`.
- Documentation moved: `docs/updating.md` (Task 1). `codeo help update` and `codeo.1` already say `--check` writes nothing, which becomes true; they do not change.

## Review Focus

- A home checkout that is stat-dirty but has no real change (the usual case after a `touch` or a restore): `--check` must still call it clean and report `Would fast-forward` when it is behind (Task 1's test asserts the line).
- A home checkout with a real change: still not reported as would-fast-forward (Task 1's second assertion block).
- An interrupt during each kind of worker call, not only the poll loop: the serve env read, the version read, the update, `--host <worker>`, and the hint's probe under `--host local` (Task 2's test loops over all five).
- A normal run and a run whose cleanup succeeds: stderr gains nothing (`t_watchdog_leaves_nothing_after_a_normal_run` and `t_signal_stops_the_worker_call_at_once` already assert an empty stderr and no `Terminated`; they must still pass).
- `codeo update 2>&1 | tee log`: the kept descriptor must not hold the pipe open after the run ends (Task 2's test reads stderr through a pipe for one spec).

---

### Task 1: `--check` takes no optional git lock

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_clone_behind`, `upd_sync_homes`)
- Modify: `.devcontainer/codeo`, `templates/containers.manifest` (by `containers.sh --stamp` and `--force`)
- Modify: `tests/codeo-command-update-2.test.sh` (two new cases, added to `cases=( )`)
- Modify: `docs/updating.md`
- Create: `changelog.d/758.md`

- [ ] **Step 1: Write the failing tests** in `tests/codeo-command-update-2.test.sh`, beside `t_update_syncs_home_clone_and_reports_worker_drift`.

`t_check_leaves_the_home_checkouts_index_alone`:

```bash
t_check_leaves_the_home_checkouts_index_alone() {
    local c before
    update_setup "$current"
    update_codeo_body 1.0.14 >"$cm_dir/body_codeo"
    c="$cm_dir/clone"
    # A clean checkout of main, one commit behind origin/main, with a tracked file whose stat data is stale.
    git init -q "$c"
    git -C "$c" symbolic-ref HEAD refs/heads/main
    echo a >"$c/f"
    git -C "$c" add f
    git -C "$c" -c user.name=t -c user.email=t@example.test commit -q -m one
    git -C "$c" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m two
    git -C "$c" update-ref refs/remotes/origin/main HEAD
    git -C "$c" reset -q --hard HEAD~1
    touch -t 202001010000 "$c/f"
    before=$(cksum <"$c/.git/index")
    CODEO_HOME_CLONE="$c" cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status, want 100: $cm_err"
    grep -qF "Would fast-forward home checkout ($c)" <<<"$cm_out" || fail "no would-fast-forward line: $cm_out"
    [[ "$(cksum <"$c/.git/index")" == "$before" ]] || fail "--check rewrote .git/index"
    # The guard: this checkout is one whose index a plain git status does rewrite.
    git -C "$c" status --porcelain >/dev/null
    [[ "$(cksum <"$c/.git/index")" != "$before" ]] || fail "the fixture's index was never stale"
    # A real change is still not a fast-forward.
    echo b >"$c/f"
    CODEO_HOME_CLONE="$c" cm_run update --check
    ! grep -qF "Would fast-forward home checkout" <<<"$cm_out" || fail "a dirty checkout was reported: $cm_out"
}
```

(If `git reset --hard` leaves `f`'s stat data fresh enough that the guard fails, keep the `touch -t` after it, as written; the guard is what proves the fixture.)

`t_check_takes_no_optional_lock_in_the_home_container`: `update_setup`; `echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"` (as `t_update_passes_the_agy_engine_to_the_home_container_sync` does); replace `$cm_dir/bin/docker` with a stub that logs `docker <args>` to `calls`, prints `main` when its arguments hold `symbolic-ref`, prints nothing for `status`, `rev-parse` and `merge-base`, and otherwise prints `docker_out`; `cm_run update --check --cli-only`. Assert:

```bash
grep -q '^docker exec codeo-alice-2bd806c9-home git -C /workspaces/codeo-home --no-optional-locks status --porcelain$' "$cm_dir/calls" ||
    fail "status call: $(grep 'status' "$cm_dir/calls")"
! grep -q 'home-sync\.sh' "$cm_dir/calls" || fail "--check ran the sync"
```

Add both names to `cases=( )`.

- [ ] **Step 2: Run them and see them fail**

Run: `bash tests/codeo-command-update-2.test.sh`
Expected: exit 1 with `FAIL t_check_leaves_the_home_checkouts_index_alone: --check rewrote .git/index` and `FAIL t_check_takes_no_optional_lock_in_the_home_container: status call: …`; no other `FAIL` line.

- [ ] **Step 3: Change the two calls** in `templates/containers/.devcontainer/codeo`

- `upd_clone_behind`: `git -C "$d" status --porcelain` becomes `git -C "$d" --no-optional-locks status --porcelain`. Its header comment gains: `git status takes no optional lock, so the index is not refreshed.`
- `upd_sync_homes`, the `--check` branch for `$upd_home_c`: `git -C "/workspaces/$proj_codename-home" status --porcelain` becomes `git -C "/workspaces/$proj_codename-home" --no-optional-locks status --porcelain`.

No other line of either function changes.

- [ ] **Step 4: Sync the copies**

Run: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
Expected: the last command exits 0 and reports no drift.

- [ ] **Step 5: Run the tests and see them pass**

Run: `bash tests/codeo-command-update-2.test.sh`
Expected: `all cases passed`, exit 0.

- [ ] **Step 6: Documentation**

- `docs/updating.md`, the paragraph that starts ``` `codeo update --check` checks the workers too ```: delete the sentence `Git's index cache in a running home container's checkout may be refreshed.` and put in its place: `No git index is refreshed, on the host or in a home container: every git status it runs takes no optional lock.` No diagram changes.
- Create `changelog.d/758.md`, with the two header lines `changelog.d/745.md` had, a blank line, then the bullet:

```markdown
Shared state: none
Safe to bump mid-workflow: yes

- `codeo update --check` no longer refreshes git's index in the home checkout or in a running home container's checkout (#758).
```

- [ ] **Step 7: Commit**

```bash
git add templates/containers/.devcontainer/codeo templates/containers.manifest .devcontainer/codeo tests/codeo-command-update-2.test.sh docs/updating.md changelog.d/758.md
git commit -m "fix(update): --check takes no optional git lock (#758)"
```

**Proof of done:** suite `tests`, `bash tests/run.sh` exits 0 with `all cases passed`; suite `containers`, `bash scripts/containers.sh --check` exits 0. While working, `bash tests/codeo-command-update-2.test.sh` prints `all cases passed`.

---

### Task 2: An interrupted run keeps its cleanup errors

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_cleanup` and the variables above it, `cmd_update`, `upd_host_run`, the comment above `upd_remote`)
- Modify: `.devcontainer/codeo`, `templates/containers.manifest` (by `containers.sh`)
- Modify: `tests/codeo-command-update-3.test.sh` (one new case, added to `cases=( )` after `t_signal_stops_the_worker_call_at_once`)
- Modify: `changelog.d/758.md`

**Interfaces:**
- Produces: `upd_err_fd` — a global, `""` until `cmd_update` or `upd_host_run` opens it with `exec {upd_err_fd}>&2`; `upd_cleanup` reads it.

- [ ] **Step 1: Write the failing test** `t_interrupt_shows_a_cleanup_error` in `tests/codeo-command-update-3.test.sh`, built from `t_signal_stops_the_worker_call_at_once` (same `pool_setup`, `limit_workers "$own_limit"`, `run` wrapper that records `codeo_pid`, stall loop, `start_group`, `wait_group 10`).

- Loops: `sig` in `TERM INT`; `spec` in the same five as that case (`'|update'`, `'codeo --version|update'`, `'codeo update|update'`, `'codeo update|update --host w1'`, `'codeo --version|update --host local'`). The watchdog limiter only.
- Make cleanup fail, visibly: after `pool_setup`, write `$cm_dir/bin/rm`:

```bash
cat >"$cm_dir/bin/rm" <<STUB
#!/bin/bash
case "\$*" in *"/.update."* | *"/codeo-check."* | *"/codeo-host."*) echo "rm: stub: cannot remove" >&2; exit 1 ;; esac
exec "$cm_dir/sys/rm" "\$@"
STUB
chmod +x "$cm_dir/bin/rm"
```

- Signal as that case does (TERM to `codeo_pid`, INT to the group), then assert:

```bash
grep -qxF 'rm: stub: cannot remove' "$cm_dir/err" || fail "$sig '$spec': the cleanup error is not on stderr: $cm_err"
! grep -q 'Terminated' <<<"$cm_err" || fail "$sig '$spec': a job message: $cm_err"
! grep -q '10\.0\.0\.3' "$cm_dir/ssh_calls" || fail "$sig '$spec': the run went on to w2"
left=$(ps -A -ww -o pgid=,args= | grep -E "^ *$run_pid " || true)
[[ -z "$left" ]] || fail "$sig '$spec': left behind: $left"
```

Do not assert the exit status here: a cleanup command that fails ends the EXIT trap under `set -e` with its own status, today and after this change (out of scope, noted in the dossier). The status with a working cleanup stays asserted by `t_signal_stops_the_worker_call_at_once`.

- All five specs have a staging directory for cleanup to remove: `cmd_update` makes `.update.*` (or `codeo-check.*`), `upd_host_run` makes `codeo-host.*`; the stub matches all three.
- Once, for `TERM` and `'codeo update|update'`, also run with stderr through a pipe and assert it ends: replace `cm_run` for that iteration with a `run` wrapper line `exec "${BASH}" "$cm_dir/inst/codeo" "$@" 2> >(cat >"$cm_dir/piped_err")`, and after `wait_group 10` assert `grep -qxF 'rm: stub: cannot remove' "$cm_dir/piped_err"` within the same 10 s (a held pipe shows as `still running after 10 s` or a missing line).

- [ ] **Step 2: Run it and see it fail**

Run: `bash tests/codeo-command-update-3.test.sh`
Expected: exit 1 with `FAIL t_interrupt_shows_a_cleanup_error: TERM '|update': the cleanup error is not on stderr:` (and the same for the other specs); no other `FAIL` line.

- [ ] **Step 3: Keep stderr and restore it** in `templates/containers/.devcontainer/codeo`

- Beside `upd_tmp=""` and `upd_new=""`: add `upd_err_fd=""`, and extend the comment: `upd_err_fd: the run's own stderr, kept so that upd_cleanup can report under a redirect (a worker call's 2>/dev/null is still in effect when an INT or TERM trap exits).`
- `upd_cleanup`: its first line becomes `[[ -z "$upd_err_fd" ]] || exec 2>&"$upd_err_fd"`; `prog_spin_stop` and the two removals follow unchanged.
- `cmd_update` and `upd_host_run`: immediately before each `trap upd_cleanup EXIT`, add `exec {upd_err_fd}>&2`.
- The comment above `upd_remote`: append to its last sentence's paragraph `What the EXIT trap prints after such an exit still reaches stderr: upd_cleanup restores it.` Leave `upd_remote`'s body, `upd_remote_stop` and the `{ … } 2>/dev/null` group as they are.

- [ ] **Step 4: Sync the copies**

Run: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
Expected: the last command exits 0 and reports no drift.

- [ ] **Step 5: Run the tests and see them pass**

Run: `bash tests/codeo-command-update-3.test.sh`
Expected: `all cases passed`, exit 0 (the new case, and `t_signal_stops_the_worker_call_at_once`, `t_interrupt_stops_the_worker_call_and_its_watchdog`, `t_watchdog_leaves_nothing_after_a_normal_run` unchanged).

- [ ] **Step 6: Release note** — add to `changelog.d/758.md`:

```markdown
- `codeo update`: an error from cleanup after Ctrl-C or TERM during a worker call is now printed on stderr instead of being discarded (#758).
```

- [ ] **Step 7: Lint and commit**

Run: `bash tools/shellcheck.sh`
Expected: exit 0, no finding.

```bash
git add templates/containers/.devcontainer/codeo templates/containers.manifest .devcontainer/codeo tests/codeo-command-update-3.test.sh changelog.d/758.md
git commit -m "fix(update): an interrupted run keeps its cleanup errors (#758)"
```

**Proof of done:** suite `tests`, `bash tests/run.sh` exits 0 with `all cases passed`; suite `shellcheck`, `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` exits 0; suite `containers`, `bash scripts/containers.sh --check` exits 0. While working, `bash tests/codeo-command-update-3.test.sh` prints `all cases passed`. The `mac` suite (`bash tests/mac-check.sh`) runs on a macOS runner, not in this container; `/codeo:qc` reads its result from CI.

## Round 2 (after QC round 1)

Tasks 1-2 are built (`90046786`..`bd9072f6`); only Task 3 remains. Where this section and an earlier one differ, this section holds.

**What QC found** (`.codeo/758/qc.md` round 1): both criteria are met, but the kept descriptor is inherited by every process the run starts. One that outlives the run (git's detached maintenance after a home sync, say) holds the caller's stderr pipe, so `codeo update 2>&1 | tee log` waits for it (F1, blocking). And the new sentence in `docs/updating.md` overclaims for a worker on an older release (F2).

**Changed decision.** Round 1 said of the descriptor: "They are all stopped before the run exits." That holds only for the worker call's own jobs. The descriptor now exists only while worker calls are made, and the worker call's job closes its own copy:

```mermaid
sequenceDiagram
    participant R as codeo update (run's shell)
    participant H as home sync, plugin update
    participant J as worker call (ssh job)
    R->>H: runs with no kept descriptor
    R->>R: upd_err_keep (before the first worker call)
    R->>J: upd_remote … 2>/dev/null
    J->>J: closes its copy, then exec ssh
    Note over R: INT/TERM here: upd_cleanup restores stderr, as in round 1
    R->>R: upd_err_drop (after the last worker call)
```

- **Chosen:** open the descriptor in `upd_workers` and around the hint's probe loop, close it after, and close the job's copy in `upd_remote_job`. Tried in a scratch script of this shape (bash 5.3): a lingering child started before the window and one left by the call both let a piped stderr end at once (107 ms against 3007 ms when the job keeps its copy), and an interrupted call still prints its cleanup error with exit 143.
- **Rejected:** keeping the run-wide descriptor and closing it on the home-sync and plugin calls. Any later child that can linger would need the same care; the reviewer asked for a narrower window, not a list.
- **Rejected:** opening it inside `upd_remote`. The caller's `2>/dev/null` is already in effect there, so it would save `/dev/null`.
- **Consequence:** the poll's 0.1 s sleeps still inherit the descriptor; they end with the call. A cleanup error from an exit outside the worker calls is under no redirect and needs no restore.

**Changed constraints:**
- `tests/run.sh` fails in this container on `tests/agy-spike-fixtures.test.sh` (the F29 case), on `origin/main` too. The proof below is "no other file fails", not "exits 0".
- Keep to the named lines: #757 edits `upd_remote`'s command line and `tests/codeo-command-update-3.test.sh` (answered: proceed and coordinate).
- Documentation moved: `docs/updating.md` (the same paragraph as Task 1).

**Review focus (added):**
- A normal run, not only an interrupted one, with stderr on a pipe and a process left behind by the home sync, and by `ssh` itself (a `ControlPersist` master would do this).
- Round 1's cases still hold unchanged: the cleanup error after INT or TERM in all five kinds of call, and a run started with stderr closed.

### Task 3: The kept stderr exists only during worker calls

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_cleanup`'s comment, new `upd_err_keep` and `upd_err_drop` below it, `upd_remote_job`, `upd_workers`, `upd_drift_summary`'s probe loop, `upd_host_run`, `cmd_update`)
- Modify: `.devcontainer/codeo`, `templates/containers.manifest` (by `containers.sh --stamp` and `--force`)
- Modify: `tests/codeo-command-update-3.test.sh` (one new case; two small changes to `t_interrupt_shows_a_cleanup_error`)
- Modify: `docs/updating.md`, `changelog.d/758.md`

**Interfaces:**
- Consumes: `upd_err_fd` (round 1): `""` or an open descriptor on the run's stderr; `upd_cleanup` restores from it when set.
- Produces: `upd_err_keep` — no arguments; opens `upd_err_fd` when it is empty and stderr is open (`if true >&2; then exec {upd_err_fd}>&2; fi`), else does nothing. `upd_err_drop` — no arguments; closes `upd_err_fd` when set and empties it. Both return 0 always.

- [ ] **Step 1: Write the failing test** `t_no_child_holds_stderr_after_the_run` in `tests/codeo-command-update-3.test.sh`, after `t_closed_stderr_does_not_stop_the_run`, and add it to `cases=( )` after that name.

Two iterations, `from` in `sync ssh`, each a plain `cm_run update` (not `start_group`) on a controller:

- `pool_setup "$current-$from"`, then `cm_tmp="$cm_dir/tmp"; mkdir -p "$cm_tmp"`.
- The run wrapper sends stderr through a pipe with an end marker, as the `pipe` iteration of `t_interrupt_shows_a_cleanup_error` does: `exec "${BASH}" "$cm_dir/inst/codeo" "$@" 2> >(cat >"$cm_dir/piped_err"; : >"$cm_dir/piped_end")`.
- `sync`: a home checkout whose sync leaves a process behind. `mkdir -p "$cm_dir/clone/.devcontainer/scripts"` and a `home-sync.sh` there that runs `sleep 20 </dev/null >/dev/null 2>&1 &`, appends `$!` to `$cm_dir/linger_pids`, and prints nothing; run with `CODEO_HOME_CLONE="$cm_dir/clone"`.
- `ssh`: an `ssh` that leaves a process behind. Move `$cm_dir/bin/ssh` to `$cm_dir/bin/ssh.real` and write a wrapper that starts the same `sleep 20` (redirected the same way), appends its pid to `linger_pids`, then `exec`s `ssh.real` with its arguments. No `CODEO_HOME_CLONE`.
- After `cm_run` returns, assert, in this order:

```bash
[[ "$cm_status" == 0 ]] || fail "$from: exit $cm_status: $cm_out"
[[ -s "$cm_dir/linger_pids" ]] || fail "$from: nothing was left behind"
i=0
while [[ ! -e "$cm_dir/piped_end" ]] && ((i < 30)); do
    sleep 0.1
    i=$((i + 1))
done
[[ -e "$cm_dir/piped_end" ]] || fail "$from: a process left behind holds the stderr pipe"
kill -0 "$(tail -n 1 "$cm_dir/linger_pids")" 2>/dev/null || fail "$from: the process left behind had already ended"
[[ "$(worker_versions)" == "1.0.14 1.0.14" ]] || fail "$from: versions: $(worker_versions)"
```

- Then kill every pid in `linger_pids` (`kill "$pid" 2>/dev/null || true`), and end the case with `cm_tmp=""`.

In `t_interrupt_shows_a_cleanup_error`, two changes and no other:
- end the case with `cm_tmp=""` (it leaves `TMPDIR` set for every later case);
- in the `pipe` iteration only, retry the leftover check for up to 1 s before failing (the `>(…)` subshell that writes `piped_end` is in the run's process group and may not have been reaped yet): loop `left=$(ps … )` every 0.1 s until it is empty or 10 tries have passed, then the same `fail`.

- [ ] **Step 2: Run it and see it fail**

Run: `bash tests/codeo-command-update-3.test.sh`
Expected: exit 1 with `FAIL t_no_child_holds_stderr_after_the_run: sync: a process left behind holds the stderr pipe` and the same line for `ssh`; no other `FAIL` line.

- [ ] **Step 3: Narrow the descriptor** in `templates/containers/.devcontainer/codeo`

- Below `upd_cleanup`, add `upd_err_keep` and `upd_err_drop` as the Interfaces block gives them, with one comment above the pair: `upd_err_keep / upd_err_drop: open and close upd_err_fd around the worker calls. It is not kept for the whole run: a process that outlives the run (git's detached maintenance after a home sync, an ssh control master) would hold the caller's stderr pipe open through it.`
- In the comment above `upd_tmp`, replace the sentence about a run that starts with stderr closed by: `It is open only between upd_err_keep and upd_err_drop, and stays empty when the run has no stderr.`
- `cmd_update` and `upd_host_run`: delete the line `if true >&2; then exec {upd_err_fd}>&2; fi` from each.
- `upd_workers`: `upd_err_keep` as its first command after the `local` lines; `upd_err_drop` directly after the loop's `done <<<"$2"`.
- `upd_drift_summary`, the hint's probe loop (the `while read -r wname wuser waddr wport` that calls `upd_remote … "$UPD_PROBE_LIMIT"`): `upd_err_keep` directly before the `while`, `upd_err_drop` directly after its `done <<<"$entries"`.
- `upd_remote_job`: its first line becomes `[[ -z "$upd_err_fd" ]] || exec {upd_err_fd}>&-`, and its header comment gains: `It closes its copy of upd_err_fd first, so that neither the command nor anything it leaves behind holds the run's stderr.`
- `upd_cleanup`, `upd_remote` and `upd_remote_stop` do not change.

- [ ] **Step 4: Sync the copies**

Run: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
Expected: the last command exits 0 and reports no drift.

- [ ] **Step 5: Run the tests and see them pass**

Run: `bash tests/codeo-command-update-3.test.sh`
Expected: `all cases passed`, exit 0: the new case, and `t_interrupt_shows_a_cleanup_error`, `t_closed_stderr_does_not_stop_the_run`, `t_signal_stops_the_worker_call_at_once` and `t_watchdog_leaves_nothing_after_a_normal_run` with their assertions unchanged.

- [ ] **Step 6: Documentation**

- `docs/updating.md`, the paragraph that starts ``` `codeo update --check` checks the workers too ```: replace the sentence `No git index is refreshed, on the host or in a home container: every git status it runs takes no optional lock.` with: `The check refreshes no git index on the machine it runs on, on the host or in its home container: every git status it runs takes no optional lock. Each worker runs its own installed codeo, so a worker on v1.15.0 or older may still refresh the index of its home container's checkout.` (`codeo` in code formatting, as elsewhere on the page.)
- `changelog.d/758.md`: no new bullet; the two there still describe the change.

- [ ] **Step 7: Lint, full run and commit**

Run: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`
Expected: exit 0, no finding.

Run: `bash tests/run.sh` (long; in the background, output to a log file)
Expected: its last line is `failed: agy-spike-fixtures.test.sh` and no other file is named; or `all cases passed` if that case has been fixed on the base branch.

Run: `ls -d /tmp/codeo-host.* /tmp/codeo-check.*` after the test run
Expected: no such directory left by this run.

```bash
git add templates/containers/.devcontainer/codeo templates/containers.manifest .devcontainer/codeo tests/codeo-command-update-3.test.sh docs/updating.md
git commit -m "fix(update): keep stderr for cleanup only during worker calls (#758)"
```

**Proof of done:** suite `tests`, `bash tests/run.sh`: no file fails other than `agy-spike-fixtures.test.sh` (F29, failing on `origin/main`); suite `shellcheck`, `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` exits 0; suite `containers`, `bash scripts/containers.sh --check` exits 0. While working, `bash tests/codeo-command-update-3.test.sh` prints `all cases passed`.

## Round 3 (after QC round 2)

Tasks 1-3 are built (`90046786`..`d122a976`); only Task 4 remains. Where this section and an earlier one differ, this section holds.

**What QC found** (`.codeo/758/qc.md` round 2): the second acceptance criterion says "during an INT or TERM exit", not "during a worker call". Two calls outside the worker calls run a shell function with stderr redirected, so a signal that arrives there exits under the redirect and the cleanup error is lost (F3, blocking): `upd_fetch` (`fetch_src … 2>/dev/null`) and `upd_find_running_home` (`need_login 2>/dev/null`). Also: `upd_clone_behind` reads a failed `git status` as a clean tree (F4), and the `pipe` iteration of `t_interrupt_shows_a_cleanup_error` redirects on the `exec` line, so its held-pipe assertion says nothing about the kept descriptor (F5).

**Changed goal.** The criterion holds for the whole run: a cleanup error written during an INT or TERM exit reaches stderr wherever the signal arrives. Rounds 1-2 limited it to worker calls.

**Changed decision.** A redirect on a shell function (or a `{ }` group) changes the run's own stderr while it runs; a redirect on an external command or inside `$( )` does not. In the update run, the worker calls are covered already (the four `upd_remote` calls and the `{ } 2>/dev/null` inside `upd_remote`, round 2). Three calls are not: the two above, and `upd_git … >/dev/null 2>&1` in `upd_resolve`. One helper covers them:

```mermaid
sequenceDiagram
    participant R as codeo update (run's shell)
    participant F as fetch_src / need_login / upd_git
    R->>R: upd_hush: upd_err_keep
    R->>F: "$@" 2>/dev/null
    Note over R,F: INT/TERM here: the trap exits under the redirect,<br/>upd_cleanup restores stderr from upd_err_fd
    F-->>R: returns
    R->>R: upd_hush: upd_err_drop
```

- **Chosen:** `upd_hush <function> [args…]` runs the function with stderr dropped and the run's stderr kept meanwhile (`upd_err_keep` before, `upd_err_drop` after). Tried in a scratch copy (bash 5.3) with the test below: TERM and INT during the download and during the login lookup print the cleanup error and exit 143 and 130; today's code prints nothing.
- **Rejected:** narrowing the criterion to worker calls and filing the rest. The fix is three call sites and one helper; the criterion is then met as written.
- **Rejected:** running the function in `( … ) 2>/dev/null`. `fetch_src` and `need_login` set variables the caller reads (`src_last_url`, `src_last_code`, `caller_login`).
- **Rejected:** keeping the descriptor for the whole run (round 1's form, QC round 1 F1).
- **Consequence:** `curl`, `gh` and `git ls-remote` inherit the descriptor for the length of their call. None leaves a process behind. `upd_resolve` runs before any staging directory exists, so nothing can be lost there today; it is changed so that the rule has no exception: in the update run, a function is never called under a stderr redirect except through `upd_hush` or between `upd_err_keep` and `upd_err_drop`.

**Changed constraints:**
- `tests/run.sh` passed whole in QC round 2 (`all cases passed`); the proof is again exit 0.
- Keep to the named lines: #757 edits the same script and both test files (answered: proceed and coordinate).
- Documentation moved: `changelog.d/758.md` (the second bullet loses "during a worker call"). `docs/updating.md`, `codeo help update` and `codeo.1` do not change.
- Still out of scope: a cleanup command that itself fails ends the EXIT trap there (exit status 1, later removals skipped). The new test therefore uses an `rm` that prints its error and then removes, so the exit status stays 130 or 143.

**Review focus (added):**
- A signal that arrives while `curl` or `gh` runs is answered when that command returns, as before; the test sends it from inside the stub for that reason.
- A run started with stderr closed still works through `upd_hush` (`upd_err_keep` opens nothing then).
- `upd_hush` inside an open window (none today) must not close the outer descriptor.
- Round 2's cases hold unchanged: no process left behind holds a piped stderr after a normal run.

### Task 4: Cleanup errors survive an interrupt anywhere in the run

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (new `upd_hush` below `upd_err_drop`; `upd_resolve`, `upd_find_running_home`, `upd_clone_behind`, `upd_fetch`; two comments)
- Modify: `.devcontainer/codeo`, `templates/containers.manifest` (by `containers.sh --stamp` and `--force`)
- Modify: `tests/codeo-command-update-3.test.sh` (one new case; one change to `t_interrupt_shows_a_cleanup_error`)
- Modify: `tests/codeo-command-update-2.test.sh` (one new case)
- Modify: `changelog.d/758.md`

**Interfaces:**
- Consumes: `upd_err_keep`, `upd_err_drop`, `upd_err_fd` (round 2), unchanged.
- Produces: `upd_hush <function> [args…]` — runs `"$@"` with stderr on `/dev/null` and returns its status. It calls `upd_err_keep` first and `upd_err_drop` after, but leaves the descriptor open when it was already open on entry. Stdout is untouched, so a caller may redirect it on the `upd_hush` call.

```bash
upd_hush() {
    local rc=0 had=$upd_err_fd
    upd_err_keep
    "$@" 2>/dev/null || rc=$?
    [[ -n "$had" ]] || upd_err_drop
    return "$rc"
}
```

- [ ] **Step 1: Write the failing tests**

(a) `t_interrupt_outside_a_worker_call_shows_a_cleanup_error` in `tests/codeo-command-update-3.test.sh`, after `t_interrupt_shows_a_cleanup_error`, and in `cases=( )` after that name. Four iterations: `where` in `download login`, `sig` in `TERM INT`; `want` is 143 for TERM and 130 for INT. Each is a plain foreground `cm_run update --check`:

- `update_setup "$current-$where-$sig"`, then `cm_tmp="$cm_dir/tmp"; mkdir -p "$cm_tmp"`.
- `$cm_dir/bin/rm`: prints `rm: stub: cannot remove` on stderr when its arguments match `"-rf "*/codeo-check.??????`, then in every case `exec "$cm_dir/sys/rm" "$@"` (it prints and still removes; see the constraint above).
- The run wrapper `$cm_dir/run` writes its pid to `$cm_dir/codeo_pid` and `exec`s `"${BASH}" "$cm_dir/inst/codeo" "$@"`, as in `t_interrupt_shows_a_cleanup_error`; `cm_script="$cm_dir/run"`.
- `download`: move `$cm_dir/bin/curl` to `curl.real`; the new `curl`, when `"$*"` matches `*codeo-container.sh*`, creates `$cm_dir/signalled` and runs `kill -$sig "$(cat "$cm_dir/codeo_pid")"`; then always `exec`s `curl.real "$@"`.
- `login`: `$cm_dir/bin/docker` becomes a stub that prints `codeo-alice-2bd806c9-home`; move `$cm_dir/bin/gh` to `gh.real`; the new `gh`, when `"$*"` matches `"api user"*`, creates `signalled` and sends the same signal; then always `exec`s `gh.real "$@"`.
- `chmod +x` the stubs, run, then assert in this order:

```bash
[[ -e "$cm_dir/signalled" ]] || fail "$where $sig: the stub never sent the signal"
[[ "$cm_status" == "$want" ]] || fail "$where $sig: exit $cm_status, want $want: $cm_err"
grep -qxF 'rm: stub: cannot remove' "$cm_dir/err" || fail "$where $sig: the cleanup error is not on stderr: $cm_err"
[[ -z "$(find "$cm_tmp" -mindepth 1 -maxdepth 1)" ]] || fail "$where $sig: the staging directory was left"
```

- End the case with `cm_tmp=""`.

(b) `t_check_reads_a_failed_git_status_as_not_clean` in `tests/codeo-command-update-2.test.sh`, after `t_check_leaves_the_home_checkouts_index_alone`, and in `cases=( )` after that name. Build the same checkout as that case (clean `main`, one commit behind `origin/main`), then `echo b >"$c/f"` so it is dirty. Replace `$cm_dir/bin/git` with a wrapper that, when any argument is `--no-optional-locks`, prints `error: unknown option: --no-optional-locks` on stderr and exits 129, and otherwise `exec`s the real git (`$(command -v git)` resolved when the stub is written, as `update_setup` does). Run `CODEO_HOME_CLONE="$c" cm_run update --check` and assert:

```bash
! grep -qF "Would fast-forward home checkout" <<<"$cm_out" || fail "a checkout git status could not read was reported: $cm_out"
```

(c) In `t_interrupt_shows_a_cleanup_error`, one change and no other: for `via == pipe`, the wrapper redirects with an `exec` of its own, as `t_no_child_holds_stderr_after_the_run` does. The script becomes three lines (`echo $$ >…/codeo_pid`; `exec 2> >(cat >"$cm_dir/piped_err"; : >"$cm_dir/piped_end")`; `exec "${BASH}" "$cm_dir/inst/codeo" "$@"`), and for `via == file` it stays the two lines it is now. Copy that case's comment about the second descriptor.

- [ ] **Step 2: Run them and see them fail**

Run: `bash tests/codeo-command-update-3.test.sh`
Expected: exit 1 with four lines `FAIL t_interrupt_outside_a_worker_call_shows_a_cleanup_error: <where> <sig>: the cleanup error is not on stderr: …` and no other `FAIL` line (change (c) passes on the code as it is).

Run: `bash tests/codeo-command-update-2.test.sh`
Expected: exit 1 with `FAIL t_check_reads_a_failed_git_status_as_not_clean: a checkout git status could not read was reported: …` and no other `FAIL` line.

- [ ] **Step 3: Change the script** `templates/containers/.devcontainer/codeo`

- Below `upd_err_drop`, add `upd_hush` as the Interfaces block gives it, with this comment above: `upd_hush <function> [args...]: run a shell function with stderr dropped. A redirect on a function is in effect in the run's own shell, so an INT or TERM trap that exits inside it would lose what upd_cleanup reports: the run's stderr is kept meanwhile. In the update run a function is never called under a stderr redirect in any other way.`
- In the comment above `upd_tmp`, replace `(a worker call's 2>/dev/null is still in effect when an INT or TERM trap exits)` with `(the 2>/dev/null on a worker call or on an upd_hush call is still in effect when an INT or TERM trap exits)`; in the comment above `upd_err_keep`, replace `around the worker calls` with `around the worker calls and inside upd_hush`.
- `upd_fetch`: `fetch_src "${upd_tag:-$proj_base_branch}" "$1" -fsSL -o "$2" 2>/dev/null` becomes `upd_hush fetch_src "${upd_tag:-$proj_base_branch}" "$1" -fsSL -o "$2"`.
- `upd_find_running_home`: `if need_login 2>/dev/null; then` becomes `if upd_hush need_login; then`.
- `upd_resolve`: `upd_git ls-remote --exit-code --tags "$url" "refs/tags/$upd_tag" >/dev/null 2>&1 || rc=$?` becomes `upd_hush upd_git ls-remote --exit-code --tags "$url" "refs/tags/$upd_tag" >/dev/null || rc=$?`.
- `upd_clone_behind`: add `st` to its `local` line and replace the `git … status --porcelain` line with two: `st=$(git -C "$d" --no-optional-locks status --porcelain 2>/dev/null) || return 1` and `[[ -z "$st" ]] || return 1`. Its header comment gains: `A git status that fails is not a clean tree.`
- Nothing else changes: `upd_cleanup`, `upd_err_keep`, `upd_err_drop`, `upd_remote*`, `upd_workers`, `upd_fetch_opt` and `upd_fetch_sums` (their redirects are inside `$( )`).

- [ ] **Step 4: Sync the copies**

Run: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
Expected: the last command exits 0 and reports no drift.

- [ ] **Step 5: Run the tests and see them pass**

Run: `bash tests/codeo-command-update-3.test.sh` and `bash tests/codeo-command-update-2.test.sh`
Expected: each prints `all cases passed`, exit 0.

- [ ] **Step 6: Release note**

`changelog.d/758.md`, second bullet becomes: ``- `codeo update`: an error from cleanup after Ctrl-C or TERM is now printed on stderr instead of being discarded (#758).``

- [ ] **Step 7: Lint, full run and commit**

Run: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`
Expected: exit 0, no finding.

Run: `bash tests/run.sh` (long; in the background, output to a log file)
Expected: `all cases passed`, exit 0.

Run: `ls -d /tmp/codeo-host.* /tmp/codeo-check.*` after the test run
Expected: no such directory left by this run.

```bash
git add templates/containers/.devcontainer/codeo templates/containers.manifest .devcontainer/codeo tests/codeo-command-update-3.test.sh tests/codeo-command-update-2.test.sh changelog.d/758.md
git commit -m "fix(update): keep cleanup errors after an interrupt anywhere in the run (#758)"
```

**Proof of done:** suite `tests`, `bash tests/run.sh` exits 0 with `all cases passed`; suite `shellcheck`, `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` exits 0; suite `containers`, `bash scripts/containers.sh --check` exits 0; suite `mac`, `bash tests/mac-check.sh` exits 0.

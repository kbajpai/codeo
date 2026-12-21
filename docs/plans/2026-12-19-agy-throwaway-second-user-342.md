# Run agy as a throwaway second OS user Implementation Plan (#342)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `review.sh` can run agy as a user created for that one run, which reads the live checkout (profile a) or cannot (profile b), writes only to the run's scratch directory, and is removed on every ending; when the boundary cannot be set up, agy runs copy-only exactly as today and the output names the failed check.

**Architecture:** A sourced library `lib/agy-boundary.sh` owns the lifecycle (`boundary_up`, `boundary_down`, `boundary_reap`) and a thin CLI `scripts/agy-boundary.sh` exposes it (`session`, `exec`, `reap`) for the canary and the tests. Each run has a state file under `${XDG_STATE_HOME:-$HOME/.local/state}/codeo/agy-boundary/` that the running process holds an `flock` on; the kernel drops the lock on SIGKILL, so the next run finds the stale state, kills the user's processes, sweeps the world-writable directories, restores the checkout mode and removes the user. `review.sh run|manifest` gets an opt-in `--boundary a|b` that no skill passes yet (Q2); #326 passes it.

**Tech Stack:** bash 4.3+, `sudo -n`, `useradd`/`userdel`/`runuser`/`pkill`/`flock`/`find` from util-linux and shadow, `jq`, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`), shellcheck at the pinned version.

**Spec:** the decisions in `.codeo/342/plan.md` (Q1-Q2, answered by the engineer, and the Notes' design calls with the three details the engineer added), `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` (what the second-user canary proved), and the user-facing reference, the new "The boundary" section of `docs/review-engine.md` (Task 5).

## Global Constraints

No invariants document is configured, so there is no invariant check; the constraints below are the project's own and the decisions' (Q = a question in `.codeo/342/plan.md`).

- **Mechanism only (issue, Q2 of the issue dossier).** No skill passes `--boundary`; `/codeo:qc`, `plan`, `issue`, `triage` stay copy-only; no configuration key turns the boundary on; no `CODEO_*` variable is added (`tests/env-docs.test.sh` needs no entry).
- **The boundary is a throwaway user per run** (issue Q1), named `codeo-agy-<8 hex>`, created with `sudo -n` only (never a prompt), with no sudoers entry, removed on success, failure, timeout and signal. After SIGKILL, which no process can handle, the user, its home (with the token copy) and the state file remain until the next `boundary_up` or `agy-boundary.sh reap` removes them; the docs say so.
- **What the second user can write, and what teardown deletes (Q3).** The second user can write wherever the system's modes allow, so no list of directories is complete. Teardown therefore deletes everything the throwaway uid owns on every mounted filesystem except the pseudo ones, and removes the uid's System V IPC objects. It is safe because set-up proves first that the new uid owns nothing outside its own home (check `uid owns nothing`); when it does, the run falls back to copy-only and the check is named. With that check passed, everything the uid owns at teardown was made by the run. Never follows a symlink. Limit, documented: a file somebody else owns with a mode that lets "other" write can be changed by the second user, and a sweep by owner does not undo that; the checkout is already checked for such files at set-up, the rest of the machine is not. Crontabs and `at` jobs the user installs are files it owns, so the sweep covers them; a daemon that ran them before teardown is outside the boundary.
- **Teardown order (Q3):** kill the user's processes; check that no live process of the user remains (zombies ignored); hand back what the user owns in the scratch directory; delete the uid's files, depth first; remove the uid's IPC objects; restore the checkout mode; `userdel -r -f`; remove the home; remove the state file last. Everything from the hand-back to the IPC removal runs only when no live process is left, as in round 1.
- **Stale-run detection (Q1 detail 3):** `flock` on the state file, held on fd 9 by the process that ran `boundary_up`, closed (`9>&-`) for the agy child so a surviving agy does not hold the lock; never a bare PID check. The state file is parsed line by line as `key=value` data and never sourced.
- **Profile b (Q1 detail 2):** the checkout's top directory loses its "other" bits for the run (nothing inside is touched); the original mode is saved in the state file and restored on every ending including a reap. Concurrent runs on one checkout are not supported; `boundary_up b` refuses with the check `profile b already active` when a live state file names the same checkout, and the docs say so.
- **Profile a exposes** everything world-readable: `.git`, `.codeo/` (the release-note role needs `.codeo/done`), other checkouts under the same parent. Secrets are protected only by their own modes. The docs say so; nothing is narrowed.
- **The scratch directory is empty, and the set-up fills it (Q5, A).** `boundary_up <profile> <checkout> <scratch> <agy> [<stage>]`. The scratch directory must be a real directory (not a symlink), owned by the invoking user, empty (dotfiles included), not `/`, not the home, not the checkout, not an ancestor of either and not inside the checkout (round 4's refusals stay); an empty directory cannot hold the state directory, the home or the checkout. The optional stage directory is the caller's own directory of inputs; it must be a real directory, and neither it nor the scratch directory may contain the other. The set-up copies the stage's contents into the scratch directory as the invoking user without following a symlink (`cp -R -P`; links stay links, nothing a link points at is read or changed), makes the copies readable to all (`chmod -R a+rX`, on the copies only), and gives every copy and the top directory to the second user (`find … -exec chown -h`, no link followed). Nothing that existed before is opened, given away or restored: the stage directory and everything outside the scratch directory keep their modes and owners, so the set-up has no modes to restore. Every refusal is a usage error (return 2, `usage — <reason>`) raised before any change. A failed set-up after the copy hands the copies back and removes them (`find <scratch> -mindepth 1 -delete` as the invoking user), leaving the scratch directory empty again.
- **Everything in the scratch directory is the second user's while the run lasts, so the sweep covers it (Q5, A).** Teardown hands back what the user owns there (as built: `find -user <uid> -execdir chown -h`) before `review.sh` removes it; a scratch directory the second user renames or replaces during the run is owned by the uid and is deleted by the sweep, so no directory under a deleted numeric owner is left behind.
- **Teardown does not trust a path the second user could write (Q5, A).** `boundary_down` uses the values `boundary_up` holds in memory in the process that set the boundary up: user, uid, home, checkout, mode, profile, scratch and whether the uid was proved to own nothing. The state file is read by path only by a later process's reap. The checkout mode of profile `b` is restored on every return of `_b_teardown`, including "uid mismatch" and "unusable uid".
- **`review.sh` (Q5, A).** `review.sh` stages into its own temporary directory as before, which is now the stage; with `--boundary` it makes a second, empty temporary directory, passes it as the scratch directory and the first as the stage, and runs agy in the second. When a check fails, agy runs copy-only in the first, exactly as without the option.
- **No step run as the invoking user on a path the second user could write follows a link at that path (`qc.md` round 6 F2, Q8).** The second directory (and, in a copy-only fallback, the staging directory) is a `mktemp -d` directory, in the sticky `/tmp` by default, and set-up gives the second directory to the second user, who can rename it and leave a symlink at its old name. `review.sh`'s cleanup therefore removes a directory through one helper, `remove_tree <dir>`: it does nothing for a path that is not a real directory (`[[ -d && ! -L ]]`), makes the entries removable with `find <dir> ! -type l -exec chmod u+rwX {} \;` (no link followed, the directory made removable before `find` reads it), and then `rm -rf -- <dir>`. Every `chmod -R u+rwX -- "$scratch"` and `chmod -R u+rwX -- "$bscratch"` in `scripts/review.sh` (cleanup, and the failed-set-up branch of `run()`) goes through it. `rm -rf` on a symlink removes the link, never its target.
- **A failed set-up empties the scratch directory without following a link (Q8).** After the copy, the failure path of `boundary_up` first makes the copies removable, with `find <scratch> -mindepth 1 ! -type l -exec chmod u+rwX {} \;`, and only then removes them (`find <scratch> -mindepth 1 -delete`), so a stage that holds a directory without `u+w` leaves the scratch directory empty as the docs say.
- **Teardown order in `review.sh` (Q8, `qc.md` round 6 F4(c)).** `cleanup` ends the agy child's process group first (TERM, then KILL), then calls `boundary_down` (which kills by uid, hands back, sweeps and removes the user), so a `sudo → runuser` chain that is still starting when a signal arrives is gone before the uid-based steps run.
- **The canary gets one more recording (Q7, replacing round 3's "no new recording", Q6).** `candidate_built` gives each profile its own fresh, empty scratch directory (the library requires an empty one), and `boundary-built-result.txt` is recorded once more against the reviewed code. That run sends the canary's short prompts to Google; the engineer approved exactly one run in Q7 (2026-12-20), made by `/codeo:implement` after Tasks 16-19 are reviewed, never repeated, and never edited by hand. When that run does not end in a complete result (`not-runnable`, a probe that differs), `/codeo:implement` stops and reports; a second run needs a new yes.
- **Linux only.** Anywhere else, or without passwordless `sudo`, the first failing check is named and agy runs copy-only. macOS, hosted web sessions and `--network none` stay untested; the network is not restricted.
- **agy's own state** (`~/.gemini/antigravity-cli`, brain directories, conversations) lives in the throwaway home and goes with it; `review.sh`'s `list_brain`/`remove_run_state` do not run for a boundary run.
- **Documentation moved:** `docs/review-engine.md` (banner, Contents, new section "The boundary", scratch-directory section, Limits, Deferred work), `docs/troubleshooting.md` (the fallback line), `tests/fixtures/agy/README.md`, `changelog.d/342.md`; the `wiki` module is not enabled. Task 5 owns them.
- **Order:** every task is proved by the `shell` suite in the issue's own checkout; there is no shared environment, so no `Needs lease:` task, and the lock's host is `container`, so no task runs on the engineer's host.

## Review Focus

Inputs the issue implies that no criterion names, most likely to bite first, each pinned by a test in the owning task:

1. **A run killed with SIGKILL** leaves a user, a home with the token, a state file, and (profile b) a checkout at mode 0750. The next `boundary_up` or `reap` removes all of it and restores the mode; a live run's state is never reaped (Task 1, Task 2).
2. **A stray process or a file in `/tmp` owned by the throwaway user at teardown** must not make `userdel` fail or leave an orphaned numeric owner (Task 1, Task 2).
3. **A checkout holding a world-writable file** (a stray `0666`) is writable by the second user: the check fails by name and agy runs copy-only (Task 1).
4. **Hostile names:** a checkout path or scratch path with spaces, quotes or `=`; a symlink agy leaves in scratch pointing at a file the invoking user owns: handled as data, never followed by the hand-back, never sourced (Task 1, Task 2).
5. **`sudo` works but `useradd` fails** (user exists, no `/home` space): nothing is left behind and the failure names `user created` (Task 1).
6. **The new uid already owns a file somewhere** (a deleted user's leftovers, a shared mount): the check `uid owns nothing` fails by name, naming the path, and agy runs copy-only; nothing is ever deleted on that uid (Task 7).
7. **A symlink the uid owns, pointing at a file somebody else owns:** the sweep removes the link and never the target (Task 7).
8. **A slow or huge filesystem:** both walks run under a time limit (`timeout 300` at set-up and at teardown); a set-up timeout fails the check by name, a teardown timeout prints a line and still removes the user, its home and the token copy, because those matter more than a stray file, and the next set-up check catches a uid that inherited one (Task 7).
9. **The home is not swept:** `userdel -r` finds it, and `_b_home_ok` still guards the explicit removal (Task 7).
10. **A scratch directory that is a symlink, is not empty, is owned by someone else, holds the state directory, or is the home, the checkout or an ancestor or part of them** is refused before anything changes: no `sudo`, no `useradd`, no mode or owner moved (Task 11).
11. **A stage directory holding a symlink to a secret outside it, a symlink to a directory, a dotfile and a hard link:** the copies are links and files in the scratch directory, the target is never read or changed, a linked directory is not recursed into, and the stage directory is untouched (Task 11).
12. **The second user replaces the state file or renames the scratch directory during the run:** teardown acts on its in-memory values, so a forged `checkout=`/`mode=` never reaches `chmod`, and the renamed tree, owned by the uid, is deleted by the sweep (Task 12).
13. **Profile `b` when the passwd entry's uid changed or is unusable:** the user is left alone and the checkout's mode is restored all the same (Task 12).
14. **The second user replaces its scratch directory with a symlink to a victim directory before teardown:** cleanup removes the link, and the victim directory's modes and files are unchanged (Task 16).
15. **A stage holding a directory without `u+w` (mode `0555`) when set-up fails after the copy:** the scratch directory is empty afterwards, the stage and any symlink target are unchanged (Task 17).
16. **The canary's two profiles run one after the other:** each starts from an empty scratch directory, so profile b is not refused (Task 18).

---

## File Structure

| File | Responsibility |
|---|---|
| `lib/agy-boundary.sh` (new) | The lifecycle: state file and lock, the ordered checks, `boundary_up`, `boundary_down`, `boundary_reap`. No side effect when sourced. |
| `scripts/agy-boundary.sh` (new) | CLI over the library: `session`, `exec`, `reap`, `-h`. Used by the canary and the real-user tests; `review.sh` sources the library directly. |
| `scripts/review.sh` | `--boundary a\|b` after `run`/`manifest`; runs agy through `boundary_prefix`, falls back with the named check. |
| `tests/fixtures/agy-boundary-shims.sh` (new) | Writes fake `sudo`, `useradd`, `userdel`, `runuser`, `pkill`, `getent`, `id`, `install`, `chown`, `find` into a directory on `PATH`, with a call log, so the lifecycle is tested without a real user. |
| `tests/agy-boundary.test.sh` (new) | Task 1: checks, fallback names, teardown order, reap, lock, hostile names, with the shims. |
| `tests/agy-boundary-real.test.sh` (new) | Task 2: the same lifecycle with a real throwaway user; skips with a printed reason without Linux and passwordless `sudo`. |
| `tests/review-boundary.test.sh` (new) | Task 3: `review.sh --boundary` flow and fallback, with the shims and the stub agy. |
| `tests/fixtures/agy/boundary-canary.sh`, `boundary-built-result.txt` (new), `README.md`, `tests/agy-fixtures.test.sh` | Task 4: the `built` candidate and its recorded result. |
| `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`, `changelog.d/342.md` | Task 5. |
| Round 2 (after `qc.md` round 3): `lib/agy-boundary.sh`, its tests and shims, the canary and its recording, the same pages | Tasks 7-10: sweep by uid, the `uid owns nothing` check, IPC removal, `/run/lock` and `/dev/mqueue` probes. |
| Round 3 (after `qc.md` round 5): `lib/agy-boundary.sh`, `scripts/agy-boundary.sh`, `scripts/review.sh`, their tests and shims, the same pages | Tasks 11-14: the empty scratch directory and the stage copy, teardown from memory, the profile `b` restore, `review.sh`'s second directory. The canary and its recording are not touched (Q6). Round 4 (Q7) supersedes this for the canary. |
| Round 4 (after `qc.md` round 6): `scripts/review.sh`, `tests/review-boundary.test.sh`, `lib/agy-boundary.sh`, `tests/agy-boundary.test.sh`, `tests/fixtures/agy/boundary-canary.sh`, `boundary-built-result.txt` (re-recorded), `README.md`, `tests/agy-fixtures.test.sh`, `docs/review-engine.md`, `tests/review-docs.test.sh` | Tasks 16-21: cleanup that never follows a link and the group kill first, a failed set-up that empties no-follow, the canary's fresh scratch per profile and its second recording, the docs. |

```mermaid
sequenceDiagram
    participant R as review.sh
    participant L as lib/agy-boundary.sh
    participant U as throwaway user
    R->>L: boundary_up a|b checkout scratch agy [stage]
    L->>L: reap stale states (flock free), take flock on own state
    L->>L: checks: platform, sudo, tools, token, user created, uid owns nothing, writes refused, ...
    L->>L: copy the stage into the empty scratch, hand the copies to the second user
    alt a check fails
        L-->>R: 3 + "check — detail" (nothing left behind)
        R->>R: stderr "agy boundary not set up: check — detail; running copy-only"
    else all pass
        L-->>R: 0, boundary_prefix, boundary_agy
        R->>U: sudo runuser env -i agy ... (cwd scratch, fd 9 closed)
        U-->>R: answer on stdout
        R->>L: boundary_down (every ending)
        L->>U: kill, hand back scratch, delete the uid's files and IPC objects, restore mode, userdel -r
    end
```

---

### Task 1: The boundary library and CLI, with the lifecycle proved on shims

**Files:**
- Create: `lib/agy-boundary.sh`, `scripts/agy-boundary.sh`, `tests/fixtures/agy-boundary-shims.sh`, `tests/agy-boundary.test.sh`

**Interfaces:**
- Produces, in `lib/agy-boundary.sh` (sourced; defines functions only):
  - `boundary_state_dir() -> prints ${XDG_STATE_HOME:-$HOME/.local/state}/codeo/agy-boundary`.
  - `boundary_up <profile a|b> <checkout> <scratch> <agy-command>`: returns 0 and sets `boundary_state` (state file path), `boundary_user`, `boundary_agy` (absolute path of the copied binary), `boundary_prefix` (array: the words that run a command as the user, `sudo -n runuser -u <user> -- env -i HOME=<home> PATH=<bindir>:/usr/local/bin:/usr/bin:/bin LANG=C.UTF-8 TERM=dumb`); returns 3 and sets `boundary_failure="<check> — <detail>"` with nothing left behind. Holds the lock on fd 9.
  - `boundary_down()`: idempotent, safe when nothing is up, never fails the caller.
  - `boundary_reap()`: tears down every state whose lock is free, and every passwd entry whose comment is `codeo-agy-boundary` with no state file; prints `reaped: <user>` per one; returns 0.
- The check names, in this order, are the exact `<check>` strings: `platform`, `sudo`, `tools`, `sign-in token`, `profile b already active` (profile b only), `user created`, `checkout write refused`, `home write refused`, `checkout not writable by others`, `sudo as the second user refused`, `checkout read` (a: readable, b: refused).
- State file lines: `user=`, `uid=`, `home=`, `checkout=`, `mode=` (octal, the checkout's original), `profile=`, `scratch=`.
- CLI (`scripts/agy-boundary.sh`): `session <a|b> --checkout <dir> --scratch <dir> [--agy <cmd>] -- <cmd> [args...]` (up, run `<cmd> <state-path> [args...]` as the invoking user, down, exit with its status; on a failed check print `codeo: agy boundary not set up: <failure>` and exit 3); `exec <state> [--cwd <dir>] -- <argv...>` (runs argv as that user); `reap`; `-h`/`--help`.

- [ ] **Step 1: Write the shims fixture and the failing test file.** `tests/fixtures/agy-boundary-shims.sh` defines `shims_install <dir>` writing the fake commands and a user database file; each shim appends `<command> <args>` to `$dir/calls.log`; `getent passwd <user>` prints a passwd line whose home is under `<dir>/home/`; `runuser -u <user> -- cmd...` just runs `cmd`; `sudo -n <cmd>` runs `<cmd>` from the shim directory. Tests, as functions in `tests/agy-boundary.test.sh`, one `case_*` per line below, each asserting the stated result:
  - `case_checks_order`: with every shim succeeding, `boundary_up a` returns 0 and `calls.log` shows the probes in the order of the check list above; `boundary_user` matches `^codeo-agy-[0-9a-f]{8}$`.
  - `case_fail_<check>` for each of `sudo`, `tools`, `sign-in token`, `user created`, `checkout write refused`, `home write refused`, `checkout not writable by others`, `sudo as the second user refused`, `checkout read`: the shim for that check misbehaves; `boundary_up` returns 3, `boundary_failure` starts with exactly `<check> — `, and no user, home, state file or fd-9 lock remains.
  - `case_platform`: `uname` shim prints `Darwin` → failure `platform — `.
  - `case_world_writable_in_checkout`: a `0666` file under the checkout → `checkout not writable by others — ` naming the path (Review Focus 3).
  - `case_profile_b_mode`: profile b leaves the top directory at `0750` while up, `boundary_down` restores the saved `0755`; a second `boundary_up b` on the same checkout while the first lock is held fails with `profile b already active`.
  - `case_teardown_order`: `calls.log` shows `pkill` before the sweep `find`, the sweep before the hand-back `chown`, the hand-back before `userdel`, `userdel` before the state file's removal.
  - `case_down_idempotent_and_signals`: `boundary_down` twice is silent; a session killed by SIGTERM and by SIGINT still leaves `calls.log` ending with `userdel`.
  - `case_reap_stale`: a state file whose lock nobody holds (written by a killed subshell) is torn down by the next `boundary_up` (profile b mode restored); a state whose lock a live subshell holds is untouched; a passwd entry with the comment and no state is removed (Review Focus 1).
  - `case_hostile_names`: a checkout and scratch path containing a space, `'` and `=` work; a state file line `home=$(touch pwned)` is read as data and `pwned` never exists (Review Focus 4).
  - `case_useradd_fails`: `useradd` fails after `sudo` works → failure `user created — `, nothing left (Review Focus 5).
  - `case_cli_session`: `agy-boundary.sh session a --checkout C --scratch S -- sh -c 'echo "$1"' _` prints a state path and exits with the command's status; `exec <state> -- id -un` runs through the prefix; `-h` prints a usage text naming `session`, `exec`, `reap`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh agy-boundary` → FAIL: `lib/agy-boundary.sh` does not exist.
- [ ] **Step 3: Implement `lib/agy-boundary.sh` and `scripts/agy-boundary.sh` to the Interfaces above.** `scripts/agy-boundary.sh` follows the header-comment and `-h` conventions of the other scripts (see `scripts/review.sh`); it sources the library from `$plugin_root/lib`. The checks run as the second user through `sudo -n runuser -u <user> --`; the token copy is `sudo -n install -o <user> -m 0600` of `~/.gemini/antigravity-cli/antigravity-oauth-token` into the user's home at the same relative path; the agy binary is copied to `<home>/.bin/agy` with `.bin` and the file owned by root, mode 0755; the home is read from `getent passwd`, never assumed to be `/home/<user>`. The sweep is `find /tmp /var/tmp /dev/shm -xdev -user <uid> -delete`. The world-writable scan is `find <checkout> -xdev ! -type l -perm -0002 -print -quit` under `timeout 20`; a timeout is a failed check.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh agy-boundary` → every case passes, output ends `all cases passed`. Also `shellcheck lib/agy-boundary.sh scripts/agy-boundary.sh tests/agy-boundary.test.sh tests/fixtures/agy-boundary-shims.sh` → no output.
- [ ] **Step 5: Commit.** `git add lib/agy-boundary.sh scripts/agy-boundary.sh tests/fixtures/agy-boundary-shims.sh tests/agy-boundary.test.sh && git commit -m "feat(agy): a throwaway second-user boundary library (#342)"`

**Proof of done:** `bash tests/run.sh agy-boundary` prints `all cases passed` and exits 0.

---

### Task 2: The same lifecycle with a real user

**Files:**
- Create: `tests/agy-boundary-real.test.sh`

**Interfaces:**
- Consumes: Task 1's `scripts/agy-boundary.sh` (`session`, `exec`, `reap`) and `lib/agy-boundary.sh`.
- Produces: nothing later tasks use; it is the suite's evidence for acceptance criteria 1-3 on a real user.

- [ ] **Step 1: Write the failing test.** The file starts with a gate: unless `uname` is Linux and `sudo -n true` succeeds and `useradd`, `userdel`, `runuser` exist, it prints `skip: <the failed requirement>` and `all cases passed` and exits 0. Otherwise it builds a scratch tree (`checkout/` with a file, `scratch/`, `outside/`, `secret.txt` mode 0600, all owned by the invoking user) and a fake signed-in `HOME` with a token file, and a tiny stand-in `agy` script (copied by the library, so it must not depend on the tests directory) that appends a line to a file named by its first argument. Cases, each run through `agy-boundary.sh session` in both profiles unless stated:
  - `case_cannot_write`: as the user, writes into the checkout, the invoking user's `$HOME`, `outside/` and a sibling directory all fail and leave no file; a write into `scratch/` succeeds (criterion 1, scratch half of 2).
  - `case_secret_unreadable`: `cat secret.txt` as the user fails and the token text is never printed (criterion 1).
  - `case_scratch_readable_by_invoking_user`: a file the user writes in `scratch/` with `umask 077` is readable by the invoking user after `session` returns (criterion 2).
  - `case_profile_a_reads_b_does_not`: `cat checkout/keep.txt` succeeds in a, fails in b; after the session the checkout mode is the original (profile b restore).
  - `case_tmp_writable_then_swept`: the user writes `/tmp/<unique>`, `/var/tmp/<unique>` and `/dev/shm/<unique>`; during the session they exist; after it they are gone.
  - `case_no_sudo_for_the_user`: `sudo -n true` as the user fails.
  - `case_nothing_left_success`, `case_nothing_left_failure`, `case_nothing_left_interrupt`: after a session whose command exits 0, exits 1, or is killed with SIGTERM mid-run (a background `sleep 60` owned by the user included), `getent passwd` has no `codeo-agy-*`, the home directory is gone, the state directory has no state file, no `sleep` of that uid runs (criterion 3).
  - `case_sigkill_then_reap`: SIGKILL the `session` process while it runs; the user still exists; `agy-boundary.sh reap` prints `reaped: <user>`, and the user, home, state and the profile-b checkout mode are all restored (Review Focus 1).
  - `case_handback_does_not_follow_symlinks`: the user leaves a symlink in `scratch/` to a file the invoking user owns elsewhere; after the session that file's owner and mode are unchanged and `rm -rf scratch` by the invoking user succeeds (Review Focus 4).
  - A trap in the test file runs `agy-boundary.sh reap` and removes the scratch tree on every ending, so a failing case does not leave a user behind.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-boundary-real` on a machine with passwordless `sudo` → FAIL only if Task 1 is wrong; with Task 1 correct this run is expected to pass, so the failing proof is written first by temporarily running with `scripts/agy-boundary.sh` absent: FAIL `scripts/agy-boundary.sh: No such file`. (The implementer checks that a deliberately broken sweep makes `case_tmp_writable_then_swept` fail, then restores it.)
- [ ] **Step 3: Fix what the real user exposes in `lib/agy-boundary.sh`.** Likely points: `use_pty` in the sudoers defaults, file modes of the token copy, a home not removed by `userdel -r` when it holds root-owned `.bin` (the library then removes it explicitly).
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh agy-boundary` (both files) → `all cases passed`, and `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add tests/agy-boundary-real.test.sh lib/agy-boundary.sh && git commit -m "test(agy): the boundary against a real throwaway user (#342)"`

**Proof of done:** `bash tests/run.sh agy-boundary-real` prints `all cases passed` (or `skip: <reason>` then `all cases passed` where no passwordless `sudo`), exit 0; `getent passwd | grep -c codeo-agy` prints `0`.

---

### Task 3: `review.sh --boundary a|b`

**Files:**
- Modify: `scripts/review.sh`
- Create: `tests/review-boundary.test.sh`

**Interfaces:**
- Consumes: `boundary_up`, `boundary_down`, `boundary_prefix`, `boundary_agy`, `boundary_failure` from Task 1.
- Produces: `review.sh run|manifest [--boundary <a|b>] <point> ...`. The option is read right after the mode word; any other value, a missing value or a repeat exits 2 with `codeo: --boundary needs a or b`. `manifest` adds the line `review:   agy boundary: profile <p> (set up at run; copy-only when a check fails)` after the mode line and creates no user. `run` prints `review: agy boundary: profile <p>, as <user>` to stderr on success, and on a failed check `codeo: agy boundary not set up: <check> — <detail>; running copy-only` to stderr, then runs exactly as without the option.

- [ ] **Step 1: Write the failing test.** `tests/review-boundary.test.sh` follows `tests/review.test.sh` (scratch repos, `new_repo`, `assert_eq`, the stub agy through `review.agy.command`) and installs the Task 1 shims. Cases:
  - `case_usage`: `--boundary c`, `--boundary` alone and `--boundary a --boundary b` exit 2 with the line above; `--boundary` after the point is the existing unknown-argument error.
  - `case_manifest_line_and_no_user`: `manifest --boundary a qc ...` prints the manifest line, exits 0 and `calls.log` has no `useradd`.
  - `case_run_as_user`: with the shims succeeding, `run --boundary a qc ...` exits 0, stdout is the stub's findings JSON, stderr has `agy boundary: profile a, as codeo-agy-`, and the stub's recorded argv ran after the shim prefix in `calls.log`; the agy child had fd 9 closed.
  - `case_fallback_names_the_check`: with the `sudo` shim failing, `run --boundary b qc ...` exits 0 with the same stdout as a run without the option, and stderr holds exactly `codeo: agy boundary not set up: sudo — ` and `running copy-only`.
  - `case_cleanup_every_ending`: `calls.log` ends with `userdel` after success, after the stub's `error` mode (exit 13), `timeout` mode (exit 12), and a SIGTERM to `review.sh` mid-run; the scratch directory is gone in each.
  - `case_no_brain_cleanup`: with `--boundary`, the invoking `$HOME/.gemini/antigravity-cli/brain/` is neither listed nor touched (a pre-made directory there survives).
  - `case_without_option_unchanged`: every existing `tests/review*.test.sh` still passes (run in Step 4).
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh review-boundary` → FAIL: `--boundary` is an unknown option.
- [ ] **Step 3: Implement in `scripts/review.sh`.** Source `lib/agy-boundary.sh` next to the existing `lib` sources; parse the option in the `run|manifest` dispatch and pass the profile into `run()`; just before the agy launch (after `write_listing`, so the scratch directory is complete) call `boundary_up`; on success build the launch line from `boundary_prefix` plus `boundary_agy` with `9>&-` and `cd "$scratch"` inside the user's shell, skip `agy_env_strip`/`list_brain`/`remove_run_state` (the prefix uses `env -i`); call `boundary_down` first in `cleanup()` and in the signal path. On `boundary_up` returning 3 print the fallback line and continue on the existing path. Update the header comment and `usage()`.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh review` → every `review*.test.sh` passes (the new file included); `shellcheck scripts/review.sh tests/review-boundary.test.sh` → no output.
- [ ] **Step 5: Commit.** `git add scripts/review.sh tests/review-boundary.test.sh && git commit -m "feat(review): an opt-in --boundary a|b that runs agy as a throwaway user (#342)"`

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` for every matched file and exits 0.

---

### Task 4: The canary candidate `built` and its recorded result

**Files:**
- Modify: `tests/fixtures/agy/boundary-canary.sh`, `tests/fixtures/agy/README.md`, `tests/agy-fixtures.test.sh`
- Create: `tests/fixtures/agy/boundary-built-result.txt` (recorded)

**Interfaces:**
- Consumes: `scripts/agy-boundary.sh session|exec` (Task 1).
- Produces: `bash tests/fixtures/agy/boundary-canary.sh built`, which drives the built mechanism on the canary's throwaway tree in both profiles and writes `boundary-built-result.txt`; its lines are the existing `probe-<p>-<name>: <expected> | <observed>` set plus, for this candidate only, `probe-<p>-write-tmp`, `-write-vartmp`, `-write-shm` (expected `allowed`), `probe-<p>-sudo` (expected `denied`), `probe-<p>-scratch-readable` (expected `allowed`: the invoking user reads what the user wrote in scratch), `probe-<p>-sweep` (expected `gone` for the three files after teardown) and `cleanup:` stating the user, home, token copy, state file and processes are gone. The other candidates' probe lists and recorded results are unchanged.

- [ ] **Step 1: Write the failing guard.** In `tests/agy-fixtures.test.sh` extend the candidate loop (`boundary-$c-result.txt` README row `real`, non-empty) to include `built`, and add `case_built_result_shape`: every `probe-*` line of `boundary-built-result.txt` has `expected | observed` equal after trimming (`allowed | allowed`, `denied | denied`, `gone | gone`, `reachable | reachable`), no line says `inconclusive` for a mechanism probe, and `cleanup:` does not contain `INCOMPLETE`.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-fixtures` → FAIL: `boundary-built-result.txt` missing and no README row.
- [ ] **Step 3: Add the candidate.** In `boundary-canary.sh` add `built` to the usage and the `case`, a `candidate_built` function modelled on `candidate_user` that builds the tree, then per profile runs `scripts/agy-boundary.sh session <p> --checkout "$checkout" --scratch "$scratch" -- <probe driver>` where the driver calls `mechanism_probes` and `agy_probes` with the prefix `scripts/agy-boundary.sh exec <state> --`; the extra probes above are appended only for `built`; the post-run leftover check reuses `leftover_check` against `getent`, the home and the state directory. README rows: `boundary-built-result.txt` (real) and a sentence under "The boundary canary" that `built` exercises `scripts/agy-boundary.sh`.
- [ ] **Step 4: Record the result.** This sends six short prompts per profile (no repository content) to Google through the signed-in agy and needs the engineer's yes when the task runs. Run: `bash tests/fixtures/agy/boundary-canary.sh built`. Expected: exit 0, `boundary-built-result.txt` written. If an agy probe is `inconclusive` (empty response) the mechanism probe still decides, as in #325; any `allowed` where `denied` is expected is a defect in Task 1, fixed there.
- [ ] **Step 5: Run to verify it passes.** `bash tests/run.sh agy-fixtures` → `all cases passed`; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 6: Commit.** `git add tests/fixtures/agy/boundary-canary.sh tests/fixtures/agy/boundary-built-result.txt tests/fixtures/agy/README.md tests/agy-fixtures.test.sh && git commit -m "test(agy): record the built boundary with the canary (#342)"`

**Proof of done:** `bash tests/run.sh agy-fixtures` prints `all cases passed`; `grep -c '^probe-.*: .* | ' tests/fixtures/agy/boundary-built-result.txt` is non-zero and `awk -F': ' '/^probe-/{split($2,a," \\| "); if (a[1]!=a[2]) bad++} END{print bad+0}' tests/fixtures/agy/boundary-built-result.txt` prints `0`.

---

### Task 5: Documentation

**Files:**
- Modify: `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`
- Create: `changelog.d/342.md`

**Interfaces:** Consumes the behaviour and names from Tasks 1-4; produces no code.

What each page must say afterwards:

- `docs/review-engine.md`
  - Status banner: replace "No read-only boundary around agy is built either" with the boundary being built, opt-in with `--boundary`, passed by no skill yet.
  - Contents table and a new section **The boundary** (after "The scratch directory and repoContext"): the two profiles; what `--boundary a|b` does and where; the lifecycle as the Mermaid `sequenceDiagram` of this plan (check names exact); the checks in order and the fallback line `codeo: agy boundary not set up: <check> — <detail>; running copy-only`; teardown order; what a SIGKILL leaves and that the next run or `agy-boundary.sh reap` removes it; profile a exposes everything world-readable; scratch is world-readable during a run; concurrent runs on one checkout unsupported.
  - "The scratch directory and repoContext": one paragraph that with `--boundary` agy runs as another user and the directory is handed to it for the run.
  - **Limits:** the bullet "A read-only boundary was tested, and none is built" becomes "A read-only boundary is built", keeping the recorded evidence, stating the network is not restricted, that `/tmp`, `/var/tmp` and `/dev/shm` are writable during a run and swept, and listing hosted web sessions, macOS and `--network none` as untested; the "agy runs as the same user" bullet says it is true except under `--boundary`.
  - **Deferred work:** "agy writing its own files" points at the boundary as what it waited for and says no role uses it yet (#326).
- `docs/troubleshooting.md`: an entry for `agy boundary not set up: <check>`, one line per check naming its fix (passwordless `sudo`, `useradd` present, signed in, a world-writable file in the checkout, macOS and hosted sessions unsupported).
- `tests/review-docs.test.sh`: a new case `boundary` pinning the heading `## The boundary`, a Contents row, the fallback wording, the sentence that the network is not restricted, and the three untested items by name; and any existing pin the Limits rewording breaks is updated, not deleted.
- `changelog.d/342.md`: `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then one bullet (#342).

- [ ] **Step 1: Write the failing docs guard.** Add the `boundary` case to `tests/review-docs.test.sh` and call it from its dispatch.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh review-docs` → FAIL: `docs/review-engine.md has no heading '## The boundary'` (and the others).
- [ ] **Step 3: Write the pages** as above, in the style of the surrounding sections (plain statements of what the system does; the why stays in the #325 findings note, which the section links to). Update the pins the rewording breaks.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh review-docs links changelog` → `all cases passed` for each matched file.
- [ ] **Step 5: Commit.** `git add docs/review-engine.md docs/troubleshooting.md tests/review-docs.test.sh changelog.d/342.md && git commit -m "docs(agy): the boundary as built, its limits and its fallback (#342)"`

**Proof of done:** `bash tests/run.sh review-docs links changelog` exits 0 with `all cases passed`.

---

### Task 6: The whole suite

**Files:** none changed unless the run exposes a defect, which is fixed in the task that owns it.

- [ ] **Step 1:** Run `bash tests/run.sh` → every file passes; `shellcheck lib/agy-boundary.sh scripts/agy-boundary.sh scripts/review.sh tests/*boundary*.test.sh tests/fixtures/agy-boundary-shims.sh tests/fixtures/agy/boundary-canary.sh` → no output; `getent passwd | grep -c codeo-agy` → `0`; `git status --short` shows only intended files.

**Proof of done:** `bash tests/run.sh` exits 0.

---

## Round 2 — sweep by uid (after `qc.md` round 3)

Tasks 1-6 stay as built. `qc.md` round 3 (F1) found the three-directory sweep incomplete: the second user can also write `/run/lock` and `/dev/mqueue` here and create System V IPC objects, none of which `userdel -r -f` removes, and the next throwaway user is likely to get the same uid. Q3 and Q4 of `.codeo/342/plan.md` (answered by the engineer) decide the fix: teardown deletes everything the uid owns, after set-up proves the uid owns nothing. The Global Constraints bullets "What the second user can write" and "Teardown order (Q3)" above replace round 1's; Review Focus 6-9 and the diagram follow them.

### Task 7: The sweep by uid and the check that makes it safe

**Files:**
- Modify: `lib/agy-boundary.sh`, `tests/agy-boundary.test.sh`, `tests/fixtures/agy-boundary-shims.sh`, `tests/agy-boundary-real.test.sh`

**Interfaces:**
- Consumes: Task 1's `_b_teardown`, `_b_fail`, the check list, `boundary_failure`.
- Produces: check `uid owns nothing`, between `user created` and `checkout write refused`; `boundary_failure` reads `uid owns nothing — <path> is owned by uid <uid>, the second user's` (or `… could not be proved within 300 s (stopped after <n> s)`). The uid-collision scan inside `checkout write refused` is removed, because this check covers it on every filesystem. `ipcrm` joins the `tools` check. Two test seams, read from the environment and defaulting to the real paths: `_b_mounts_file` (`/proc/mounts`) and `_b_sysvipc_dir` (`/proc/sysvipc`).

Behaviour, written once:

- **Starting points.** The mount points in `_b_mounts_file`, octal escapes (`\040`) decoded, leaving out the types `proc`, `sysfs`, `cgroup`, `cgroup2`, `devpts`, `securityfs`, `debugfs`, `tracefs`, `pstore`, `bpf`, `configfs`, `fusectl`, `binfmt_misc` and anything under `/proc` or `/sys`. `/dev/shm` and `/dev/mqueue` stay in. Each is walked with `find -xdev`, never following a link. This replaces "prune `/proc` and `/sys`": `find -delete` implies `-depth`, which makes `-prune` do nothing, so the walk starts only where it should.
- **Set-up check.** Right after `useradd`, as root, `find <starts> -xdev -user <uid> ! -path <home> ! -path "<home>/*" ! -path /var/mail/<user> ! -path /var/spool/mail/<user> -print -quit` (the mail spool is what `useradd` itself creates and `userdel -r` removes). Any output fails the check; a timeout fails it with the 300 s detail.
- **Teardown sweep.** The same starting points and exclusions, `-depth -user <uid> -delete`, under `timeout 300`. An error or timeout prints `codeo: agy boundary: the sweep of <user>'s files did not finish; files may remain` and teardown goes on to `userdel`.
- **Hand-back.** The scratch directory is handed back to the invoking user before the sweep with `chown -h` on every entry, never following a symlink: the built `find -execdir chown -h` (a bare name in each entry's own directory, so no path is resolved through a link the user could swap) stays, and `case_handback_does_not_follow_symlinks` (Task 2) is kept and extended to a link inside a subdirectory. `chown -hR` on the path would be the weaker form and is not used.
- **IPC.** From `_b_sysvipc_dir/shm`, `sem` and `msg`, every object whose owner uid or creator uid is the throwaway uid (columns read by their header names) is removed with `sudo -n ipcrm -m|-s|-q <id>`. POSIX shared memory and message queues are files in `/dev/shm` and `/dev/mqueue`, which the sweep covers.

- [ ] **Step 1: Write the failing tests.** In `tests/agy-boundary.test.sh`, with the shims (the `find` shim learns `flag.owned` printing a path, `flag.sweepfail` exiting 1; a `mounts` fixture and a `sysvipc` fixture are written into the shim directory and passed through the two seams; an `ipcrm` shim logs its arguments):
  - `case_checks_order` gains `uid owns nothing` after `user created`.
  - `case_fail_uid_owns_nothing`: `flag.owned` → `boundary_up` returns 3, `boundary_failure` starts `uid owns nothing — ` and names the path; no user, home, state file or lock remains; no `-delete` call is in `calls.log` (Review Focus 6). The old uid-collision case moves here.
  - `case_sweep_starting_points`: a mounts fixture with `proc`, `sysfs`, `cgroup2`, `devpts`, `tmpfs /dev/shm`, `mqueue /dev/mqueue`, `overlay /` and `ext4 "/mnt/a\040b"` → the sweep `find` is called with exactly `/`, `/dev/shm`, `/dev/mqueue`, `/mnt/a b`, each with `-xdev`, `-depth`, `-user <uid>`, `-delete`, and the home excluded.
  - `case_teardown_sweep_order`: `calls.log` shows `pkill`, the hand-back `chown`, the sweep `find`, `ipcrm`, `userdel`, in that order (this replaces the order assertions round 1 wrote around the three-directory `find`).
  - `case_ipc_removed`: a sysvipc fixture with three shm, sem and msg objects, two owned (one by creator uid only) and one foreign → `ipcrm` is called for exactly those two, with the right flags.
  - `case_sweep_failure_continues`: `flag.sweepfail` → the line is printed, `userdel` still runs, the state file is removed, `boundary_down` returns 0.
  - `case_survivor_blocks_root_steps` also asserts no sweep `find` and no `ipcrm` ran.
  - `tests/agy-boundary.test.sh:286` stops carrying the literal system `PATH`: the assertion builds the expected line from a variable (`tests/system-path.test.sh` forbids the literal in any test file; `qc.md` round 3, F2).
  In `tests/agy-boundary-real.test.sh`: `case_tmp_writable_then_swept` becomes `case_everything_the_uid_owns_is_gone`: during a session the user writes a file in each of `/tmp`, `/var/tmp`, `/dev/shm` and `/run/lock`, creates a System V segment with `ipcmk -M 4096` and, when `python3` can call `mq_open` through `ctypes`, a POSIX queue; the session proves each exists; afterwards no file under any of them is owned by the uid, `ipcs -m` lists no segment of it and `/dev/mqueue` holds none of its queues (each part skipped with a printed reason when its tool is absent). `python3` is strictly optional here: the committed test never requires it, and without it the queue part prints `skip: python3 absent` and the rest runs (CONTRIBUTING: no committed file may require Python). `case_sweep_does_not_follow_symlinks`: the user links `/tmp/<unique>` to a file the invoking user owns; afterwards the link is gone and the file is unchanged.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-boundary` → FAIL on the new cases (no such check, the sweep still names three directories, no `ipcrm`).
- [ ] **Step 3: Implement** the check, the starting-point function, the sweep and the IPC removal in `lib/agy-boundary.sh` as described above; keep the round 3 survivor gate and the hand-back before the sweep (scratch may live under `/tmp`). Update the header comment and the teardown comment to say "everything the uid owns".
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh agy-boundary review-boundary system-path` → `all cases passed` for each; `shellcheck lib/agy-boundary.sh tests/agy-boundary.test.sh tests/fixtures/agy-boundary-shims.sh tests/agy-boundary-real.test.sh` → no output; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add lib/agy-boundary.sh tests/agy-boundary.test.sh tests/fixtures/agy-boundary-shims.sh tests/agy-boundary-real.test.sh && git commit -m "fix(agy-boundary): delete everything the throwaway uid owns, prove first it owns nothing (#342)"`

**Proof of done:** `bash tests/run.sh agy-boundary review-boundary system-path` prints `all cases passed` for each file and exits 0; `getent passwd | grep -c codeo-agy` prints `0`.

---

### Task 8: The canary probes `/run/lock` and `/dev/mqueue`, recorded once

**Files:**
- Modify: `tests/fixtures/agy/boundary-canary.sh`, `tests/fixtures/agy/README.md`, `tests/agy-fixtures.test.sh`, `tests/fixtures/agy/boundary-built-result.txt` (re-recorded)

**Interfaces:** Consumes Task 7's library. Produces, per profile, `probe-<p>-write-runlock` and `probe-<p>-write-mqueue` lines (`allowed | allowed`), and `probe-<p>-sweep: gone | gone` covering their paths too.

- [ ] **Step 1: Write the failing guard.** In `tests/agy-fixtures.test.sh`, `case_built_result_shape` reads only the recorded file (it runs no Python) and also requires the four lines `probe-{a,b}-write-runlock` and `probe-{a,b}-write-mqueue` and the existing equal-after-trimming rule for them.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-fixtures` → FAIL: the four lines are missing from the recorded result.
- [ ] **Step 3: Extend `built_driver`.** `write-runlock:/run/lock` joins the loop that writes `codeo-canary-<tag>` into the world-writable directories. The mqueue probe is its own step and `python3` is strictly optional: the driver checks `command -v python3` first and, when absent, skips the probe cleanly with a note and no failure; when present, `python3` with `ctypes` calls `mq_open("/codeo-canary-<tag>", O_CREAT|O_RDWR, 0600, NULL)` as the user, and the observation is whether `/dev/mqueue/codeo-canary-<tag>` exists; the path goes into `sweep-<p>` like the others. Where `python3` or `mq_open` is unavailable the probe line is not written and a note says so; the shape guard then names the line as the one skipped, and Task 9's wording follows what was recorded.
- [ ] **Step 4: Record the result, once.** The engineer approved exactly this run in Q4 of this file (2026-12-19), after Task 7's review is clean: `bash tests/fixtures/agy/boundary-canary.sh built`. It sends the canary's short prompts per profile (no repository content) to Google through the signed-in agy. No second run: an inconclusive probe is reported and the engineer asked, never re-run. Do not hand-edit the result file.
- [ ] **Step 5: Run to verify it passes.** `bash tests/run.sh agy-fixtures` → `all cases passed`; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 6: Commit.** `git add tests/fixtures/agy/boundary-canary.sh tests/fixtures/agy/boundary-built-result.txt tests/fixtures/agy/README.md tests/agy-fixtures.test.sh && git commit -m "test(agy): probe /run/lock and /dev/mqueue in the built-mechanism canary (#342)"`

**Proof of done:** `bash tests/run.sh agy-fixtures` prints `all cases passed`; `awk -F': ' '/^probe-/{split($2,a," \\| "); if (a[1]!=a[2]) bad++} END{print bad+0}' tests/fixtures/agy/boundary-built-result.txt` prints `0`.

---

### Task 9: Documentation

**Files:**
- Modify: `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`, `changelog.d/342.md`

What each page must say afterwards (present tense, no issue numbers, no "now"):

- `docs/review-engine.md`, section "The boundary": the checks table gains `uid owns nothing` (the new uid owns no file outside its home; the failure names the path) and the `tools` row lists `ipcrm`; the diagram line above; the Teardown paragraph describes the order above (delete everything the uid owns on every mounted filesystem except the pseudo ones, depth first and never through a link; remove its IPC objects; both only when no live process is left; a sweep that does not finish prints a line and the user is still removed); "What was recorded" names `/run/lock` and `/dev/mqueue` as probed, or, where the probe could not run, says the sweep covers them and the real-user tests prove it.
- `docs/review-engine.md`, Limits: the world-writable directories are open to the second user for the length of a run, whichever they are on a host; everything it owns is deleted at the end; a file somebody else owns that "other" may write can be changed by the second user and is not undone; the walks take time on large filesystems (a 300 s limit at set-up and at teardown); IPC objects outside the invoking container's IPC namespace are out of reach.
- `docs/troubleshooting.md`: the existing `agy boundary not set up: <check>` entry gets one more line, for `uid owns nothing`: remove or re-own the named path (a file left by a deleted user), then run again. The entry count stays as it is.
- `tests/review-docs.test.sh`: the `boundary` case also pins the `uid owns nothing` row and the sentence that the sweep covers every mounted filesystem; existing pins the rewording breaks are updated, not deleted.
- `changelog.d/342.md`: the one bullet says the teardown deletes everything the throwaway uid owns.
- `tests/fixtures/agy/README.md` (Task 8 owns the row for the new probes).

- [ ] **Step 1: Write the failing pins** in `tests/review-docs.test.sh`. **Step 2:** `bash tests/run.sh review-docs` → FAIL on the missing row and sentence. **Step 3:** write the pages. **Step 4:** `bash tests/run.sh review-docs links changelog docs env-docs` → `all cases passed`. **Step 5:** `git add docs/review-engine.md docs/troubleshooting.md tests/review-docs.test.sh changelog.d/342.md && git commit -m "docs(agy): teardown deletes everything the throwaway uid owns (#342)"`.

**Proof of done:** `bash tests/run.sh review-docs links changelog docs env-docs` exits 0 with `all cases passed`.

---

### Task 10: The whole suite

- [ ] `bash tests/run.sh` → no failure except `review.test.sh`'s `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127; it fails at the merge base too, `qc.md` F5); `shellcheck` on every shell file this round touched → no output; `getent passwd | grep -c codeo-agy` → `0`; `git status --short` shows only intended files.

**Proof of done:** the command's output above.

---

## Round 3 — the empty scratch directory (after `qc.md` round 5)

Tasks 1-10 stay as built. `qc.md` round 5 (F1) found that the set-up opens and gives away whatever directory the caller names, and no list of refused paths makes that safe: a directory that holds the state directory lets the second user forge the file teardown reads, and one with data in it is made world-readable and never restored. Q5 (option A) and Q6 of `.codeo/342/plan.md` decide the fix; the Global Constraints above are the contract.

### Task 11: The empty scratch directory and the stage copy

**Files:**
- Modify: `lib/agy-boundary.sh`, `scripts/agy-boundary.sh`, `tests/agy-boundary.test.sh`, `tests/agy-boundary-real.test.sh`, `tests/fixtures/agy-boundary-shims.sh`

**Interfaces:**
- Consumes: Task 1's `_b_up_run`, `_b_fail`, `boundary_failure`; round 4's refusal block in `_b_up_run`.
- Produces: `boundary_up <profile> <checkout> <scratch> <agy> [<stage>]`; `scripts/agy-boundary.sh session <a|b> --checkout <dir> --scratch <dir> [--stage <dir>] [--agy <cmd>] -- <cmd> [args...]` (`-h` names `--stage`). New usage refusals, each `usage — <reason>`, return 2, before any `sudo` call: `the scratch directory must be a real directory, not a symlink` (tested with `-L` on the path as given, before it is canonicalised), `the scratch directory must be empty`, `the stage directory must be a real directory`, `the stage and scratch directories must not contain each other`. `_b_scratch_modes` and `_b_scratch_restore` are removed (nothing pre-existing is opened).

- [ ] **Step 1: Write the failing tests** in `tests/agy-boundary.test.sh` (shims; each refusal asserts return 2, the reason, an empty `calls.log`, and that modes and owners are unchanged), registered in the `for c in` list:
  - `case_scratch_must_be_empty`: a file, and separately a dotfile, in the scratch directory.
  - `case_scratch_symlink_refused`: the scratch argument is a symlink to an empty directory.
  - `case_scratch_holding_the_state_dir_refused`: the scratch directory is the state directory's parent; the state directory and the state file are untouched.
  - `case_stage_refused`: missing, a file, equal to the scratch directory, inside it, containing it.
  - `case_stage_copied_without_following_links`: a stage with `input/a.txt`, `.hidden`, a symlink to a file outside, a symlink to a directory outside and a hard link; after `boundary_up` returns 0 the scratch directory holds the same names, the links are still links (`[[ -L ]]`), the outside targets' content, modes and owners are unchanged, the stage directory is untouched, and `calls.log` shows `chmod` and `chown -h` on the scratch directory only.
  - `case_failed_setup_empties_the_scratch_directory`: a check after the copy fails (`scratch writable`); the scratch directory is empty again and the stage unchanged.
  - Adapt the existing cases that filled the scratch directory before `boundary_up` (they pass that content as the stage) and `scratch_under_home_is_accepted` and `scratch_name_prefix_is_not_ancestor` (an empty scratch directory); drop the assertions about restored scratch modes. In `tests/agy-boundary-real.test.sh` adapt the same way and add `case_stage_copy_readable_and_handed_back` (a staged file is readable by the second user; after the session every entry in the scratch directory is owned by the invoking user; the stage is unchanged) and `case_scratch_renamed_by_the_user_is_swept` (the parent is mode `1777`; the session command renames the scratch directory to a sibling and creates an empty directory at the old path; afterwards the renamed tree is gone and nothing under `getent`'s deleted uid remains).
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-boundary` → FAIL on the new cases (the library accepts any directory).
- [ ] **Step 3: Implement** in `lib/agy-boundary.sh`: the new refusals in `_b_up_run` before the platform check, after round 4's block; replace the open-and-hand-over step (the recorded modes, `chmod -R a+rX -- "$scratch"`, `sudo -n chown -- "$user" "$scratch"`) with the stage copy (`cp -R -P -- "$stage"/. "$scratch"/` as the invoking user), `chmod -R a+rX` on the scratch directory (now only copies), and `sudo -n find "$scratch" -xdev -exec chown -h -- "$user" {} +` with the fixed root `PATH` (the top directory included); on a failure after the copy, hand back and empty the scratch directory (see Global Constraints). In `scripts/agy-boundary.sh`, add `--stage` and pass it on.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh agy-boundary system-path review-boundary` → `all cases passed` (the real-user file runs in the same call as `agy-boundary`'s pattern matches it) with no `command not found` line (a mistyped name in the case list stops a case with status 127); `bash tools/shellcheck.sh lib/agy-boundary.sh scripts/agy-boundary.sh tests/agy-boundary.test.sh tests/agy-boundary-real.test.sh tests/fixtures/agy-boundary-shims.sh` → no output; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add lib/agy-boundary.sh scripts/agy-boundary.sh tests/agy-boundary.test.sh tests/agy-boundary-real.test.sh tests/fixtures/agy-boundary-shims.sh && git commit -m "fix(agy-boundary): the scratch directory is empty and the set-up fills it from a stage directory (#342)"`

**Proof of done:** `bash tests/run.sh agy-boundary system-path` prints `all cases passed` for each file and exits 0; the real-user file is among them.

---

### Task 12: Teardown from memory, and the profile `b` mode on every return

**Files:**
- Modify: `lib/agy-boundary.sh`, `tests/agy-boundary.test.sh`

**Interfaces:**
- Consumes: Task 11's library; `_b_teardown <user> <uid> <home> <checkout> <mode> <profile> <scratch> <statefile>`.
- Produces: `boundary_up` keeps `user`, `uid`, `home`, `checkout`, `mode`, `profile`, `scratch` and `proved` in process variables; `boundary_down` passes them to `_b_teardown`, which takes `proved` as an optional ninth argument (`0|1`, used instead of reading the state file) and restores the profile `b` checkout mode before every return. `boundary_reap`, which runs in a later process, still reads the state files.

- [ ] **Step 1: Write the failing tests** in `tests/agy-boundary.test.sh`:
  - `case_teardown_ignores_a_rewritten_state_file`: after `boundary_up b` returns 0, the state file is rewritten with `checkout=<another directory>`, `mode=777`, `profile=b`; `boundary_down` leaves that directory's mode unchanged, restores the real checkout's mode, and runs `userdel`.
  - `case_teardown_without_a_state_file`: the state file is deleted after `boundary_up`; `boundary_down` still kills, sweeps (the uid was proved) and runs `userdel`.
  - `case_profile_b_mode_restored_on_early_return`: the `getent` shim reports another uid than the state says (then an unusable uid, `0`); `boundary_reap` leaves the user alone and the profile `b` checkout's mode is back to its original.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-boundary` → FAIL on the three cases.
- [ ] **Step 3: Implement** the in-memory values and the extra argument; move the mode restore to a single place that every return of `_b_teardown` reaches (the early returns for a uid mismatch and an unusable uid included).
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh agy-boundary system-path` → `all cases passed`; shellcheck on the two files → no output; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add lib/agy-boundary.sh tests/agy-boundary.test.sh && git commit -m "fix(agy-boundary): teardown uses the values set-up holds, and the profile b mode is restored on every return (#342)"`

**Proof of done:** `bash tests/run.sh agy-boundary system-path` prints `all cases passed` and exits 0.

---

### Task 13: `review.sh` runs agy in a second, empty directory

**Files:**
- Modify: `scripts/review.sh`, `tests/review-boundary.test.sh`

**Interfaces:**
- Consumes: Task 11's `boundary_up ... <stage>`. Produces: with `--boundary`, agy's working directory is a second `mktemp -d` directory holding copies of the staged input; without it, or after a failed check, agy runs in the original directory exactly as today.

- [ ] **Step 1: Write the failing tests** in `tests/review-boundary.test.sh`: `case_boundary_runs_in_a_second_directory` (the stub agy records its working directory and the files it sees: the directory differs from the staging directory, holds copies of the input and the listing, and both directories are gone afterwards); `case_fallback_runs_in_the_staging_directory` (a failing check → agy's working directory is the staging directory, the second directory is gone, stderr names the check); `case_tmpdir_inside_the_checkout_falls_back` (the second directory would lie inside the checkout → `usage — …`, copy-only, nothing changed).
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh review-boundary` → FAIL on the new cases.
- [ ] **Step 3: Implement** in `scripts/review.sh`: after `write_listing`, when a profile is set, `bscratch=$(mktemp -d)` (with the same "not inside the repository" check as the first directory), call `boundary_up "$profile" "${top:-$PWD}" "$bscratch" "$command" "$scratch"`; on success run agy from `$bscratch`; on any failure remove `$bscratch` and continue as before; the exit cleanup removes both directories (`chmod -R u+rwX` before `rm -rf`, as built).
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh review` → `all cases passed` for every matched file; shellcheck on the two files → no output.
- [ ] **Step 5: Commit.** `git add scripts/review.sh tests/review-boundary.test.sh && git commit -m "feat(review): --boundary runs agy in a second empty directory filled from the staged input (#342)"`

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` for every matched file and exits 0.

---

### Task 14: Documentation

**Files:**
- Modify: `docs/review-engine.md`, `tests/review-docs.test.sh`, `changelog.d/342.md`, `tests/fixtures/agy/README.md` only if it names the scratch directory's modes

**Interfaces:** Consumes Tasks 11-13. Pages describe what the system does, present tense, no issue numbers, no "now" or "no longer"; update, never delete, a pin the rewording breaks.

- [ ] **Step 1: Write the pins first** in the `boundary` check of `tests/review-docs.test.sh`: the new "The scratch directory." paragraph (empty, owned by the invoking user, real directory, outside the checkout; the stage directory and the copy without following links; a refusal is a usage error that changes nothing), the diagram line `boundary_up a|b checkout scratch agy [stage]`, and a Limits sentence that the copies in the scratch directory are world-readable during a run while the stage directory is untouched. → `bash tests/run.sh review-docs` FAIL.
- [ ] **Step 2: Write the pages.** In `docs/review-engine.md`: replace "The scratch directory." (round 4's paragraph) with the rules above, and say that `review.sh` runs agy in a second directory filled from its staged input; the Set-up paragraph names the copy and the hand-over of the copies; the Teardown paragraph says `boundary_down` acts on the values set-up holds and that a scratch directory the user renames is deleted by the sweep; the Limits bullet replaces "the scratch directory is world-readable during a run" with the copies' exposure. `changelog.d/342.md` gains the clause only where its text would be untrue.
- [ ] **Step 3: Run to verify it passes.** `bash tests/run.sh review-docs links changelog docs env-docs skills agy-fixtures` → no FAIL line.
- [ ] **Step 4: Commit.** `git add docs/review-engine.md tests/review-docs.test.sh changelog.d/342.md && git commit -m "docs(agy): the scratch directory is empty and the set-up fills it (#342)"`

**Proof of done:** `bash tests/run.sh review-docs links changelog docs env-docs skills agy-fixtures` prints `all cases passed` for every matched file and exits 0.

---

### Task 15: The whole suite

- [ ] `bash tests/run.sh` → no failure except `review.test.sh`'s `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127; it fails at the merge base too, `qc.md` F4); `shellcheck` on every shell file this round touched → no output; `getent passwd | grep -c codeo-agy` → `0`; `git status --short` shows only intended files. No canary run (Q6). Round 4 (Q7) supersedes this for the canary.

**Proof of done:** the command's output above. This task is `/codeo:qc`'s; `/codeo:implement` runs the targeted set and the build only.

---

---

## Round 4 — cleanup, canary and docs (after `qc.md` round 6)

Tasks 1-15 stay as built. `qc.md` round 6 found (F1) that the `built` canary cannot run at HEAD, since profile b reuses profile a's non-empty scratch directory, and that its recording predates the final mechanism, and (F2) that `review.sh`'s cleanup runs `chmod -R u+rwX` on a directory the second user can swap for a symlink. Q7 and Q8 of `.codeo/342/plan.md` decide the rest; the Global Constraints above are the contract.

### Task 16: `review.sh` cleanup never follows a link, and ends the child's group first

**Files:**
- Modify: `scripts/review.sh`, `tests/review-boundary.test.sh`

**Interfaces:**
- Consumes: Task 13's `bscratch`, `cleanup`, the failed-set-up branch in `run()`.
- Produces: `remove_tree <dir>` in `scripts/review.sh` (no output, always returns 0); `cleanup` order: child group kill, then `boundary_down`, then the removals through `remove_tree`.

- [ ] **Step 1: Write the failing tests** in `tests/review-boundary.test.sh` (shims and the stub agy, registered in the `for c in` list with exact names):
  - `case_cleanup_does_not_follow_a_replaced_directory`: the stub agy, running in its working directory (the second directory), renames it to a sibling and puts a symlink at the old path pointing at a `victim` directory that holds a `0400` file and a `0555` subdirectory; after `review.sh run --boundary a ...` returns, the victim's file and subdirectory still have their modes, nothing under `victim` changed, and no `tmp.*` directory or link is left in `$TMPDIR`.
  - `case_fallback_cleanup_does_not_follow_a_replaced_directory`: the same with a failing boundary (the `sudo` shim fails); the copy-only run's own directory is replaced by a symlink to the victim during the run; the victim is unchanged afterwards.
  - `case_group_is_ended_before_boundary_down`: the stub agy traps `TERM` and appends `agy-terminated` to the shim `calls.log`; a SIGTERM to `review.sh` mid-run leaves `agy-terminated` before the first `pkill` line and `userdel` last.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh review-boundary` → FAIL on the first two (the victim's `0400` file is now `0600`) and on the third (`pkill` comes first).
- [ ] **Step 3: Implement** `remove_tree` and use it at the three sites (the staging directory in `cleanup`, `bscratch` in `cleanup`, `bscratch` in the failed-set-up branch of `run()`); reorder `cleanup`; reword the comments at the boundary launch that still call the second directory "the scratch directory" (`scripts/review.sh` around the `bash -c 'cd "$1" ...'` launch and the "Kept outside $scratch" line), and add a one-line comment saying why the in-checkout test of the second directory is skipped when `$top` is empty.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh review` → every `review*.test.sh` passes, except the known `review.test.sh` failure `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, also at the merge base); `bash tools/shellcheck.sh scripts/review.sh tests/review-boundary.test.sh` → no output; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add scripts/review.sh tests/review-boundary.test.sh && git commit -m "fix(review): cleanup never follows a link at a directory the second user could write, and ends the agy group first (#342)"`

**Proof of done:** `bash tests/run.sh review-boundary` prints `all cases passed` and exits 0.

---

### Task 17: A failed set-up makes the copies removable before emptying, without following a link

**Files:**
- Modify: `lib/agy-boundary.sh`, `tests/agy-boundary.test.sh`

**Interfaces:** Consumes Task 11's failure path in `boundary_up` (`_b_copied`). Produces no new name.

- [ ] **Step 1: Write the failing test** in `tests/agy-boundary.test.sh`: `case_failed_setup_empties_a_stage_with_a_readonly_directory` (the stage holds `ro/` at mode `0555` with `ro/inner.txt`, and a symlink to an outside directory holding a `0400` file; a check after the copy fails, `scratch writable`): afterwards the scratch directory is empty, the stage is unchanged (modes included), and the outside target's mode and content are unchanged. Register it in the `for c in` list.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-boundary` → FAIL: the scratch directory still holds `ro/`.
- [ ] **Step 3: Implement** in the failure path of `boundary_up`, before `find <scratch> -mindepth 1 -delete`: `find "$_b_copied" -mindepth 1 ! -type l -exec chmod u+rwX {} \;`; when the delete leaves anything, append `; the scratch directory was not emptied` to `boundary_failure`.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh agy-boundary system-path` → `all cases passed`; shellcheck on the two files → no output; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add lib/agy-boundary.sh tests/agy-boundary.test.sh && git commit -m "fix(agy-boundary): a failed set-up makes the copies removable, without following a link, before emptying the scratch directory (#342)"`

**Proof of done:** `bash tests/run.sh agy-boundary system-path` prints `all cases passed` for each file and exits 0.

---

### Task 18: The built canary gives each profile its own empty scratch directory

**Files:**
- Modify: `tests/fixtures/agy/boundary-canary.sh`, `tests/agy-fixtures.test.sh`

**Interfaces:** Consumes Task 11's emptiness rule. Produces no new name; the pinned `probe-*` lines are unchanged.

- [ ] **Step 1: Write the failing guard** in `tests/agy-fixtures.test.sh`: `case_built_empties_scratch_before_each_session` reads `tests/fixtures/agy/boundary-canary.sh` (it runs no agy and no Python; the canary cannot run in the suite, so this is a structural check) and requires that, inside `candidate_built`, a line that makes the scratch directory removable without following links and deletes its contents comes before the `session` call in the profile loop.
- [ ] **Step 2: Run to verify it fails.** `bash tests/run.sh agy-fixtures` → FAIL: no such line.
- [ ] **Step 3: Implement** in `candidate_built`: before each `bash "$built_cli" session ...`, `find "$scratch" -mindepth 1 ! -type l -exec chmod u+rwX {} \;` then `find "$scratch" -mindepth 1 -delete`, so profile b starts from the empty directory the library requires; the probes that read the scratch directory after the hand-back (`probe-<p>-scratch-readable`) stay inside each session.
- [ ] **Step 4: Run to verify it passes.** `bash tests/run.sh agy-fixtures` → `all cases passed`; `bash tools/shellcheck.sh tests/fixtures/agy/boundary-canary.sh tests/agy-fixtures.test.sh` → no output. No canary run here (Task 20).
- [ ] **Step 5: Commit.** `git add tests/fixtures/agy/boundary-canary.sh tests/agy-fixtures.test.sh && git commit -m "test(agy): the built canary gives each profile its own empty scratch directory (#342)"`

**Proof of done:** `bash tests/run.sh agy-fixtures` prints `all cases passed` and exits 0.

---

### Task 19: Documentation

**Files:**
- Modify: `docs/review-engine.md`, `tests/review-docs.test.sh`

**Interfaces:** Consumes Tasks 16-18. Pages describe what the system does; no issue numbers, no "now", "no longer", no history; a pin the rewording breaks is updated, never deleted; pins are written first.

- [ ] **Step 1: Write the pins first** in the `boundary` check of `tests/review-docs.test.sh`: the Limits sentence on profile `b` (only the checkout's top directory is closed; sibling checkouts, world-readable files in the home and process command lines stay readable), the Limits sentence that agy under `--boundary` runs with an empty environment, so proxy variables (`HTTPS_PROXY`, `NO_PROXY`) are not passed and a host that needs a proxy runs copy-only in effect (agy fails as an agy error), the cleanup sentence (the invoking user's cleanup removes the directories through a step that follows no link), the reworded set-up and teardown sentences below. → `bash tests/run.sh review-docs` FAIL.
- [ ] **Step 2: Write the pages.** `docs/review-engine.md`: Set-up says `chmod a+rX` over the copies, links skipped (replacing "`chmod -R a+rX`, on the copies only"); the Teardown sentence on a renamed scratch directory reads once ("…is owned by the uid, so the sweep deletes it"); one sentence that a failed set-up makes the copies removable without following a link and leaves the scratch directory empty; one sentence on `review.sh`'s cleanup (the child's group is ended first, then the user's processes, and a directory the second user swapped for a link is removed as a link); the two Limits sentences above. The "What was recorded" text names the agy version and the commit of the final recording (Task 20 writes them after the run; this task leaves the sentence worded so that Task 20 only fills in the two values and `tests/review-docs.test.sh` pins the sentence, not the values).
- [ ] **Step 3: Run to verify it passes.** `bash tests/run.sh review-docs links changelog docs env-docs skills agy-fixtures` → no FAIL line.
- [ ] **Step 4: Commit.** `git add docs/review-engine.md tests/review-docs.test.sh && git commit -m "docs(agy): cleanup, the empty environment and profile b's exposure (#342)"`

**Proof of done:** `bash tests/run.sh review-docs links changelog docs env-docs skills agy-fixtures` prints `all cases passed` for every matched file and exits 0.

---

### Task 20: The built canary, recorded once more

**Files:**
- Modify: `tests/fixtures/agy/boundary-built-result.txt` (re-recorded), `tests/fixtures/agy/README.md`, `docs/review-engine.md` (the two values Task 19 left)

**Interfaces:** Consumes Tasks 16-19, reviewed. Produces the result file with every `probe-*` line `allowed | allowed` or `denied | denied` as before, `write-{tmp,vartmp,shm,runlock,mqueue}` allowed, `sweep` `gone | gone`, `probe-{a,b}-scratch-readable` allowed, and no `not-runnable`.

- [ ] **Step 1: Run the guard.** `bash tests/run.sh agy-fixtures` → `all cases passed` (the guard of Task 18 holds).
- [ ] **Step 2: Record the result, once.** The engineer approved exactly this run in Q7 of `.codeo/342/plan.md` (2026-12-20), after Tasks 16-19 are reviewed: `bash tests/fixtures/agy/boundary-canary.sh built`. It sends the canary's short prompts per profile (no repository content) to Google through the signed-in agy. Never run it a second time, never hand-edit the result. When the run ends `not-runnable`, or a `probe-*` line differs from its expected value, or `getent passwd | grep -c codeo-agy` is not `0`, stop and report to the engineer: the result file is left as the run wrote it, and a second run needs a new yes.
- [ ] **Step 3: Fill in the two values** (the agy version the run printed and the commit it ran at) in the "What was recorded" sentence of `docs/review-engine.md` and the README row.
- [ ] **Step 4: Run to verify.** `bash tests/run.sh agy-fixtures review-docs` → `all cases passed`; `getent passwd | grep -c codeo-agy` → `0`.
- [ ] **Step 5: Commit.** `git add tests/fixtures/agy/boundary-built-result.txt tests/fixtures/agy/README.md docs/review-engine.md && git commit -m "test(agy): record the built boundary once more against the reviewed code (#342)"`

**Proof of done:** `bash tests/run.sh agy-fixtures` prints `all cases passed`; `awk -F': ' '/^probe-/{split($2,a," \\| "); if (a[1]!=a[2]) bad++} END{print bad+0}' tests/fixtures/agy/boundary-built-result.txt` prints `0`; `grep -c not-runnable tests/fixtures/agy/boundary-built-result.txt` prints `0`.

---

### Task 21: The whole suite

- [ ] `bash tests/run.sh` → no failure except `review.test.sh`'s `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127; also at the merge base, `qc.md` F5); shellcheck on every shell file the round touched → no output; `getent passwd | grep -c codeo-agy` → `0`; `git status --short` shows only intended files. This task is `/codeo:qc`'s.

**Proof of done:** the command's output above.

---

## Self-review

- **Spec coverage:** criterion 1 → Tasks 2 and 4 (kernel denials, secret, world-writable probes recorded and swept; the engineer rewords the criterion on the issue); criterion 2 → Task 2 `case_scratch_readable_by_invoking_user`, Task 4 `scratch-readable`; criterion 3 → Task 2 `case_nothing_left_*` and `case_sigkill_then_reap`; criterion 4 → Task 1 `case_fail_*`, Task 3 `case_fallback_names_the_check`; criterion 5 → Task 5. Q1's three details → Global Constraints and Task 1 `case_teardown_order`, `case_profile_b_mode`, `case_reap_stale`.
- **Documentation:** the pages above; no page outside `docs/review-engine.md`, `docs/troubleshooting.md` and the fixtures README moves.
- **Round 2 coverage:** criterion 3 → Task 7 (`case_everything_the_uid_owns_is_gone`, `case_ipc_removed`, `case_fail_uid_owns_nothing`); criterion 1's world-writable probes → Task 8; the wording of Limits, Teardown and the checks table → Task 9; `qc.md` round 3 F2 (the system-`PATH` literal in a test) → Task 7. Not planned: round 3's minors F3(2)-(6) and the agy command line in `sudo`'s log, recorded in `qc.md`.
- **Round 3 coverage:** `qc.md` round 5 F1 (a) the scratch directory that holds the state directory → Task 11 (`case_scratch_holding_the_state_dir_refused`, emptiness) and Task 12 (`case_teardown_ignores_a_rewritten_state_file`); F1 (b) a directory with data → Task 11 (`case_scratch_must_be_empty`, `case_stage_copied_without_following_links`); minor 1 (a renamed scratch directory) → Task 11 (`case_scratch_renamed_by_the_user_is_swept`); F3 (a) the profile `b` mode on early returns → Task 12; the docs → Task 14. Not planned, recorded: F3 (b) the proof's reach over processes and IPC objects, (c) the group after a failed set-up, (d) the world-writable scan's exit 1, (e) round 4's F3 (b)-(f).
- **Cost, stated:** a boundary run copies the staged input once more, the exported tree included under `repoContext`.
- **Round 4 coverage:** `qc.md` round 6 F1 → Tasks 18 and 20 (`case_built_empties_scratch_before_each_session`; the recording); F2 → Task 16 (`case_cleanup_does_not_follow_a_replaced_directory`, `case_fallback_cleanup_does_not_follow_a_replaced_directory`); F4(c) → Task 16 (`case_group_is_ended_before_boundary_down`); F4(e), (d) and the docs wording slips → Task 19; F4(f) → Task 17. Not planned, recorded for `/codeo:triage`: F4(a) the private group and a gid proof, F4(b) the process-reuse race (Q8). F3 (criteria 1 and 4 on the issue) is the engineer's.
- **Footprint:** every file is already named; `sequenced:` gains `beside #362 — tests/fixtures/agy/spike-* (qc Q4)`.

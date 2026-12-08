# Fix the open findings of the host launch service and the host pool — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the findings #267's and #268's QC left open are closed: a pool host whose Docker hangs is abandoned within a stated timeout, a caller without the key is refused by a test, key handling (`drop_line`, `CODEO_HOME`, the UID) and the ownership and legacy lookups are right, concurrent starts do not race, and the pages and tests that described or relied on the old behaviour are corrected (#291).

**Architecture:** Four scripts carry the behaviour: `codeo-serve.sh` (the service on the host), `codeo-pool.sh` (the pool on the home machine), `home-launch.sh` (the client in the home container) and `codeo` / `codeo-container.sh` (the CLI). Every task is test first in the script's own test file, with the stubs those files already use, and ends with the restamp the templates need. Order: the service (tasks 1-7), the pool (8-11), `codeo` itself (12), tests that depended on the machine (13), pages (14), the whole suite (15).

**Tech Stack:** bash 3.2-compatible scripts, the repository's `tests/*.test.sh` pattern, `ssh`/`ssh-keygen` and, where present, `sshd`.

**Spec:** none; the issue (`.codeo/291/issue.md`), the answers to Q1-Q8 and the decisions under `## Notes` in `.codeo/291/plan.md` are the design.

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Q1 shape | **One plan, one branch**, service first, then pool, docs last. | Two plans or two issues (both halves edit the same scripts and stamps). |
| Q2 F25 | **The volume name carries a short hash of the serve home when it is not the default `~/codeo`**; `codeo-container.sh home` derives the same name. The default keeps `codeo-serve-<owner>`: no migration. | Refuse the second install (the criterion asks for separate keys) · hash every name (every install migrates). |
| Q3 F39 | **The client bounds its status, ping and holds calls** with a bash 3.2 watchdog, 20 s by default (`CODEO_POOL_TIMEOUT`); `start` stays unbounded. A host that exceeds it is `docker did not answer`. | A service-side watchdog (needs every host updated) · both. |
| Q4 F31 | **A `mkdir` lock per issue** under the serve home, the pid inside, stale lock taken over. | `flock` (absent on stock macOS). |
| Q5 F4 | **No `from=`**; the README's stolen-key paragraphs already state the exposure. | An opt-in option · the bridge subnet (wrong on some engines and for pool hosts). |
| Q6 F8 | **The UID is read from the home image** (`id -u dev`) and sent to the volume writer; 1000 when it is not a number. | Documenting 1000. |
| Q7 F9 | **`lock_taken` checks that `.codeo/active` names issue N.** | Keeping the non-empty test. |
| Q8 F34 | **A real-`sshd` test that skips when `sshd` is absent**, plus a structural test of the key line that always runs. | A dev-image change · a structural test alone. |

```mermaid
flowchart TD
    A["start N on the pool"] --> B["ask each host: status N, bounded by CODEO_POOL_TIMEOUT"]
    B --> C{"answer?"}
    C -- "no answer, or the bound passed" --> D["skipped name: did not answer / docker did not answer"]
    C -- "serve: refused" --> E["skipped name: refused, reason quoted"]
    C -- "missing" --> F["usable"]
    C -- "stopped or running" --> G["stop: N is already on name"]
    D --> H{"any usable host?"}
    E --> H
    F --> H
    H -- no --> I["no host answered, exit 3"]
    H -- yes --> J["first usable host after the cursor: cursor written, then start, unbounded"]
```

## Global Constraints

- **Templates.** `codeo`, `codeo.1`, `codeo-container.sh`, `codeo-serve.sh` and `codeo-pool.sh` are edited in `templates/containers/.devcontainer/`, never in `.devcontainer/`; the `.sbx` and `.codeo/overlays` copies likewise from `templates/containers/`. `home-launch.sh` is edited in `.devcontainer/scripts/` (its source). `.devcontainer/README.md` is edited in place. After editing, in this order: `bash tools/man-embed.sh` (only when `codeo.1` changed), `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. The tests read the rendered copies in `.devcontainer/`, so a run before `--force` tests the old code. The init overlays are seeds: both copies (`.codeo/overlays/init.md`, `templates/containers/.codeo/overlays/init.md`) are edited by hand and are not stamped.
- **bash 3.2 and BSD tools** in `codeo-serve.sh`, `codeo-pool.sh` and `home-launch.sh`: no array literals, `mapfile`, `${v,,}`, `readlink -f`, `sed -i`, `stat -c`, `date -d`, `grep -P`, `xargs -r`, `tail --pid`; no `timeout` command is assumed (macOS has none). `tests/serve-portable.test.sh` scans for these.
- **Tests** run under `set -euo pipefail`; no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`). A new case in `tests/serve.test.sh` is a function `t_<name>` listed in its `cases=(` array; a stub's behaviour is switched through a file under `$SERVE_CTL`.
- **One test file is run with** `bash tests/run.sh <part of the file name>` (`serve.test` matches only `serve.test.sh`; `serve` also matches `serve-portable.test.sh`). The `shell` suite has no single-test `filter`, so each task's proof is its file's run and Task 15 runs the whole suite.
- **Compatibility.** The default install keeps its volume, key and `pool.conf`. A host still running the older service must keep working with the new client, so the new client reads only answers the old service already gives.
- **Invariants:** none configured. **Environment:** none configured, so no task carries a lease marker and none runs on the engineer's host. **Exclusive resources:** none (no file under `skills/**`).
- **Out of scope**, as the issue says: the live checks on a real Linux, macOS and WSL2 host; non-atomic `write_conf`; no lock on concurrent `add`; sequential `status` calls.
- **Documentation.** The pages that move are in Task 14. No wiki module is configured. `docs/quickstart.md`, `docs/first-workflow.md` and `docs/skills.md` stay true. Page prose has no issue numbers and no "now" or "no longer". The flowcharts are Mermaid.

## Review Focus

- A default-`CODEO_HOME` install keeps its volume name byte for byte. Task 3.
- An old service answering a new client: status, ping and start answers are read as before. Tasks 8, 9.
- A held container of another owner (legacy `codeo-<N>` carrying another `codeo.owner`) is never counted as held here, and never removed. Task 7.
- `drop_line` on a regular file still rewrites by temp file and `mv` (the inode changes, as `t_drop_line_keeps_mode_and_other_lines` asserts). Task 2.
- A killed `start` leaves no `.start-<N>.lock` that blocks the next request. Task 4.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-serve.sh` (+ copy) | tasks 1-7, 11 |
| `templates/containers/.devcontainer/codeo-container.sh` (+ copy) | task 3 (volume name) |
| `templates/containers/.devcontainer/codeo-pool.sh` (+ copy) | tasks 7-11 |
| `.devcontainer/scripts/home-launch.sh` | tasks 8, 9 |
| `templates/containers/.devcontainer/codeo`, `codeo.1` (+ copies) | tasks 7, 8, 12, 14 |
| `templates/containers.manifest` | restamped |
| `.codeo/overlays/init.md`, `templates/containers/.codeo/overlays/init.md` | task 14 |
| `tests/serve.test.sh`, `tests/serve-portable.test.sh`, `tests/codeo-pool.test.sh`, `tests/home-launch.test.sh`, `tests/codeo-command.test.sh`, `tests/host-launch.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/serve-live.sh` | the cases below |
| `tests/serve-sshd.test.sh` | new, task 6 |
| `.devcontainer/README.md`, `docs/updating.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `changelog.d/291.md` | task 14 |

---

### Task 1: The branch check tells a refusal from a failure (#267 F22, F7, F50)

**Files:** Modify `templates/containers/.devcontainer/codeo-serve.sh` (`origin_has_branch`, `git_t`); Test `tests/serve.test.sh`.

**Interfaces:** Produces: `serve: refused: branch is not on origin` (exit 2) only when `git ls-remote --exit-code` exits 2; any other status, including 124 from a timeout, is `serve: failed: could not reach origin: <last line of git's stderr>` (exit 1). The same for the `fetch`. `git init`, `remote add`, `fetch` and `cat-file` all run through `git_t`.

- [ ] **Step 1: Write the failing tests** in `tests/serve.test.sh` and list them in `cases`. The `git` stub already answers `ls-remote` from `$SERVE_CTL/lsremote_rc` and `cat-file` from `catfile_rc`; add `fetch_rc` (exit code of `fetch`, default 0) and `git_err` (a line the stub prints on stderr before failing).
  - `t_lsremote_network_failure_is_a_failure_not_a_refusal`: `lsremote_rc=128`, `git_err='fatal: unable to access'` → rc 1, stderr `serve: failed: could not reach origin: fatal: unable to access`.
  - `t_lsremote_missing_ref_is_still_refused`: `lsremote_rc=2` → rc 2, `serve: refused: branch is not on origin` (the existing cases at the file's 286 and 697 stay as they are).
  - `t_fetch_failure_is_a_failure`: `fetch_rc=128`, `git_err='fatal: Authentication failed'` → rc 1, `serve: failed: could not reach origin: fatal: Authentication failed`.
  - `t_a_timed_out_check_is_a_failure`: `lsremote_rc=124` → rc 1, `serve: failed: could not reach origin`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve.test`. Expected: FAIL for the four new cases (all answer `refused`, exit 2).
- [ ] **Step 3: Implement in the template.** Capture `git_t`'s stderr to a temp file (under the existing `tmp_dir` cleanup); a small helper `origin_fail <status> <file>` maps 2 to `refuse`, anything else to `die "failed: could not reach origin: <last non-empty line>"`. Route `init`, `remote add`, `fetch` and `cat-file` through `git_t`. Update the header comment that says a refusal runs no git command.
- [ ] **Step 4: Stamp and refresh** (Global Constraints), then run: `bash tests/run.sh serve.test`. Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** with `fix: the service reports an unreachable origin as a failure, not a refusal (#291)`.

### Task 2: `drop_line` leaves a symlinked `authorized_keys` and its mode alone (#267 F20)

**Files:** Modify `templates/containers/.devcontainer/codeo-serve.sh` (`drop_line`, `add_key_line` if it replaces the file); Test `tests/serve.test.sh`.

**Interfaces:** Produces: when `authorized_keys` is a symlink, `drop_line` writes the new content through the link's target (the symlink stays, the target changes) and keeps the target's mode; for a regular file it keeps writing a temp file and `mv`-ing it, with the original's mode. No `readlink -f`: the target is resolved by a `readlink` loop (bash 3.2, BSD).

- [ ] **Step 1: Write the failing tests**, listed in `cases`:
  - `t_drop_line_keeps_a_symlinked_authorized_keys`: `authorized_keys` is a symlink to `$scratch/dotfiles/authorized_keys` (mode 640) holding our line and another key; after `uninstall`'s `drop_line` the link is still a symlink to the same target, the target holds only the other key and still has mode 640.
  - `t_drop_line_keeps_a_non_600_mode`: a regular `authorized_keys` with mode 644 keeps 644.
  - The existing `t_drop_line_keeps_mode_and_other_lines` (mode 600, new inode, no temp file left) must still pass unchanged.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve.test`. Expected: FAIL for both new cases (the link becomes a regular file; the mode becomes 600).
- [ ] **Step 3: Implement.** Resolve `$f` to its final target with a `readlink` loop (relative targets taken against the link's directory) and use that path for the read, the temp file and the `mv`; read the original's mode with a portable helper (`stat -c` is banned: try `stat -f %Lp`, then `stat -c %a`, through a function) and `chmod` the temp file to it. Correct the comment.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh serve.test` and `bash tests/run.sh serve-portable`. Expected: both end `all cases passed`.
- [ ] **Step 5: Commit** with `fix: drop_line keeps a symlinked authorized_keys and the file's mode (#291)`.

### Task 3: Two installs with different `CODEO_HOME` keep separate keys (#267 F25)

**Files:** Modify `templates/containers/.devcontainer/codeo-serve.sh` (`init_names`, `cmd_install`, `cmd_check`), `templates/containers/.devcontainer/codeo-container.sh` (the home container's `serve` volume mount); Test `tests/serve.test.sh`, `tests/host-launch.test.sh`.

**Interfaces:** Produces: `serve_volume` is `<codename>-serve-<owner-slug>` when the serve home is `$HOME/codeo` and `<codename>-serve-<owner-slug>-<h>` otherwise, `<h>` the first 8 hex characters of the SHA-256 of the serve home's absolute path (read with `shasum -a 256` or `sha256sum`, whichever exists). `codeo-container.sh home` computes the same name from `CODEO_SERVE_HOME`, else `CODEO_HOME`, else `~/codeo`. `check` prints the volume it expects.

- [ ] **Step 1: Write the failing tests:**
  - `tests/serve.test.sh` `t_default_home_keeps_the_volume_name`: with the default home, `install` runs `docker run … -v codeo-serve-tester:/d` (the file's existing stub records it); unchanged.
  - `t_a_second_codeo_home_gets_its_own_volume`: install with `CODEO_HOME=$scratch/a`, then `$scratch/b`; the two `docker run -v` names differ, each ends in a different 8-hex suffix, the first install's `authorized_keys` line and key are not touched by the second, and `check` for each names its own volume.
  - `tests/host-launch.test.sh` `t_home_run_mounts_the_volume_of_a_non_default_home`: `codeo-container.sh home` with `CODEO_HOME=$scratch/a` mounts the suffixed volume read-only; with no `CODEO_HOME`, the plain one (the existing `t_home_run_mounts_serve_volume_read_only` stays).
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve.test` and `bash tests/run.sh host-launch`. Expected: FAIL for the two new non-default cases; the default case passes.
- [ ] **Step 3: Implement** a small `serve_suffix` function in both scripts (same code, one comment saying they must agree), used by `init_names` and by the home container's mount line; `check` prints `volume <name>: present|missing`. Rewrite the `check` text that implies one volume per codename.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh serve.test`, `bash tests/run.sh host-launch`, `bash tests/run.sh containers`. Expected: each ends `all cases passed`.
- [ ] **Step 5: Commit** with `fix: installs with different CODEO_HOME keep separate volumes and keys (#291)`.

### Task 4: Concurrent starts for one issue do not race (#267 F31)

**Files:** Modify `templates/containers/.devcontainer/codeo-serve.sh` (`do_start`); Test `tests/serve.test.sh`.

**Interfaces:** Produces: `do_start` takes `mkdir "$(serve_home)/.start-<N>.lock"` and writes its pid to `<lock>/pid` before it checks status and starts; the existing `EXIT` cleanup removes it (HUP and PIPE stay ignored). A request that finds the lock held by a live pid answers `serve: failed: a start for #<N> is already running` (exit 1). A lock whose pid is gone, or has no pid file, is removed and taken.

- [ ] **Step 1: Write the failing tests**, listed in `cases`:
  - `t_a_second_start_for_the_same_issue_is_refused_while_the_first_runs`: create `$serve_home/.start-5.lock/pid` with the pid of a background `sleep 30` the test starts (killed in the case's end), `req 'start 5 feat/5-x'` → rc 1, `serve: failed: a start for #5 is already running`, no `container_script` call.
  - `t_a_stale_start_lock_is_taken_over`: the lock holds a pid that no process has → the start goes on and answers `serve: started`.
  - `t_a_start_removes_its_lock_when_it_ends`: after a successful start and after a failed one, `.start-5.lock` does not exist.
  - `t_starts_for_different_issues_do_not_block_each_other`: a live lock for 5 does not stop `start 6`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve.test`. Expected: FAIL for the first case (the start goes on) and the third (no lock exists to be absent is fine, so it passes), the others as written.
- [ ] **Step 3: Implement** `take_start_lock <n>` and `release_start_lock`, the latter called from `cleanup_tmp` so every exit path removes it. Liveness is `kill -0 "$pid"`.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh serve.test` and `bash tests/run.sh serve-portable`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: a second start for the same issue waits for no one and races nothing (#291)`.

### Task 5: `lock_taken` names the issue; the volume key follows the image's UID (#267 round-1 F9, F8)

**Files:** Modify `templates/containers/.devcontainer/codeo-serve.sh` (`lock_taken`, `volume_script`, `cmd_install`); Test `tests/serve.test.sh`.

**Interfaces:** Produces: `lock_taken <name> <n>` is true only when `docker exec <name> grep -Eq '^issue: +<n>[[:space:]]*$' /workspaces/codeo-<n>/.codeo/active`. `install` reads `docker run --rm <home image> id -u dev`, sends the number as a fifth stdin line and the volume writer runs `chown <uid>:<uid>`; anything that is not digits means 1000.

- [ ] **Step 1: Write the failing tests:**
  - `t_lock_for_another_issue_is_not_a_lock`: the docker stub's `exec … grep` answers from `$SERVE_CTL/active` content; content `issue:   7` and a start for 5 → `serve: failed: the container started but its lock was not taken`; content `issue:   5` → `serve: started`. The stub's current `exec test -s` branch is replaced by one that reads `active`.
  - `t_install_chowns_to_the_images_uid`: the stub answers `id -u dev` with `1234`; the volume writer's stdin has `1234` and its script chowns to it; with an answer `x`, 1000.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve.test`. Expected: FAIL for both (any non-empty lock passes; `chown 1000:1000` is fixed).
- [ ] **Step 3: Implement** both; the volume script stays a constant whose data arrives on stdin (its comment says why).
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh serve.test`, `bash tests/run.sh serve-portable`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: lock_taken checks the issue and install chowns the key to the image's user (#291)`.

### Task 6: A caller without the key is refused, shown by a test (#267 F34)

**Files:** Create `tests/serve-sshd.test.sh`; Modify `tests/serve.test.sh` (one structural case), `tests/serve-live.sh` (a keyless step).

- [ ] **Step 1: Write the tests.**
  - `tests/serve.test.sh` `t_the_key_line_is_restricted_and_has_nothing_else`: the line `install` writes matches exactly `restrict,command="CODEO_SERVE_HOME=<home> bash <script> request" ssh-ed25519 <blob> codeo-serve`, with no other option and one line per install.
  - `tests/serve-sshd.test.sh` (new, uses the suite's `*.test.sh` convention): if `sshd` is not on `PATH` or in `/usr/sbin`, print `skip: no sshd` and exit 0. Otherwise in a scratch directory generate a host key and two user keys (`ssh-keygen -t ed25519 -N ''`); write an `authorized_keys` through the installed script's `add_key_line` for key A; start `sshd -D -f <cfg> -p <free port> -h <hostkey>` as the current user with `AuthorizedKeysFile`, `PasswordAuthentication no`, `UsePAM no`, `StrictModes no`; assert (1) key A, `ssh -i A … ping` → `serve: ping` answer; (2) key A with a shell command `ssh … id` → `serve: refused:` (the forced command); (3) key B → exit 255 and `Permission denied`; (4) no identity (`-o IdentitiesOnly=yes -o PreferredAuthentications=publickey` with `-F /dev/null`, no `-i`) → exit 255 and `Permission denied`. A trap kills `sshd`.
  - `tests/serve-live.sh`: item 7 gains a step with a freshly generated key refused (the live check stays the engineer's).
- [ ] **Step 2: Run.** Run: `bash tests/run.sh serve-sshd` and `bash tests/run.sh serve.test`. Expected here: `skip: no sshd` for the first (this container has no `sshd`), `all cases passed` for the second; on a host with `sshd` all four assertions run.
- [ ] **Step 3: Check the test's logic without `sshd`.** Run: `bash -n tests/serve-sshd.test.sh` and `shellcheck tests/serve-sshd.test.sh` when `shellcheck` is present. Expected: no output. `/codeo:qc` grades the logic here; the first real run is CI's.
- [ ] **Step 4: Commit** with `test: a caller without the key is refused (#291)`.

### Task 7: Owner and legacy lookups agree (#267 F44, #268 F4, F30, F32, F34)

**Files:** Modify `templates/containers/.devcontainer/codeo-serve.sh` (`do_status`, `cmd_holds`, a shared `holds_names`), `templates/containers/.devcontainer/codeo-pool.sh` (`local_has`); Test `tests/serve.test.sh`, `tests/codeo-pool.test.sh`.

**Interfaces:** Produces one rule, in both scripts, the one `resolve_name` in `codeo` uses: a container is held here when it is named `codeo-<login slug>-<N>`, or `codeo-<OS user slug>-<N>`, or the legacy `codeo-<N>` whose `codeo.owner` label (read with `docker inspect --format '{{ index .Config.Labels "codeo.owner" }}'`) is empty or equals this login or OS user (case-insensitive). `do_status` reports the first of these it finds; `local_has` and `cmd_holds` return the same set.

- [ ] **Step 1: Write the failing tests:**
  - `tests/serve.test.sh`: `t_status_finds_a_legacy_container_of_mine` (stub `ps`/`inspect` list `codeo-5` with an empty label → `serve: codeo-5 running lock taken`), `t_holds_finds_a_legacy_container_of_mine`, `t_a_legacy_container_of_another_owner_is_not_held` (label `someone-else` → `serve: none`, status `missing`).
  - `tests/codeo-pool.test.sh`: `t_local_has_counts_a_legacy_container_only_when_it_is_mine` (the same three states through `holder`), and the case at line 433 is renamed in Task 13.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh serve.test` and `bash tests/run.sh codeo-pool`. Expected: FAIL for the legacy-of-mine status and holds cases and for the other-owner `local_has` case.
- [ ] **Step 3: Implement** the shared lookup; `do_status`'s remaining answers (`missing`, `docker unavailable`) are unchanged.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh serve.test`, `bash tests/run.sh codeo-pool`, `bash tests/run.sh codeo-command`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: status, holds and the local lookup agree on which containers are mine (#291)`.

### Task 8: A pool host whose Docker hangs is abandoned (#268 F39, F42)

**Files:** Modify `.devcontainer/scripts/home-launch.sh` (`pool_ssh`, `pool_main`), `templates/containers/.devcontainer/codeo-pool.sh` (`remote`, `holds_on`, `cmd_holder`), `templates/containers/.devcontainer/codeo` (`pool_holder`); Test `tests/home-launch.test.sh`, `tests/codeo-pool.test.sh`, `tests/codeo-command.test.sh`.

**Interfaces:** Produces: `bounded <seconds> <command…>` (the same few lines in `home-launch.sh` and `codeo-pool.sh`, bash 3.2: run in the background, a sleeper kills it after N seconds, status 124 when it did) with N from `CODEO_POOL_TIMEOUT` (digits, default 20; anything else is 20). `pool_ssh status|ping` and `holds_on` run under it; a bound that passed reads as `docker did not answer` (`pdown=2`, `skipped <name>: docker did not answer`, and the start goes on with the next host; for a lookup, exit 5). `start`, `shell` and `rm` over ssh stay unbounded. The exit-5 message ends `; codeo shell|rm|done <N> --sandbox acts on a local sandbox`. `pool_holder` removes `.holder-err.XXXXXX` on INT, TERM and EXIT without replacing its callers' traps (it saves and restores them).

- [ ] **Step 1: Write the failing tests.** The ssh stub in `tests/home-launch.test.sh` gets a `hang` mode (`sleep 60` for a named host); run with `CODEO_POOL_TIMEOUT=1`.
  - `t_a_hung_docker_host_is_abandoned_and_the_next_host_starts`: pool `a b`, `a` hangs on `status` → stderr `skipped a: docker did not answer`, the start is sent to `b`, the whole call ends inside 10 s.
  - `t_every_host_hung_exits_3`: both hang → `no host answered`, exit 3, nothing started.
  - `t_the_start_call_is_not_bounded`: a `start` that takes 3 s with `CODEO_POOL_TIMEOUT=1` still succeeds.
  - `t_a_bad_timeout_value_means_20`: `CODEO_POOL_TIMEOUT=x` is read as 20 (the case asserts the `bounded` call's argument through a debug line the stub prints).
  - `tests/codeo-pool.test.sh` `t_holder_gives_up_on_a_hung_host_with_exit_5`: `holds` hangs on `b` → exit 5, message names `--sandbox`.
  - `tests/codeo-command.test.sh` `t_pool_holder_removes_its_temp_file_on_interrupt`: send TERM to `codeo shell 5` while the holder script sleeps → exit 143 and no `.holder-err.*` in the home directory.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh home-launch`, `bash tests/run.sh codeo-pool`, `bash tests/run.sh codeo-command`. Expected: FAIL for each new case (the call hangs until the stub's own limit; the message has no `--sandbox`; the file is left behind).
- [ ] **Step 3: Implement** `bounded`, wire it in, add the message, add the trap. Document the variable in `codeo`'s help (`CODEO_POOL_TIMEOUT`) and in `tests/script-help.test.sh`'s environment check if it lists variables.
- [ ] **Step 4: Embed, stamp and refresh** (the help text changed, so `bash tools/man-embed.sh` first), then run: `bash tests/run.sh home-launch`, `bash tests/run.sh codeo-pool`, `bash tests/run.sh codeo-command`, `bash tests/run.sh serve-portable`, `bash tests/run.sh script-help`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: a pool host whose Docker hangs is abandoned within CODEO_POOL_TIMEOUT (#291)`.

### Task 9: A refusing host is skipped, a tracked host is asked once (#268 F22, F16, F21, F30)

**Files:** Modify `.devcontainer/scripts/home-launch.sh` (`pool_main`), `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_holder`); Test `tests/home-launch.test.sh`, `tests/codeo-pool.test.sh`.

**Interfaces:** Produces: a `serve: refused: <reason>` answer to `status` makes the host `pdown=3`: `home-launch: skipped <name>: refused: <reason>`, and the start goes on; it counts as not usable for `no host answered`. `status` and `ping` still print the line as an answer. `cmd_holder` skips the tracked host in its ask-everyone loop when it already answered `not` or did not answer.

- [ ] **Step 1: Write the failing tests:**
  - `t_a_refusing_host_is_skipped_not_fatal`: host `a` answers `serve: refused: bad path`, `b` is fine → the start goes to `b`; stderr has `skipped a: refused: bad path`; exit 0.
  - `t_only_refusing_hosts_exit_3`: every host refuses → `no host answered`, exit 3.
  - `tests/codeo-pool.test.sh` `t_a_down_tracked_host_is_asked_once`: the ssh stub counts calls per host; a tracked down host `b` is called once, not twice.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh home-launch` and `bash tests/run.sh codeo-pool`. Expected: FAIL (exit 1 `gave an answer that is not a container state`; two calls).
- [ ] **Step 3: Implement** and update the help text of `home-launch.sh`.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh home-launch` and `bash tests/run.sh codeo-pool`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: a host that refuses is skipped and a down tracked host is asked once (#291)`.

### Task 10: Remote `codeo rm|shell` reaches Docker the way `holds` does (#268 F43)

**Files:** Modify `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_run`); Test `tests/codeo-pool.test.sh`.

**Interfaces:** Produces: the remote command is `bash -lc '<exports> codeo shell|rm <N> … --container'` where `<exports>` sets `PATH`, `DOCKER_HOST` and `DOCKER_CONFIG` from the host's recorded `path`, `docker_host` and `docker_config` (read once over ssh with `codeo serve env`, a new read-only verb that prints the three validated values, or the empty strings), each value shell-quoted with the same check `apply_host_env` applies.

- [ ] **Step 1: Write the failing test:** `t_run_applies_the_hosts_docker_settings`: the ssh stub's `serve env` answers `path=/opt/orbstack/bin docker_host= docker_config=`; the command it is then given for `rm 5` begins `bash -lc 'PATH=/opt/orbstack/bin:$PATH ` and names no other variable; a value with a quote or a newline is refused with `pool: the host's docker setting is not valid`.
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh codeo-pool`. Expected: FAIL (the command has no exports).
- [ ] **Step 3: Implement** the `env` verb in `codeo-serve.sh` (it prints the three values after `apply_host_env`'s checks and is added to the forced command's accepted verbs only if it is not already: the key line's `request` mode accepts `ping`, `status`, `start` alone, so `env` is **not** a request verb; it is a local verb run over the ordinary login ssh that `remote()` already uses) and use it in `cmd_run`.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh codeo-pool` and `bash tests/run.sh serve.test`. Expected: `all cases passed`; `t_unknown_verb_refused` still refuses `env` as a request.
- [ ] **Step 5: Commit** with `fix: remote codeo rm and shell find docker when it is set only in the service's config (#291)`.

### Task 11: Pool configuration hygiene (#268 F33, F23, F24, F9, F2)

**Files:** Modify `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_add`, `cmd_sync`, `local_entry`), `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_deauthorize`, `cmd_authorize`, `platform`); Test `tests/codeo-pool.test.sh`, `tests/serve.test.sh`.

**Interfaces:** Produces:
- `add` refuses an `<address> <port>` already in `pool.conf` under another name (`pool: <address>:<port> is already in the pool as <name>`) and writes a newline first when `pool.conf` or `pool.known_hosts` does not end in one.
- `deauthorize` removes `name=` from `serve.conf`.
- `authorize` on WSL2 prints the Docker Desktop warning `install` prints (one shared function).
- `platform()` prints `wsl1` when `/proc/version` names Microsoft without `WSL2` or `microsoft-standard`; `add` refuses `wsl1` and `install` says it is not supported.
- `local_entry` lists `local` only when this machine has the service installed (a `serve.conf` written by `install`, not `authorize`: a `kind=installed` line `install` writes); `sync` writes `local` into `pool.conf` only when the pool has another host.

- [ ] **Step 1: Write the failing tests:** `t_add_refuses_a_duplicate_address_and_port`, `t_add_guards_a_missing_trailing_newline`, `t_deauthorize_forgets_the_pool_name`, `t_authorize_warns_on_docker_desktop_in_wsl2`, `t_wsl1_is_not_reported_as_wsl2` (with `CODEO_PROC_VERSION` naming plain `Microsoft`), `t_an_authorize_only_machine_has_no_local_entry`, `t_a_lone_install_writes_no_pool_conf` and `t_add_after_install_writes_the_local_line` (the single-host path of `home-launch.sh` is then used by a lone install; README:420's sentence changes in Task 14).
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-pool` and `bash tests/run.sh serve.test`. Expected: FAIL for each.
- [ ] **Step 3: Implement.** The existing `home-launch.test.sh` cases that expect `local:` prefixes for a lone install move to the single-host form or add a pool of two; each change is listed in the commit message.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh codeo-pool`, `bash tests/run.sh serve.test`, `bash tests/run.sh home-launch`, `bash tests/run.sh serve-portable`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: the pool refuses a duplicate host, deauthorize forgets the name, and a lone install takes the single-host path (#291)`.

### Task 12: `codeo` fetches only what a command needs; `update --version` tolerates an older tag (#267 F45, #268 F10, F44)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`ensure_home`, `cmd_serve`, `cmd_update`); Test `tests/codeo-command.test.sh`.

**Interfaces:** Produces: `ensure_home` downloads `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh` and `codeo-track.sh` as before, and `codeo-serve.sh` and `codeo-pool.sh` only for `codeo serve` (and only the pool script for `serve add|remove|sync|run|holder|hosts`). In `cmd_update`, a 404 for `codeo-serve.sh` or `codeo-pool.sh` under `--version <tag>` prints `codeo: <file> is not in <tag>; the installed one is kept` and goes on; any other failure, and a 404 for any other file, still dies with `nothing changed`. Every other #289 rule (SHA256SUMS) is unchanged.

- [ ] **Step 1: Write the failing tests** (the curl stub in `tests/codeo-command.test.sh` learns a `missing` list of paths answered 404):
  - `t_codeo_issue_does_not_need_codeo_serve_sh`: `codeo-serve.sh` 404, `codeo issue 5` still reaches `codeo-container.sh` (exit 0).
  - `t_codeo_serve_needs_it`: `codeo serve check` with it missing dies `could not download …/codeo-serve.sh`.
  - `t_update_version_older_than_the_pool_keeps_the_installed_script`: `update --version v1.0.14` with both 404 → exit 0, the two notes, the installed files unchanged, the others replaced, `codeo vX → v1.0.14` line.
  - `t_update_version_still_dies_for_another_missing_file`: `codeo-track.sh` 404 → `nothing changed`, exit 1.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL for the first and third case.
- [ ] **Step 3: Implement.** The README row and `docs/updating.md` change in Task 14.
- [ ] **Step 4: Stamp and refresh**, then run: `bash tests/run.sh codeo-command`, `bash tests/run.sh cmd-mode`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `fix: codeo fetches the serve and pool scripts only where they are used, and update --version tolerates older tags (#291)`.

### Task 13: The suite passes without `hostname` and `pgrep` (#268 F40, F41)

**Files:** Modify `tests/serve.test.sh`, `tests/serve-portable.test.sh`, `tests/codeo-pool.test.sh`.

- [ ] **Step 1: Write the failing check.** In `tests/serve.test.sh` add `t_the_hostname_case_does_not_need_a_hostname_tool`: run `t_start_under_the_name_local_exports_the_machine_hostname`'s body with `PATH="$stubs:$(path_without "$mirror" hostname)"` (source `tests/fixtures/path-without.sh`, as `tests/init.test.sh:33-35` does) → it passes. In `tests/serve-portable.test.sh` the tail-process check runs with `pgrep` hidden the same way and must fail the test when it cannot check (`fail "pgrep is needed to check the tail process"` is wrong; it must not need `pgrep`).
- [ ] **Step 2: Run to see it fail.** Run: `bash tests/run.sh serve.test`. Expected: FAIL for the new case (`hostname not exported: …Linux`), because the old body takes its expectation from the real `uname -n` while the stub `uname` ignores `-n`.
- [ ] **Step 3: Implement.** The hostname case stubs `hostname` as its neighbour does (`printf '#!/bin/bash\ncat "$SERVE_CTL/hostname"\n'`); the tail check finds the process through `ps -o pid=,args= -e` filtered with `grep -F` (portable) instead of `pgrep -f`; the GNU `stat -c` calls in `serve.test.sh` go through a `mode_of`/`inode_of` helper (`stat -f` first, `stat -c` as the fallback); the case at `codeo-pool.test.sh:433` is renamed `t_holder_believes_a_tracked_local_only_when_this_machine_lists_it`.
- [ ] **Step 4: Prove it** with both tools hidden: add `t_the_service_tests_pass_without_hostname_and_pgrep` to `tests/serve-portable.test.sh`, which runs `bash tests/serve.test.sh` and `bash tests/serve-portable.test.sh`'s inner checks under `PATH="…$(path_without … hostname pgrep)"` and expects exit 0. Run: `bash tests/run.sh serve`, `bash tests/run.sh codeo-pool`. Expected: `all cases passed`.
- [ ] **Step 5: Commit** with `test: the service tests need neither hostname nor pgrep (#291)`.

### Task 14: The pages, the help text, the overlays and the changelog

**Files:** Modify `.devcontainer/README.md`, `docs/updating.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `templates/containers/.devcontainer/codeo` (`codeo serve` help), `templates/containers/.devcontainer/codeo.1`, `.codeo/overlays/init.md`, `templates/containers/.codeo/overlays/init.md`; Create `changelog.d/291.md`; Test `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, `tests/readme.test.sh`.

**Interfaces:** What each place must say afterwards (descriptions of the system, no issue numbers):
- `.devcontainer/README.md`: setup step 3 names the image `codeo-dev:codeo-home` for a legacy `codeo-home` (and `codeo-dev:codeo-<owner>-home` otherwise); a new setup step before the first start: `gh` must work under `sshd` (`gh auth status` in a login shell over ssh), `gh auth login --insecure-storage` where `gh` keeps its token in a keyring; the volume name with the `CODEO_HOME` suffix and the sentence "install, uninstall and check leave another project's alone" corrected; the branch-check answers (`refused` only for a missing branch, `failed: could not reach origin` otherwise); the start lock; the key's owner UID; the pool: the timeout and `CODEO_POOL_TIMEOUT`, the refusing host skipped, the exit-5 message with `--sandbox`, a lone install uses the single-host path (the sentence at line ~420), `add` refuses a duplicate address, `deauthorize` forgets the name, WSL2 `authorize` warns, WSL1 is refused, the lookup rule for owned and legacy containers, remote `rm` applying the host's docker settings, `--version <older tag>` keeps the installed serve and pool scripts; the holder flowchart is replaced by the one below; the paragraph after it says `rm <N> --force` removes a leftover volume or image only with `--container`, a remote holder plus a local sandbox with no flag is refused, and a tracking comment naming a host that confirms ends the lookup without asking the others.
- `docs/updating.md`: the two example blocks list the same eight files, and `Fetched`/`Would fetch` equal the sum of the `Get` sizes (the sizes are re-read with `ls -l` on the rendered files at this task: `awk` the sum, one decimal); a sentence for the older tag as above.
- `docs/troubleshooting.md`: the entry for `serve: failed: could not reach origin`, the entry for `skipped <name>: docker did not answer` with the timeout, the `ping`/`gh` entry unchanged.
- `docs/setting-up.md`: the matching setup step for `gh` under `sshd`.
- `codeo serve` help and `codeo.1`: "run `codeo home --rebuild` for a home container without the mount" (not "run `codeo home` first"); `CODEO_POOL_TIMEOUT`.
- Both init overlays, timeout branch: a `missing` or `running lock not taken` soon after a timeout can mean the start is still in progress, so check again with `home-launch.sh status <N>` before printing the manual commands; the exit-0 bullet says the owner part of the container's name is the host's recorded login; the skipped lines also name `refused`.
- `changelog.d/291.md`: header `Safe to bump mid-workflow: yes`, a blank line, one bullet per behaviour change (the timeout, the keyless test, the symlink, the per-`CODEO_HOME` volume, the lookup rule, the start lock, the unreachable-origin failure, the lone install's single-host path), each ending `(#291)`; same form as `changelog.d/299.md`.

The holder flowchart (Mermaid) for the README:

```mermaid
flowchart TD
    S["codeo shell/rm/done N (home machine)"] --> P{pool.conf present?}
    P -- no --> L0["this machine's docker, as without a pool"]
    P -- yes --> K{kind flag?}
    K -- "--sandbox" --> SB["the local sandbox; no host is asked"]
    K -- "none or --container" --> D{container on this machine's docker?}
    D -- yes --> L0
    D -- no --> T{"tracking comment names a pool host that confirms?"}
    T -- yes --> R["ssh -t user@host codeo shell/rm N --container"]
    T -- no --> Q["ask every other host: codeo serve holds N, each bounded"]
    Q -- exactly one --> X{"local sandbox of N too, and no kind flag?"}
    X -- yes --> E4["stop: both exist, add --container or --sandbox"]
    X -- no --> R
    Q -- several --> E2["stop: several hosts hold N, named"]
    Q -- "none, a host did not answer" --> E3["stop: no pool host holds N; --sandbox acts on a local sandbox"]
    Q -- "none, every host answered" --> F{"--force with --container, or a local sandbox only?"}
    F -- "--force --container" --> L0
    F -- "sandbox only, no flag" --> SB
    F -- otherwise --> E1["stop: no pool host holds N"]
```

- [ ] **Step 1: Write the failing tests:** `tests/manpage.test.sh` asserts the `codeo serve` entry says `codeo home --rebuild` and the ENVIRONMENT section lists `CODEO_POOL_TIMEOUT`; `tests/codeo-help.test.sh` the same for the help; `tests/readme.test.sh` (or the nearest file that checks README sentences; the implementer names it in the commit) asserts the README names `CODEO_POOL_TIMEOUT`, `--insecure-storage` inside the numbered setup list, and no longer contains `Several holders always stop` or `codeo-dev:codeo-<owner>-home` as the legacy image; `tests/init-overlay.test.sh` asserts both overlays contain `still in progress`.
- [ ] **Step 2: Run to see them fail.** Run: `bash tests/run.sh manpage`, `bash tests/run.sh codeo-help`, `bash tests/run.sh init-overlay`. Expected: FAIL for each new assertion.
- [ ] **Step 3: Write the pages and the text** as above.
- [ ] **Step 4: Embed, stamp and refresh** (`bash tools/man-embed.sh`, `--stamp`, `--force`), then run: `bash tests/run.sh manpage`, `bash tests/run.sh man-embed`, `bash tests/run.sh codeo-help`, `bash tests/run.sh init-overlay`, `bash tests/run.sh links`, `bash tests/run.sh readme`, `bash tests/run.sh changelog`, `bash tests/run.sh containers`. Expected: each ends `all cases passed`.
- [ ] **Step 5: Check the sizes by command.** Run: `for f in .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo .devcontainer/codeo.1; do wc -c <"$f"; done | awk '{s+=$1} END {printf "%.1f kB\n", s/1000}'`. Expected: the number the two example blocks print as the total (the `Hit` file `codeo-host.sh` is not in the sum).
- [ ] **Step 6: Commit** with `docs: the host service and pool pages describe what the code does (#291)`.

### Task 15: The templates agree, and the whole suite

**Files:** none changed.

- [ ] **Step 1: Check the copies.** Run: `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check`. Expected: both exit 0, every file `ok`.
- [ ] **Step 2: Run the suite.** Run: `bash tests/run.sh`. Expected: `all cases passed`, exit 0.
- [ ] **Step 3: Run it without the two tools.** Run: `PATH="$(. tests/fixtures/path-without.sh; path_without "$(mktemp -d)" hostname pgrep)" bash tests/run.sh`. Expected: `all cases passed`, exit 0 (acceptance criterion 6).
- [ ] **Step 4: Record** in `implement.md` that `tests/serve-sshd.test.sh` printed `skip: no sshd` in this container, and that CI runs it.

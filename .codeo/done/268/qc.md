# Issue #268 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 7, finished: no blocking finding. Next: `/codeo:close`. The macOS and WSL2 criterion still needs the engineer's live runs (plan Task 12).

## Questions

### Q1 — #194 changes the same container scripts, templates and tests: go ahead, wait for it, or re-scope?

**Why it matters:** `bash overlap.sh 268` printed these paths for #194 (branch `feat/194-make-codeo-safe-several-engineers`, assignee kbajpai, step plan, working; waits on `/codeo:implement`):

`.devcontainer/README.md`, `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo.1`, `.devcontainer/scripts/home-launch.sh`, `docs/release-checklist.md`, `docs/troubleshooting.md`, `glob:.devcontainer/**`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/**`, `glob:tests/**`, `templates/containers.manifest`, `templates/containers/.codeo/overlays/init.md`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo.1`, and the test files `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/completion.test.sh`, `tests/containers.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`, `tests/init-overlay.test.sh`, `tests/release.test.sh`, `tests/script-help.test.sh`, `tests/serve-live.sh`, `tests/serve-portable.test.sh`, `tests/serve.test.sh`, `tests/track-holder.test.sh`, `tests/track.test.sh`.

Most of these come from #194's footprint globs (`.devcontainer/**`, `templates/containers/**`, `tests/**`). Its branch has not changed any of these files yet. #194's footprint already says `sequenced: after #268 — tasks 9-11 (the container scripts) wait for it to merge; it changes the same scripts and restamps the same templates (Q9, Q10)`. When this plan was written, #194 had no footprint, so plan.md recorded no overlap.

**Options:**
- *Proceed and coordinate* (recommended): #194 has already put its container-script tasks after this issue's merge, so this branch goes on to `/codeo:close` unchanged, and #194 rebases onto it.
- *Sequence after #194:* hold this pull request until #194 merges. #194 is still at plan and itself waits for this issue, so the two would wait on each other.
- *Re-scope:* move some of the shared files out of one of the two issues.

**Answer:**
Proceed and coordinate: #268 goes on to `/codeo:close` unchanged, and #194 rebases onto it, as its own plan already sequences (engineer, 2026-12-05: "Go with your picks & proceed").

### Q2 — #194 also changes `tests/codeo-help.test.sh`: go ahead as in Q1?

**Why it matters:** round 2 of `/codeo:implement` changed `tests/codeo-help.test.sh`, the help-text check for the `holds` sentence. `bash overlap.sh 268` now prints `194	tests/codeo-help.test.sh`. #194 is on branch `feat/194-make-codeo-safe-several-engineers`, assigned to kbajpai and at plan. The overlap comes from its footprint glob `tests/**`, and its branch has not changed that file. It is the same workflow and the same kind of overlap Q1 settled. #194's footprint already puts its container-script tasks after this issue's merge.

**Options:**
- *Proceed and coordinate* (recommended): the same answer as Q1. #194 rebases onto this change.
- *Sequence after #194:* #194 waits for this issue, so the two would wait on each other.
- *Re-scope:* move the help-text test change out of this issue.

**Answer:**
Proceed and coordinate, as in Q1: #194 rebases onto this change (engineer, 2026-12-05: "go with your picks & proceed").

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`; `git merge-base HEAD origin/main` = 6d076a5337c58ec081d5de521a6c09af917e3496.

## Outcome

### Round 1 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `scope.sh origin/main HEAD`: `suite.shell=true` (46 files changed, 4618 insertions, 252 deletions). Overlap with #194 was Q1, answered "proceed and coordinate".

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor file, first healthy host after it, file order); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met, with F1 | `home-launch: skipped <name>: did not answer` before the start (`home-launch.sh`), the ssh last line (`t_down_host_shows_ssh_last_line`); but a host whose sshd answers and whose Docker does not is not seen as down (F1) |
| `codeo shell/rm/done <N>` act on the host that holds the container | met | `pool_holder` in `.devcontainer/codeo`, `codeo-pool.sh holder|run`, `codeo-track.sh holder`; `t_rm_passes_force_and_runs_on_the_holder`, `t_done_local_holder_removes_here`, `t_rm_stops_when_no_host_holds_it` in `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/track-holder.test.sh` |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs: `platform()`, bash 3.2 scan in `tests/serve-portable.test.sh`, `serve.conf` path/Docker settings; only `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) can prove it. The docs say "not verified" |

**Documentation.** The README pool section, the two Mermaid diagrams, the per-platform setup, `docs/first-workflow.md`, `docs/troubleshooting.md`, `docs/updating.md`, `docs/container-templates.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `changelog.d/268.md`, `codeo help serve` and the man page describe the change and carry no issue numbers (changelog entries follow the project's `(#NNN)` convention). Inaccuracies are F5, F6, F7 below. The plan named no page it left untouched.

**Footprint.** `overlap.sh --outside 268` printed five files the plan's footprint did not list: `.devcontainer/codeo-container.sh` (a stamp bump), `docs/release-checklist.md` and `docs/setting-up.md` (script counts), `tests/script-help.test.sh` (an environment-variable help check) and `tests/track.test.sh` (the tracker fix). Each is a consequence of work the plan called for; this is a first-round plan, so it is not blocking. Non-blocking, the plan's (F8).

**Independent review** (`opus`, given the acceptance criteria and the diff only). It confirmed the restricted key still only accepts `ping`, `status` and `start`, host keys are checked strictly against a volume `known_hosts`, remote commands are built from checked words, key material only travels on stdin, and `add` rolls back on a failed sync. Its findings are classified below. I checked F1 and F2's claims against `do_status` (`.devcontainer/codeo-serve.sh:297-308`), the cursor write (`home-launch.sh:264`, after a successful start only) and `cmd_sync` (`codeo-pool.sh:213`).

**Findings.**

- **F1 — blocking — `/codeo:implement`'s.** `do_status` (`.devcontainer/codeo-serve.sh:301-302`) prints `serve: <name> missing` whenever `docker inspect` fails, whether the container does not exist or the Docker daemon is stopped or not on the recorded `PATH`. A host with sshd up and Docker unusable then looks healthy. A start picks it, fails (`serve: failed …`, exit 1, no retry), and the cursor (`home-launch.sh:264`) is only written after a success, so every later start picks the same host again until it is repaired. Scenario: pool `local, b, c`, Docker stopped on `b`. The skipped-host rule the criterion asks for is defeated by the most common way a host is unusable. Needed: a Docker failure that is not "no such object" must not read as `missing` (a distinct answer, counted as down or as an error the client reports and skips), and a failed start on a host must not pin the cursor (move it past the failed host, still without retrying on another host in the same request). `cmd_authorize` should also refuse a host where `docker` does not resolve.
- **F2 — non-blocking — the plan's.** Every `install` writes a `local` line into the volume's `pool.conf` (`codeo-pool.sh:213`), so every new install takes the pool path with a pool of one named `local` (`status`/`ping` print `local: serve: …`, a held container reads `#N is already on local`). The plan's own old-installs rule says a pool of one named `local`; its line saying "no `pool.conf` runs the old path unchanged" only applies to volumes written before. The behaviour is equivalent and the README says so (line 411). Recorded, not sent back.
- **F3 — non-blocking — the plan's.** The service's `name=local` (written by `install`) goes into the tracking comment's Host column, so two machines that both ran `install` record the same host name; `holder` returns `local` for a tracked `local` without confirming (`codeo-pool.sh:415`). Needs two installed machines holding the same issue to matter. Worth fixing together with F1: record the hostname when the name is `local`, and treat a tracked `local` that this machine does not hold as unknown.
- **F4 — non-blocking — the implementer's.** `holds` and `local_has` look for different container names: the legacy `codeo-<N>` is not found on a pool host (`codeo-serve.sh:~607` vs `codeo-pool.sh:385`).
- **F5 — non-blocking — the implementer's.** `codeo help serve` and the man page say `authorize`, `deauthorize` and `holds` are the verbs `add` and `remove` use; `holds` is used by the holder lookup for `shell`/`rm`/`done`.
- **F6 — non-blocking — the implementer's.** `codeo-pool.sh add` (`:304-306`): when `authorize` succeeds on the host but its answer fails a check, the key stays authorized there and only the sync-failure path prints the `deauthorize` line.
- **F7 — non-blocking — the implementer's.** `.devcontainer/README.md:325` says `codeo done` after a hand removal prints `no container codeo-<N> found; nothing removed`; with a pool it stops earlier with `pool: no pool host holds #N`. `:487` says `install` "changes nothing" on a machine that already has the service, but `cmd_install` rewrites `serve.conf` with `name=local`.
- **F8 — non-blocking — the plan's.** The footprint left out five files listed above.
- **F9 — non-blocking — the implementer's.** `codeo-pool.sh remove` (`:349-352`) misses an indented `pool.conf` entry but still drops its host key; `platform()` reports WSL1 as `wsl2`; `pool_holder` with no kind flag and a local sandbox prints `pool: no pool host holds #N` and asks every host.
- **F10 — non-blocking — the plan's.** `codeo update --version <older tag>` dies for a tag with no `codeo-pool.sh`, the same precedent as `codeo-serve.sh` when it was added.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

Blocking: F1. Everything else is recorded and routed; F3, F5, F6 and F7 are cheap to do in the same round as F1 and are worth taking, but on their own would not send the change back.

**Verdict: back to `/codeo:implement`.**


### Round 2 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Round 1's blocking finding.** F1 (blocking in round 1) — fixed by 9fc56b0; a host whose Docker cannot answer is skipped and the cursor moves before the start. F3 (non-blocking in round 1) — fixed by 9fc56b0 and e981baa for starts made by the service; see F12 for the hand-started rows. F5, F6 and F7 fixed by 9fc56b0.

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `scope.sh origin/main HEAD`: `suite.shell=true` (47 files changed, 4886 insertions, 262 deletions). `overlap.sh 268` named `tests/codeo-help.test.sh` against #194 (Q2, answered: proceed and coordinate). `overlap.sh --outside 268`: the same five files as round 1 (non-blocking while `plan.md` has no `### Round 2`).

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor file written before the start, first healthy host after it in file order); the rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met, with F11 | `home-launch: skipped <name>: did not answer` and `…: docker did not answer` before the start; `t_down_host_shows_ssh_last_line`, `t_docker_unavailable_host_is_skipped_and_reported`, `t_all_docker_unavailable_exits_3_and_starts_nothing` in `tests/home-launch.test.sh`; but a healthy host whose container is gone and whose same-named volume is left behind reads as docker unavailable (F11) |
| `codeo shell/rm/done <N>` act on the host that holds the container | met, with F12 | `pool_holder` in `.devcontainer/codeo`, `codeo-pool.sh holder|run`, `codeo-track.sh holder`; `t_rm_passes_force_and_runs_on_the_holder`, `t_done_local_holder_removes_here`, `t_rm_stops_when_no_host_holds_it` in `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/track-holder.test.sh`; the shared tracking record can name two machines `local` (F12) |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs only: `platform()`, the bash 3.2 scan in `tests/serve-portable.test.sh`, the `serve.conf` path and Docker settings; `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) is the proof. The docs say "not verified" |

**Documentation.** The pool section, both diagrams, the per-platform setup, the touched `docs/*.md` pages, `changelog.d/268.md`, `codeo help serve` and the man page describe the change. Inaccuracies are F14, F15, F16 and F17 below.

**Independent review** (`opus`, given the acceptance criteria and the diff only). It confirmed the restricted key still only accepts `ping`, `status` and `start`, every remote word is a fixed verb or a checked value, host keys are checked strictly, the cursor ordering is right (held-elsewhere and nobody-usable exits come before the cursor write) and the macOS work is careful. I checked its three Important claims against the code: `do_status` (`.devcontainer/codeo-serve.sh`) has no `--type container` while the issue volume has the container's name (`.devcontainer/codeo-container.sh:515`); `conf_name` (`.devcontainer/codeo-track.sh:154-162`) accepts `name=local`; `cmd_sync` (`.devcontainer/codeo-pool.sh:220-225`) builds the volume's `known_hosts` from `serve.known_hosts` and `pool.known_hosts` only.

**Findings.**

- **F11 — blocking — `/codeo:implement`'s.** `do_status` runs `docker inspect --format '{{.State.Running}}' "$name"` with no `--type container`. When the container is gone but a volume with the same name is left behind (a container removed by hand, or a start that failed after the volume was made), docker inspects the volume, the template fails (exit 1, not `No such object`) and the answer is `serve: <name> docker unavailable`. The pool client then skips a healthy host; with the default pool of one `local`, `/codeo:init` exits 3 `no host answered` and falls back to the manual commands, and the single-host `status` refuses with a false "docker is unavailable on the host". This is a regression from round 1's F1 fix (any failure used to read `missing`, which was right by accident). Needed: inspect with `--type container`; a test whose docker stub fails the template the way docker does for a volume.
- **F12 — blocking — `/codeo:implement`'s.** `conf_name` (`.devcontainer/codeo-track.sh:154-162`) returns the serve name `local` that every `install` writes, so every machine that ran `codeo serve install` records its hand-started containers (`codeo issue N`, sandbox rows) under Host `local` instead of its hostname, with or without a pool; and when the hostname fails the `^[A-Za-z0-9._-]{1,255}$` check `CODEO_TRACK_HOST` is unset and the tracker falls back to `local` again. Two installed machines that both hold `codeo-<owner>-N` then have identical rows, and `codeo rm N` on one marks the other's live row removed (`cmd_mark` matches `$h == $host`). Before this change the rows named different hostnames; `docs/home-checkout.md:135` ("Host is the host machine's name") becomes untrue and the standing rule that a machine with no pool keeps the single-host behaviour is broken. Needed: `conf_name` ignores `local` (a pool-authorized host's own pool name is still used; `mark` already falls back to the hostname); fix the comment in `do_start` that claims the tracker computes the hostname with no `CODEO_TRACK_HOST`; tests with two installed machines and a hand-started row.
- **F13 — non-blocking — the plan's.** An install made before this change has `serve.conf` but no `serve.known_hosts`. After `codeo update`, `codeo serve add b …` writes a `local` line from `serve.conf` into the volume's `pool.conf` but replaces its `known_hosts` with b's key only, so every request to `local` fails host-key verification and the home machine is skipped on every start (`codeo-pool.sh:220-225`). Other hosts still work and `codeo serve install` repairs it, but nothing says so and no test covers it. Worth doing with F11/F12: `add`/`sync` refuses with one line naming `codeo serve install` when `serve.conf` exists without `serve.known_hosts`.
- **F14 — non-blocking — the implementer's.** When every host's docker is unavailable, `home-launch.sh` (~222-228) prints only `home-launch: no host answered` and exits before the loop that prints the `skipped … docker did not answer` lines, so with the default pool of one the message is false; the init overlay (`templates/containers/.codeo/overlays/init.md`), `.devcontainer/README.md:462` and `changelog.d/268.md` say `no host answered` means every host was down. Print the skipped lines before that exit and say so in the overlay.
- **F15 — non-blocking — the implementer's.** `.devcontainer/README.md:473`: the holder flowchart has `T -- local --> L0`, but `codeo-pool.sh:417-418` drops a tracked `local` and asks every host. `README.md:366` lists only repository, script, owner, user and port for `serve.conf`, which also holds `name`, `path`, `docker_host` and `docker_config`. Lines 487-488 disagree about when `install` makes a new key (only when the volume is missing).
- **F16 — non-blocking — the plan's.** `README.md:461` ("One issue never has two containers") is overstated: hosts that are down or whose docker is unavailable are left out of the held check, and a start elsewhere is stopped only by the tracker's `confirm`, as `serve: failed: track: …`. One host whose `serve.conf` fails validation answers `serve: refused: …`, which ends every start on the pool instead of skipping that host (documented).
- **F17 — non-blocking — the implementer's.** `do_status` matches docker's exact error text (`No such object`, `No such container`, case-sensitive); a podman-docker host (`no such object`) would always read as docker unavailable. `changelog.d/268.md` says "is no longer Linux only".
- Carried over, still open and non-blocking: F2, F4, F8, F9, F10 from round 1.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

Blocking: F11 and F12. Everything else is recorded and routed; F13, F14, F15 and F17 are small and worth taking in the same round, but on their own would not send the change back.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Rounds 1 and 2's blocking findings.** F1 (blocking in round 1) — fixed by 9fc56b0. F11 (blocking in round 2) — fixed by 9b6ebb1 (`do_status` inspects with `--type container`). F12 (blocking in round 2) — fixed by 9b6ebb1 (`conf_name` ignores `local`; a machine named `local` records its hostname). F13, F14, F15, F17 fixed by 9b6ebb1 and 3061bd6.

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 268` printed nothing new. `scope.sh origin/main HEAD`: `suite.shell=true` (47 files changed, 5074 insertions, 263 deletions). `overlap.sh --outside 268`: the same five files as before (non-blocking while `plan.md` has no `### Round 2`).

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor written before the start, first healthy host after it); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met | `skipped <name>: did not answer` / `docker did not answer` before the start and before `no host answered`; `t_down_host_shows_ssh_last_line`, `t_docker_unavailable_host_is_skipped_and_reported`, `t_all_docker_unavailable_exits_3_and_starts_nothing` in `tests/home-launch.test.sh`; a leftover same-named volume no longer reads as docker unavailable (`tests/serve.test.sh`) |
| `codeo shell/rm/done <N>` act on the host that holds the container | met, with F18 | `pool_holder` in `.devcontainer/codeo`, `codeo-pool.sh holder|run`, `codeo-track.sh holder`; `t_rm_passes_force_and_runs_on_the_holder`, `t_done_local_holder_removes_here`, `t_rm_stops_when_no_host_holds_it` in `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/track-holder.test.sh`; but on a machine with a pool `rm --force` no longer cleans up a leftover volume or image (F18) |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs only (`platform()`, the bash 3.2 scan in `tests/serve-portable.test.sh`, the `serve.conf` path and Docker settings); `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) is the proof. The docs say "not verified" |

**Documentation.** The pool section, both diagrams, the per-platform setup, the touched `docs/*.md` pages, `changelog.d/268.md`, the init overlay, `codeo help serve` and the man page describe the change; the history-style wording found in round 2 is gone. Inaccuracies are F20, F23 and F24 below.

**Independent review** (`opus`, given the acceptance criteria and the diff only). It confirmed the restricted key still only accepts `ping`, `status` and `start`; every field that reaches a remote shell is checked and `--` comes before the destination; host keys come from the host over the engineer's session and `need_local_key` stops a pre-pool install from losing its `local` key; the no-pool and old-volume paths are unchanged; the cursor ordering is right. I checked F18 against `pool_holder` (`.devcontainer/codeo:1146-1155`), `cmd_rm` (`:1636`) and `cmd_holder` (`.devcontainer/codeo-pool.sh:450-455`).

**Findings.**

- **F18 — blocking — `/codeo:implement`'s.** On a machine with a pool (`~/codeo/pool.conf` listing hosts), `codeo rm <N> --force`, or `--container --force`, for an issue whose container is gone but whose volume or image is left behind exits 1 with `pool: no pool host holds #N`: `pool_holder` runs before the local path (`.devcontainer/codeo:1636`), `cmd_holder` dies when no host holds the container (`codeo-pool.sh:450-455`), and the only fallback is a local sandbox with no flag (`:1153`). Without a pool the same command prints `--force: no container … found; removing its volume and image anyway`. That is a documented clean-up path broken on exactly the machines that enrol a pool; the same cause makes `codeo rm/shell N` report `no pool host holds #N` instead of Docker's own error when the home machine's Docker is down. Needed: when `holder` finds no host and `--force` was given (or the kind is `container`), fall back to the local path, and report Docker's own error when this machine's Docker is down; tests in `tests/codeo-command.test.sh`.
- **F19 — non-blocking — the implementer's.** `do_status` (`.devcontainer/codeo-serve.sh:312`) captures `docker inspect` with `2>&1`, so any warning Docker prints to stderr on a successful call makes `$running` differ from `true` and a running container reads `stopped` (and the overlay's `running lock taken` check after a timed-out start fails). Capture stderr apart and use it only to decide missing/unavailable. Cheap; worth taking with F18.
- **F20 — non-blocking — the implementer's.** The init overlay (`.codeo/overlays/init.md:33` and its template) relays only `skipped <name>: did not answer`, not `skipped <name>: docker did not answer`; its exit-1 "already on" bullet says to run `codeo shell <N>` "on the machine that holds it, which `codeo shell` finds itself", which contradicts itself (it runs on the home machine). Worth taking with F18.
- **F21 — non-blocking — the implementer's.** `codeo shell N` / `rm N` with no flag for a local-sandbox issue on a pool machine asks every pool host first (up to 10 s each) and prints `pool: no pool host holds #N` before going on to the sandbox (`.devcontainer/codeo:1149`); the holder lookup can ask the tracked host twice (`codeo-pool.sh:430-449`).
- **F22 — non-blocking — the plan's.** One pool host that answers `serve: refused: …` (a bad `path` in its `serve.conf`) ends the whole start with "gave an answer that is not a container state" (`home-launch.sh:224-229`); documented (README:457) but a refused host is not skipped.
- **F23 — non-blocking — the implementer's.** `deauthorize` leaves the removed host's pool name in its `serve.conf` (`codeo-serve.sh` `cmd_deauthorize`), so rows it writes stay under the old name and a re-add under another name cannot `mark` them; `add` appends to `pool.conf` / `pool.known_hosts` without a newline guard (`codeo-pool.sh:328-329`); `local_entry` lists a machine that was only authorized as `local` (`:190-197`), against README:419.
- **F24 — non-blocking — the implementer's.** A WSL2 pool host enrolled through `authorize` never gets the Docker Desktop warning that only `install` prints (`codeo-serve.sh:588`, README:375).
- Carried over, still open and non-blocking: F2, F4, F8, F9, F10, F16 and the round-2 minors.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

Blocking: F18. F19 and F20 are small and worth taking in the same round; the rest is recorded.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Earlier blocking findings.** F18 (blocking in round 3) — fixed by 82aa8b6 and 0dab1f6 (`pool_holder` goes on locally for exit 3 or 4 only with `--force` or `--container`; a host that did not answer is exit 5 and always stops). F19 and F20 fixed by 82aa8b6. F1 (blocking in round 1) and F11, F12 (blocking in round 2) stay fixed.

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 268` printed nothing new. `scope.sh origin/main HEAD`: `suite.shell=true` (47 files changed, 5315 insertions, 263 deletions). `overlap.sh --outside 268`: the same five files as before (non-blocking while `plan.md` has no `### Round 2`).

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` both exit 0.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor written before the start, first healthy host after it); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met | `skipped <name>: did not answer` / `docker did not answer` before the start and before `no host answered`; `t_down_host_shows_ssh_last_line`, `t_docker_unavailable_host_is_skipped_and_reported`, `t_all_docker_unavailable_exits_3_and_starts_nothing` in `tests/home-launch.test.sh` |
| `codeo shell/rm/done <N>` act on the host that holds the container | met, with F25 | `pool_holder` in `.devcontainer/codeo`, `cmd_holder` exit codes 3/4/5/1 in `.devcontainer/codeo-pool.sh`, the new cases in `tests/codeo-command.test.sh` and `tests/codeo-pool.test.sh`; but with no kind flag, a pool-host holder wins over a local sandbox of the same issue (F25) |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs only (`platform()`, the bash 3.2 scan in `tests/serve-portable.test.sh`, the `serve.conf` path and Docker settings); `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) is the proof. The docs say "not verified" |

**Documentation.** The pool section and flowchart, the per-platform setup, the touched `docs/*.md` pages, `changelog.d/268.md`, the init overlay, `codeo help serve` and the man page describe the change. Inaccuracies are F27 and F28 below.

**Independent review** (`opus`, given the acceptance criteria and the diff only). It found no Critical defect: no path where a removal acts on a machine that does not hold the container or deletes a volume a live container elsewhere uses. It confirmed the holder exit codes are conservative (a host that did not answer always stops the lookup), `do_status` tells missing from unavailable and ignores stderr warnings, remote `rm` keeps its guards, and the macOS work handles BSD tools and bash 3.2. I checked its Important claim against `pool_holder` (`.devcontainer/codeo:1144-1170`, which only calls `host_kinds` on the failure path), `detect_kind` (`:1319-1338`, which refuses "both a container and a sandbox exist" without a pool) and the three callers (`cmd_shell` `:1417`, `cmd_rm` `:1650`, `cmd_done` `:2512`).

**Findings.**

- **F25 — blocking — `/codeo:implement`'s.** On a machine with a pool, `codeo rm|shell|done <N>` with no `--container` or `--sandbox` runs straight on a pool host's container whenever the lookup names one, without asking whether a local sandbox of the same issue also exists. Without a pool the same command refuses ("both a container … and a sandbox … exist; add --container or --sandbox"). Scenario: sandbox `codeo-N` on the home machine and a container for N on pool host `b`; `codeo rm N --force`, meant for the sandbox, removes `b`'s container and any unpushed work in it; `codeo shell N` silently opens `b`. No test covers this combination. Needed: on a successful lookup with a remote holder and no kind flag, check `host_kinds` for a local sandbox and refuse as `detect_kind` does; tests for rm, shell and done.
- **F26 — non-blocking — the implementer's.** `local_has` (`.devcontainer/codeo-pool.sh:398-404`) takes the owner from `CODEO_OWNER`, then `serve.conf`'s `owner=`, then the login name; `codeo` (`:976-981`) uses `CODEO_OWNER`, then the login name. When they differ the lookup looks for another name than the command, and `codeo rm N` stops with "no pool host holds #N" for a container that is here. Nothing destructive.
- **F27 — non-blocking — the implementer's.** `.devcontainer/README.md`, the Rotation bullet: "Nothing is started, so one issue never has two containers" overstates; a holder that is down or whose docker does not answer is skipped, and only the tracker's `confirm` stops a duplicate (same family as F16).
- **F28 — non-blocking — the implementer's.** The holder paragraph after the flowchart says that with this machine's Docker not answering "the command stops with `pool: this machine's docker did not answer`"; with `--force` or `--container` it goes on locally (`pool_holder`, exit 4).
- **F29 — non-blocking — the implementer's.** `codeo-pool.sh remove` (`:367-370`) matches the name with `${line%%[[:space:]]*}`, but `pool_lines` accepts a hand-edited indented line; `remove b` then deauthorizes the key and prints `pool: removed b` while the line stays (the indented-entry case of F9). `remove` also has no snapshot and restore when `cmd_sync` fails (`:371-381`), as `add` has.
- **F30 — non-blocking — the plan's.** `local_has` treats any legacy `codeo-N` as held here, even one of another owner; a tracked host that is down is asked twice (about 20 s before exit 5). WSL1 reports as `wsl2` (F9).
- Carried over, still open and non-blocking: F2, F4, F8, F9, F10, F16, F21–F24.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

Blocking: F25. F26–F30 are recorded; F27 and F28 are one-line corrections worth taking with F25.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Earlier blocking findings.** F25 (blocking in round 4) — fixed by 9e228af (`pool_holder` refuses when a remote holder is named and a local sandbox of the same issue exists, unless `--container` or `--sandbox` was given). F27, F28, F29 fixed by 9e228af. F1, F11, F12 and F18 stay fixed.

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 268` printed nothing new. `scope.sh origin/main HEAD`: `suite.shell=true` (47 files changed, 5462 insertions, 263 deletions). `overlap.sh --outside 268`: the same five files as before (non-blocking while `plan.md` has no `### Round 2`).

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` both exit 0.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor written before the start, first healthy host after it); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met | `skipped <name>: did not answer` / `docker did not answer` before the start and before `no host answered`; `t_down_host_shows_ssh_last_line`, `t_docker_unavailable_host_is_skipped_and_reported`, `t_all_docker_unavailable_exits_3_and_starts_nothing` in `tests/home-launch.test.sh` |
| `codeo shell/rm/done <N>` act on the host that holds the container | met, with F31 | `pool_holder` in `.devcontainer/codeo`, `cmd_holder` exit codes 3/4/5/1 in `.devcontainer/codeo-pool.sh`, `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`; but when the lookup fails with a host that did not answer, or with several holders, a local sandbox of the issue takes the command (F31) |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs only (`platform()`, the bash 3.2 scan in `tests/serve-portable.test.sh`, the `serve.conf` path and Docker settings); `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) is the proof. The docs say "not verified" |

**Documentation.** The pool section and flowcharts, the per-platform setup, the touched `docs/*.md` pages, `changelog.d/268.md`, the init overlay, `codeo help serve` and the man page describe the change. The one inaccuracy is the README's "always stops" sentence, which F31 breaks (README holder paragraph).

**Independent review** (`opus`, given the acceptance criteria and the diff only). It confirmed the holder lookup treats the tracking comment as a hint only, the exit codes keep the three cases apart, the F25 refusal matches the no-pool behaviour, `--sandbox` never asks the pool, pool fields are checked on every read and `add` restores on failure. I checked its Critical claim against `pool_holder` (`.devcontainer/codeo:1153-1158`): on every non-zero holder exit, with no kind flag, `host_kinds` is asked and a sandbox-only answer returns locally before the exit code is read.

**Findings.**

- **F31 — blocking — `/codeo:implement`'s.** `pool_holder` (`.devcontainer/codeo:1153-1158`) takes the local-sandbox shortcut for every failed lookup, including exit 5 (a host did not answer) and exit 1 (several hosts hold it), before it reads the exit code. Scenario: the container is on pool host `c`, which is offline, and an old sandbox `codeo-5` exists on the home machine; `codeo rm 5 --force` runs `codeo-sandbox.sh end 5 --force` and exits 0, losing the sandbox's uncommitted work. `codeo done 5` and `codeo shell 5` take the sandbox the same way. With `c` up, or with no pool, the same command refuses ("both a container … and a sandbox … exist"). The README holder paragraph says the command "always stops" for a host that did not answer and for several holders, and that is untrue. No test covers exit 5 or exit 1 with a local sandbox. Needed: take the sandbox shortcut only for exit 3 (every host answered and none holds it) and, as the code stands, exit 4; stop for 5 and 1 and say that `--sandbox` picks the sandbox; tests for rm, shell and done.
- **F32 — non-blocking — the implementer's.** `local_has` (`.devcontainer/codeo-pool.sh:399-405`) counts a legacy `codeo-<N>` of another owner as held here, so on a shared machine `codeo rm N` never reaches the real holder (nothing is destroyed on the pool host). The same cause as F30's legacy-container item.
- **F33 — non-blocking — the plan's.** `cmd_add` does not refuse an address and port already in the pool under another name; both entries then answer `holds`, `cmd_holder` reports "more than one pool host holds #N" unless the tracking comment confirms one, and the machine gets two turns per rotation.
- **F34 — non-blocking — the implementer's.** `serve remove` of a host that still holds containers gives no warning, and `codeo rm N` then reports "no pool host holds #N" although the tracking comment names that host; `cmd_holds` in `codeo-serve.sh` checks only the owner-named container, not the legacy `codeo-<N>`; an `sbx ls` that fails reads as no sandbox, where `detect_kind` refuses without a pool; a down tracked host is asked twice (F30).
- Carried over, still open and non-blocking: F2, F4, F8, F9, F10, F16, F21–F24, F26, F30.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

Blocking: F31. The rest is recorded and routed.

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Earlier blocking findings.** F31 (blocking in round 5) — fixed by 079164c (`pool_holder` takes the local-sandbox shortcut only for lookup exits 3 and 4; a host that did not answer, or several holders, always stop). F25 (blocking in round 4) — fixed by 9e228af. F18, F11, F12 and F1 stay fixed.

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 268` printed nothing new. `scope.sh origin/main HEAD`: `suite.shell=true` (47 files changed, 5555 insertions, 263 deletions). `overlap.sh --outside 268`: the same five files as before (non-blocking while `plan.md` has no `### Round 2`).

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole): `all cases passed`, `exit=0`. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` both exit 0.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor written before the start, first healthy host after it); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met | `skipped <name>: did not answer` / `docker did not answer` before the start and before `no host answered`; `t_down_host_shows_ssh_last_line`, `t_docker_unavailable_host_is_skipped_and_reported`, `t_all_docker_unavailable_exits_3_and_starts_nothing` in `tests/home-launch.test.sh` |
| `codeo shell/rm/done <N>` act on the host that holds the container | met | `pool_holder` in `.devcontainer/codeo`, `cmd_holder` exit codes 3/4/5/1 in `.devcontainer/codeo-pool.sh`; the remote-holder, `--force`, `--container`, local-sandbox and host-did-not-answer cases in `tests/codeo-command.test.sh` and `tests/codeo-pool.test.sh`; the reviewer worked the flag, sandbox, host-state and Docker-state table cell by cell and found no cell that acts on the wrong machine, on the wrong kind of environment, or on a volume of a container that may be alive elsewhere |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs only (`platform()`, the bash 3.2 scan in `tests/serve-portable.test.sh`, the `serve.conf` path and Docker settings); `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) is the proof. The docs say "not verified" |

**Documentation.** The pool section and flowcharts, the per-platform setup, the touched `docs/*.md` pages, `changelog.d/268.md`, the init overlay, `codeo help serve` and the man page describe the change, apart from the three README sentences in F36-F38.

**Independent review** (`opus`, given the acceptance criteria and the diff only). It found no Critical issue. It confirmed the lookup stops for a host that did not answer and for several holders even with `--force --container`, `--force` reaches a remote only when given and `done` never passes it, `--sandbox` skips the lookup, a remote holder plus a local sandbox with no flag is refused, pool fields are checked on every read, and the macOS and WSL2 setup is documented. I checked its README claim (F36) against `tests/codeo-command.test.sh` (`t_rm_force_cleans_a_leftover_when_no_host_holds_it`: a plain `rm 5 --force` stops with `no container … or sandbox … found`, as `detect_kind` does without a pool) and `cmd_rm` (`.devcontainer/codeo:1658-1660`).

**Findings.** All non-blocking.

- **F35 — non-blocking — the implementer's.** When a pool host holds the container, no kind flag was given and `sbx` is installed but `sbx ls` fails, `pool_holder` (`.devcontainer/codeo:1172-1181`) reads that as no sandbox and acts on the remote container; without a pool `detect_kind` refuses and says to pick a kind. Scenario: a local sandbox `codeo-5`, a remote container for #5, the sbx daemon briefly down, and `codeo rm 5 --force` removes the remote container. It needs three conditions together, the code comment states the choice, and a test pins it; the README does not mention it. Not blocking: the command acts on the host the criterion names, and the sandbox's existence is unknowable at that moment.
- **F36 — non-blocking — the implementer's.** `.devcontainer/README.md:485` says `codeo rm <N> --force` removes a leftover volume or image here once every host answered; with no kind flag the local path stops first (`no container … or sandbox … found`, as without a pool), and only `--force --container` removes it.
- **F37 — non-blocking — the implementer's.** The holder flowchart and paragraph (README:464-483) omit the local sandbox: with every host answered and none holding the container, `codeo rm N` with no flag goes on to a local sandbox, and a remote holder plus a local sandbox with no flag is refused as ambiguous.
- **F38 — non-blocking — the implementer's.** README:485 says several holders always stop the command; when the tracking comment names a host that confirms it, `cmd_holder` returns it without asking the others (`codeo-pool.sh:439-446`).
- **F39 — non-blocking — the plan's.** The pool's ssh calls set `ConnectTimeout` only; a host whose sshd answers and whose Docker hangs holds `/codeo:init`'s start or `codeo shell|rm` indefinitely. The exit-5 message names no `--sandbox` way forward. A down tracked host is asked twice (F30).
- Carried over, still open and non-blocking: F2, F4, F8, F9, F10, F16, F21–F24, F26, F30, F32–F34.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs. The engineer's decision on whether to merge before those runs is theirs.

No blocking finding. F35–F39 are recorded for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

### Round 7 — 2026-12-05

Graded base: 6d076a5337c58ec081d5de521a6c09af917e3496

**Earlier blocking findings.** The CI failure sent back by `close.md` round 2 (three tests in `tests/serve.test.sh` that depended on the machine's docker and login name) — fixed by 3269659 (`mk_nodocker` builds a `PATH` with no docker; the pool-line test takes the user from `id -un`). F31 (blocking in round 5) — fixed by 079164c. F25 and F18 stay fixed. `close.md`'s `qc round at review: 6`: this round is 7, newer.

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 268` printed nothing new. `scope.sh origin/main HEAD`: `suite.shell=true` (48 files changed, 5683 insertions, 264 deletions). `overlap.sh --outside 268`: the same five files as before (non-blocking while `plan.md` has no `### Round 2`).

**Build.** Suite `shell`, build command `true`: ok.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test` command, whole), run twice:
- normally in this container (no docker on `PATH`, login `dev`): `all cases passed`, `exit=0`;
- under runner-like conditions, as `close.md` asked: a fake `docker` (exit 99) at the end of `PATH`, `USER` and `LOGNAME` set to `runner`, and an `id` that prints `runner` in front: `all cases passed`, `exit=0`.

`bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` ran clean in round 6 and this round's diff against it is tests and dossiers only. GitHub CI on #287 for head d5d91c8, read with `gh pr view 287 --json statusCheckRollup`: `tests` COMPLETED SUCCESS; `qc-verdict` FAILURE, which is expected while the dossier is live under `.codeo/268/` after the send-back, and `/codeo:close` archives it again.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Successive starts rotate across the healthy hosts | met | `.devcontainer/scripts/home-launch.sh` `pool_main` (cursor written before the start, first healthy host after it); rotation, cursor and no-retry cases in `tests/home-launch.test.sh` |
| A down host is skipped and reported | met | `skipped <name>: did not answer` / `docker did not answer` before the start and before `no host answered`; `t_down_host_shows_ssh_last_line`, `t_docker_unavailable_host_is_skipped_and_reported`, `t_all_docker_unavailable_exits_3_and_starts_nothing` in `tests/home-launch.test.sh` |
| `codeo shell/rm/done <N>` act on the host that holds the container | met | `pool_holder` in `.devcontainer/codeo`, `cmd_holder` exit codes 3/4/5/1 in `.devcontainer/codeo-pool.sh`; `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`; the reviewer again found no cell that acts on the wrong machine or the wrong kind of environment |
| The service runs on macOS and WSL2 hosts as well as Linux | not yet checkable on a real host | code and stubs only (`platform()`, the bash 3.2 scan in `tests/serve-portable.test.sh`, the `serve.conf` path and Docker settings); `bash tests/serve-live.sh` on a Mac and in WSL2 (plan Task 12, the engineer's) is the proof. The docs say "not verified" |

**Documentation.** Unchanged since round 6 apart from the dossiers; the README sentences of F36–F38 are still open (below).

**Independent review** (`opus`, given the acceptance criteria and the diff, and asked above all to look for machine-dependent tests and at `shell|rm|done`). It found no Critical or Important issue. It ran the 14 changed test files as they are and again with a logging fake `docker` on `PATH`, `id -un` returning `runner` and another `hostname`: every file passed and the fake docker was never called. It found that `codeo-command.test.sh` runs under `env -i` with a docker-free `sys/` directory, `serve.test.sh`'s `mk_nodocker` has no system `PATH`, and WSL2 detection reads a seam, not the runner's kernel.

**Findings.** All non-blocking.

- **F40 — non-blocking — the implementer's.** `tests/serve.test.sh:1087-1093` (`t_start_under_the_name_local_exports_the_machine_hostname`) computes its expectation with the real `hostname` or `uname -n`, but the service runs with a `uname` stub that ignores `-n`; on a machine without `hostname` (Fedora, Alpine minimal images) it fails. The GitHub Ubuntu runner has `hostname`, so CI passes. Stub `hostname` in the case, as the next case does.
- **F41 — non-blocking — the implementer's.** `tests/serve-portable.test.sh:90` passes without checking anything when `pgrep` is absent; `tests/serve.test.sh` (~451, 520 and older cases) uses GNU `stat -c`, which fails on a Mac checkout; `tests/codeo-pool.test.sh:393`'s name says "trusts local" and asserts the opposite.
- **F42 — non-blocking — the implementer's.** `codeo shell|rm|done` with a local sandbox and a pool host that did not answer stop with "no pool host holds #N (it may be on a host that did not answer: …)" and name no `--sandbox` way forward (F39's hint); `.devcontainer/codeo` has no trap for the `.holder-err.XXXXXX` temp file.
- **F43 — non-blocking — the plan's.** On a pool host `holds` applies `serve.conf`'s `path`, `docker_host` and `docker_config`, but `codeo-pool.sh run` starts `bash -lc 'codeo shell|rm N --container'` with the login shell's `PATH` alone; a docker directory set only in `~/.zprofile` (OrbStack, Colima) makes `holds` find the container and the remote `codeo rm` fail. The README names `codeo`'s `PATH` for `bash -l` and not docker's. The init overlay's exit-0 bullet names the container `codeo-<owner>-<N>`, but on a pool host the owner part is that host's.
- **F44 — non-blocking — the plan's.** `codeo update --version <older tag>` stops with `could not download …; nothing changed` for a release that has no `codeo-pool.sh` (the same finding as F10); the README still says `--version` picks another release.
- Carried over, still open and non-blocking: F2, F4, F8, F9, F10, F16, F21–F24, F26, F30, F32–F39.
- The criterion-4 gap (macOS and WSL2 on real hosts) is not a finding against the code: it is plan Task 12, which the engineer runs.

No blocking finding. The rest is recorded for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-05 — Q1 raised (overlap with #194) · cost: codeo 1.0.14 · 0m · opus-5-5 145k in + 512k cached / 3k out
- 2026-12-05 — round 1: Q1 answered, graded, back to implement (F1) · cost: codeo 1.0.14 · 8m · opus-5-5 295k in + 3.2M cached / 37k out · sonnet-5-5 166k in + 1.8M cached / 10k out
- 2026-12-05 — round 2: Q2 raised (overlap with #194 on tests/codeo-help.test.sh) · cost: codeo 1.0.14 · 0m · opus-5-5 221k in + 269k cached / 2k out
- 2026-12-05 — round 2: Q2 answered, graded, back to implement (F11, F12) · cost: codeo 1.0.14 · 8m · opus-5-5 395k in + 3.9M cached / 37k out · sonnet-5-5 29k in + 1.7M cached / 8k out
- 2026-12-05 — round 3: graded, back to implement (F18) · cost: codeo 1.0.14 · 9m · opus-5-5 455k in + 4.1M cached / 49k out · sonnet-5-5 27k in + 1.2M cached / 5k out
- 2026-12-05 — round 4: graded, back to implement (F25) · cost: codeo 1.0.14 · 8m · opus-5-5 270k in + 3.4M cached / 31k out · sonnet-5-5 125k in + 440k cached / 1k out
- 2026-12-05 — round 5: graded, back to implement (F31) · cost: codeo 1.0.14 · 7m · opus-5-5 346k in + 3.7M cached / 26k out · sonnet-5-5 25k in + 791k cached / 1k out
- 2026-12-05 — round 6: graded, clear (F35-F39 non-blocking) · cost: codeo 1.0.14 · 6m · opus-5-5 391k in + 3.1M cached / 28k out · sonnet-5-5 28k in + 995k cached / 2k out
- 2026-12-05 — round 7: graded, clear (F40-F44 non-blocking) · cost: codeo 1.0.14 · 15m · opus-5-5 576k in + 9M cached / 49k out · sonnet-5-5 25k in + 1.7M cached / 4k out

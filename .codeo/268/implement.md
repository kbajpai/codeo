# Issue #268 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 4, finished (send-back from `qc.md` round 3). F18 (blocking) and F19, F20 are fixed and reviewed. Task 12 (the live runs on a Mac and in WSL2) is the engineer's. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Task 12 is engineer-run (`Runs on: the engineer's host`). Because a second start of the same issue is refused, the pool rotation check needs two issues: `bash tests/serve-live.sh --pool <name>=<user>@<address>[:<port>] --pool … --issue A --branch X --issue2 B --branch2 Y`, with both branches on origin and holding `.codeo/<N>/init.md`. The plan's command used one issue.
- macOS and WSL2 support is tested with stubs only; the docs say "not verified on a real host" until Task 12 has run.

## Outcome

**Built:** the host pool. `codeo serve add|remove|hosts` keep `~/codeo/pool.conf` (new `codeo-pool.sh`, synced to the `codeo-serve-<owner>` volume with a `known_hosts`); `home-launch.sh` rotates across healthy hosts (status on every host, a cursor in `/workspaces/.codeo-pool`, `skipped <name>: did not answer`, `no host answered` exit 3, `#N is already on <name>` refusal, no retry of a failed start); `codeo shell|rm|done <N>` run on the holder (tracker `holder`, confirmed by `serve holds`, else ask every host); `codeo-serve.sh` runs on Linux, macOS and WSL2 (bash 3.2, `serve.conf` path/Docker settings, credential-free Docker config on macOS, `authorize`/`deauthorize`/`holds`); the init overlay names the host and skipped hosts; `tests/serve-live.sh` takes `--pool`, `--issue`, `--issue2`, `--branch`, `--branch2` and prints the platform first.

**Documentation changed:** `.devcontainer/README.md` (A pool of hosts, two Mermaid diagrams, per-platform setup), `docs/first-workflow.md`, `docs/troubleshooting.md`, `docs/updating.md`, `docs/container-templates.md`, `docs/setting-up.md`, `docs/release-checklist.md`, `changelog.d/268.md`, `codeo help serve` and the man page.

**Build:** suite `shell`, build command `true`: ok. `bash tests/run.sh` (whole suite): all cases passed, exit 0.

**Deviations:** (1) `tests/serve-live.sh` gained `--issue2`/`--branch2` (two starts need two issues). (2) A final whole-branch review found the tracking row was never closed on a service-installed host (the tracker now reads the service's `name` from `serve.conf`); it and the stale help/man/README text were fixed in a170c80 and 03bb264. (3) Minor findings left deliberately are in the SDD ledger (timing/orphaned `tail`, non-atomic `write_conf`, no lock on concurrent `add`, sequential status calls).

**Base branch:** merged at step 2a, no conflict.

### Round 2 — 2026-12-05
(send-back from qc.md round 1)

**Base branch:** `sync-main.sh`: the branch already contains origin/main; `overlap.sh 268` printed nothing new (#194 was answered at QC Q1).

**Built (fixing QC round 1):**
- **F1 (blocking).** `do_status` separates a missing container (`docker inspect` rc 1 with `No such object`/`No such container`) from any other docker failure, which now answers `serve: <name> docker unavailable`. The pool client skips such a host (`home-launch: skipped <name>: docker did not answer`) and counts it as not answering, so all-unavailable exits 3 `no host answered`; the single-host `status` refuses with `home-launch: refused: <name> docker is unavailable on the host`. The cursor is written before the start (after the held-elsewhere refusal and the no-host-answered exit), so a host whose start fails no longer pins successive starts; there is still no retry within a request. `codeo serve authorize` refuses, before writing anything, when `docker` does not resolve on the recorded PATH.
- **F3.** A start under the serve name `local` exports the machine's hostname (computed as the tracker computes it, accepted only when it is made of letters, digits, `.`, `_` and `-`) to the tracker, so the shared tracking comment no longer records `local` for every installed machine; a pool name is exported as is. `codeo-pool.sh holder` no longer believes a tracked `local` this machine does not hold, and asks the pool.
- **F5.** `codeo help serve` and the man page say `holds` serves the holder lookup (`shell`/`rm`/`done`), not `add`/`remove`.
- **F6.** `codeo serve add` prints the manual `deauthorize` line on every failure after a successful `authorize`.
- **F7.** `.devcontainer/README.md` states what `codeo done` prints with and without a pool after a hand removal, and that `install` on an installed machine rewrites `serve.conf` and `serve.known_hosts` and syncs the pool.

**Documentation changed:** `.devcontainer/README.md`, `codeo help serve`, `.devcontainer/codeo.1`.

**Build:** suite `shell`, build command `true`: ok. Covering tests per item passed (serve, home-launch, codeo-pool, track, track-holder, codeo-command, codeo-help, completion, manpage, host-launch, serve-portable, script-help, containers, template-manifest, container-stamp, cmd-mode); `containers.sh --check` and `man-embed.sh --check` clean. The whole suite is `/codeo:qc`'s.

**Deviations / left alone:** F2, F4, F8, F9, F10 were recorded by QC as non-blocking and are deliberately not in this round. Pool `status`/`ping` listings still count a docker-unavailable host as answered and `ping` prints `ok` for it (the service is reachable; only `start` skips it) — a minor, not changed. `t_home_has_no_engine_calls` was loosened from "never says docker" to "never runs docker" because the client now repeats the host's `docker unavailable` words; it still fails on any engine call. A comment in `do_start` is imprecise about the tracker's name lookup (behaviour is correct).

### Round 3 — 2026-12-05
(send-back from qc.md round 2)

**Base branch:** `sync-main.sh`: the branch already contains origin/main; `overlap.sh 268` printed nothing new.

**Built (fixing QC round 2):**
- **F11 (blocking).** `do_status` inspects with `docker inspect --type container`, so a container that is gone while a same-named volume is left behind reads `missing`, not `docker unavailable`; the "no such object/container" test is case-insensitive (F17).
- **F12 (blocking).** The tracker ignores the serve name `local` when it names the machine (`conf_name`), so a hand-started row records the machine's hostname and `codeo rm` on one machine closes only its own row; a pool-authorized host still records its pool name, and `mark` still matches the serve name or the hostname. The comments in `do_start` and `codeo-track.sh` say what the code does.
- **F13.** `codeo serve add`, `remove` and `sync` refuse with one line naming `codeo serve install` when `serve.conf` exists but `serve.known_hosts` does not, before anything is written.
- **F14.** `home-launch.sh` prints the `skipped <name>: …` lines before `home-launch: no host answered`; the init overlay (template and the repo's copy), the README, `docs/first-workflow.md`, `docs/troubleshooting.md` and `changelog.d/268.md` say no host could take a start (down, or its Docker not answering).
- **F15, F17.** The README holder flowchart and text (a tracked `local` is not believed), the `serve.conf` key list, the install-key sentences and the changelog wording are corrected.

**Documentation changed:** `.devcontainer/README.md`, `docs/first-workflow.md`, `docs/troubleshooting.md`, `changelog.d/268.md`, the init overlay.

**Build:** suite `shell`, build command `true`: ok. Covering tests per item passed (serve, codeo-pool, home-launch, track, track-holder, codeo-command, codeo-help, completion, manpage, host-launch, serve-portable, script-help, containers, template-manifest, container-stamp, cmd-mode, init-overlay, readme, links); `containers.sh --check` and `man-embed.sh --check` clean. The whole suite is `/codeo:qc`'s.

**Deviations / left alone:** F16 (the "one issue never has two containers" wording, the one-misconfigured-host refusal) and the earlier non-blocking F2, F4, F8, F9, F10 are deliberately not in this round. A tracking row recorded as `local` by an earlier commit of this branch is never closed by `codeo rm` (closing it would bring back the cross-machine collision); the existing test `mark_finds_the_row_the_service_wrote` was rewritten to use a pool name because the service now exports the hostname under `name=local`. `cmd_check` still inspects its home-container candidate without `--type container` (a same-named volume only makes it try the next candidate).

### Round 4 — 2026-12-05
(send-back from qc.md round 3)

**Base branch:** `sync-main.sh`: the branch already contains origin/main; `overlap.sh 268` printed nothing new.

**Built (fixing QC round 3):**
- **F18 (blocking).** `codeo-pool.sh holder` exits 3 when every host answered and none holds the container, 4 when this machine's Docker did not answer, 5 when no answering host holds it but a host did not answer (the tracked host being down included), and 1 for several holders or any other failure. `pool_holder` in `codeo` falls through to the local path on 3 or 4 when `--force` was given to `rm` or the kind is `container`, so `codeo rm <N> --force` cleans up a leftover volume or image on a machine with a pool exactly as without one; it always stops on 5 (a container may be alive on the host that did not answer, so nothing is removed locally) and on 1, printing the lookup's message with its `skipped <name>: did not answer` lines. `codeo shell <N>` with this machine's Docker down names Docker instead of "no pool host holds".
- **F19.** `do_status` reads Docker's stderr from a temporary file, so a warning on a successful `docker inspect` no longer turns a running container into `stopped`; the file is removed on every path.
- **F20.** The init overlay and its template relay both `skipped <name>: did not answer` and `skipped <name>: docker did not answer`, and the "already on" bullet says to run `codeo shell <N>` on the home machine, which opens the container on the host that holds it.

**Documentation changed:** `.devcontainer/README.md` (holder paragraph and flowchart), `codeo-pool.sh` help and exit-status text, the init overlay.

**Build:** suite `shell`, build command `true`: ok. Covering tests passed (codeo-command, codeo-pool, serve, home-launch, track-holder, codeo-help, completion, manpage, host-launch, serve-portable, script-help, containers, template-manifest, container-stamp, cmd-mode, init-overlay, readme, links); `containers.sh --check` and `man-embed.sh --check` clean. The whole suite is `/codeo:qc`'s.

**Deviations / left alone:** F21-F24 and the earlier non-blocking findings (F2, F4, F8, F9, F10, F16 and the round-2 minors) are deliberately not in this round. The re-review noted two minor test gaps: no dedicated test for the tracked-host-down case (it shares the scan path) and none for exit 5 taking precedence over 4 (5 wins, the safe choice).

### Round 5 — 2026-12-05
(send-back from qc.md round 4)

**Base branch:** `sync-main.sh`: the branch already contains origin/main; `overlap.sh 268` printed nothing new.

**Built (fixing QC round 4):**
- **F25 (blocking).** With no `--container` or `--sandbox`, `pool_holder` in `codeo` checks this machine's sandboxes when the holder lookup names a pool host. A local sandbox of the same issue stops `codeo shell|rm|done <N>` with `both a container (on <host>) and a sandbox (codeo-<N>) exist; add --container or --sandbox to pick one`, as without a pool, before anything runs on the host. Only `sbx ls` is asked: a missing or failing sbx is no sandbox and never blocks reaching the remote holder, and a Docker that does not answer on the home machine does not either. `--container` still runs on the host.
- **F27, F28.** The README Rotation bullet says the held check covers the hosts that answer and that the tracker's confirmation is the second line; the holder paragraph says that with this machine's Docker not answering the command prints the Docker message and goes on locally under `--force` or `--container`.
- **F29.** `codeo-pool.sh remove` trims leading whitespace before comparing the name, so a hand-edited indented `pool.conf` entry is removed.

**Documentation changed:** `.devcontainer/README.md` (Rotation bullet, holder paragraph).

**Build:** suite `shell`, build command `true`: ok. Covering tests passed (codeo-command, codeo-pool, serve, home-launch, track-holder, codeo-help, completion, manpage, host-launch, serve-portable, script-help, containers, template-manifest, container-stamp, cmd-mode, init-overlay, readme, links); `containers.sh --check` and `man-embed.sh --check` clean. The whole suite is `/codeo:qc`'s.

**Deviations / left alone:** F26 and F30 and the earlier non-blocking findings are deliberately not in this round. F25 asks `sbx ls` directly instead of `host_kinds`, because `host_kinds` also lists Docker containers and an existing test asserts no Docker call on a remote holder. The fix was reviewed by reading the diff and re-running codeo-command and codeo-pool, not by a separate reviewer dispatch.

### Round 6 — 2026-12-05
(send-back from qc.md round 5)

**Base branch:** `sync-main.sh`: the branch already contains origin/main; `overlap.sh 268` printed nothing new.

**Built (fixing QC round 5):**
- **F31 (blocking).** `pool_holder` in `codeo` takes the local-sandbox shortcut only when the holder lookup exits 3 (every host answered, none holds the container) or 4 (this machine's Docker did not answer, no host holds it). When a host did not answer (exit 5) or several hosts hold the container (exit 1), `codeo shell|rm|done <N>` print the lookup's message and stop even when a local sandbox of the issue exists; `--sandbox` picks the sandbox. The new test covers `rm`, `rm --force`, `shell` and `done` at both exit codes and checks that nothing runs, plus exit 3 still reaching the sandbox.

**Documentation changed:** none. The README holder paragraph and flowchart, `codeo help` and the man page already said that a host that did not answer and several holders always stop the command.

**Build:** suite `shell`, build command `true`: ok. Covering tests passed (codeo-command, codeo-pool, serve, home-launch, track-holder, codeo-help, completion, manpage, host-launch, serve-portable, script-help, containers, template-manifest, container-stamp, cmd-mode, init-overlay, readme, links); `containers.sh --check` and `man-embed.sh --check` clean. The whole suite is `/codeo:qc`'s.

**Deviations / left alone:** F32-F34 and the earlier non-blocking findings are deliberately not in this round. The fix was reviewed by reading the diff and re-running codeo-command, not by a separate reviewer dispatch.

### Round 7 — 2026-12-05
(send-back from close.md round 2)

**Base branch:** `sync-main.sh`: the branch already contains origin/main; `overlap.sh 268` printed nothing new.

**Built (fixing the CI failure on the pull request):** CI's `tests` check failed on three tests in `tests/serve.test.sh` that depend on the machine they run on; they passed in the dev container (no docker, login `dev`) and failed on the runner (a real `/usr/bin/docker`, login `runner`). The finding held against the tests.
- `t_status_tells_a_missing_container_from_a_docker_that_cannot_answer` and `t_authorize_without_docker_refuses_before_writing` hid docker by moving the stub aside while the real `PATH` stayed appended. A new helper `mk_nodocker` builds a `PATH` of symlinks to the stubs without docker and to the real tools the service needs, and `req` and `verb` use it through `run_path`; no real docker can be found.
- `t_install_saves_known_hosts_and_syncs_the_pool` takes the login name from `id -un` instead of the literal `dev`.
- Only `tests/serve.test.sh` changed; no product code. A scan of the other tests found none that hides a docker stub or hard-codes a login name (the `/home/dev` and `host_user=dev` hits are image or stub constants).
- Run under CI-like conditions, with a fake `docker` (exit 99) at the end of `PATH`, `USER=runner` and an `id` printing `runner`: `serve` passes; before the change the same conditions failed all three tests. host, host-launch, codeo-pool, home-launch, meta, serve-portable, owner and cmd-mode also pass under those conditions.

**Documentation changed:** none.

**Build:** suite `shell`, build command `true`: ok. `containers.sh --check` and `man-embed.sh --check` clean. The whole suite is `/codeo:qc`'s.

**Deviations / left alone:** F32-F39 and the earlier non-blocking findings. The fix was reviewed by reading the diff and re-running `tests/run.sh serve` with a fake docker at the end of `PATH` and a fake `id`, not by a separate reviewer dispatch.

## Log

- 2026-12-05 — implemented, plan tasks 1-11 (12 is the engineer's) · cost: codeo 1.0.14 · 119m · sonnet-5-5 2M in + 57M cached / 398k out
- 2026-12-05 — round 2, fixes for qc round 1 (F1, F3, F5-F7) · cost: codeo 1.0.14 · 14m · sonnet-5-5 254k in + 9.1M cached / 48k out
- 2026-12-05 — round 3, fixes for qc round 2 (F11, F12, F13, F14, F15, F17) · cost: codeo 1.0.14 · 9m · sonnet-5-5 200k in + 7.2M cached / 35k out
- 2026-12-05 — round 4, fixes for qc round 3 (F18, F19, F20) · cost: codeo 1.0.14 · 33m · sonnet-5-5 212k in + 8M cached / 42k out
- 2026-12-05 — round 5, fixes for qc round 4 (F25, F27, F28, F29) · cost: codeo 1.0.14 · 26m · sonnet-5-5 102k in + 3.3M cached / 16k out
- 2026-12-05 — round 6, fix for qc round 5 (F31) · cost: codeo 1.0.14 · 11m · sonnet-5-5 82k in + 2.2M cached / 11k out
- 2026-12-05 — round 7, fix for close round 2 (CI: serve tests depended on docker and login name) · cost: codeo 1.0.14 · 6m · sonnet-5-5 83k in + 2.4M cached / 13k out

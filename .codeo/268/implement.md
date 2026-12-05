# Issue #268 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 2, finished (send-back from `qc.md` round 1). F1 (blocking) and F3, F5, F6, F7 are fixed and reviewed. Task 12 (the live runs on a Mac and in WSL2) is the engineer's. Next: `/codeo:qc`.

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

## Log

- 2026-12-05 — implemented, plan tasks 1-11 (12 is the engineer's) · cost: codeo 1.0.14 · 119m · sonnet-5-5 2M in + 57M cached / 398k out
- 2026-12-05 — round 2, fixes for qc round 1 (F1, F3, F5-F7) · cost: codeo 1.0.14 · 14m · sonnet-5-5 254k in + 9.1M cached / 48k out

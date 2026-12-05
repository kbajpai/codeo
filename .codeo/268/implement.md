# Issue #268 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 1, finished. Tasks 1-11 of `docs/plans/2026-12-05-host-pool-268.md` are built, reviewed and committed; the full suite passes. Task 12 (the live runs on a Mac and in WSL2) is the engineer's. Next: `/codeo:qc`.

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

## Log

- 2026-12-05 — implemented, plan tasks 1-11 (12 is the engineer's) · cost: codeo 1.0.14 · 119m · sonnet-5-5 2M in + 57M cached / 398k out

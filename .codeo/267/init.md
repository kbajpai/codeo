# Issue #267 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 |
| Branch | `feat/267-host-service-that-starts-issue` |
| Owner | kbajpai |
| Updated | 2026-12-04 |

## Where this stands

Initialized: branch `feat/267-host-service-that-starts-issue` cut off `origin/main` at `160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f` and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 — A host service that starts an issue's dev container on request from the home container, so /codeo:init can launch it and VS Code can attach remotely |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/267-host-service-that-starts-issue` off `main` at `160e4b7` |
| Board | Ready → In progress |

**Problem.** In the home container, `/codeo:init` cuts and pushes the branch and then only prints the host commands (`codeo issue <N> <branch>`, `codeo shell <N>`), because the home container deliberately has no container engine (`.devcontainer/README.md:399`, rule `cleanup-03`). The issue adds a small Linux-only service on the host that starts `codeo-<N>` when init asks, accepting only fixed start and status operations, validating the number and branch, and authenticating callers. Init falls back to the printed commands when no service is reachable, and VS Code can attach to the started container.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With the service running, `/codeo:init #<N>` in the home container ends with `codeo-<N>` running on the host and its lock taken, with no host terminal.
- [ ] Without the service, init behaves as it does today and prints the manual commands.
- [ ] The service refuses an unknown or malformed request (bad number, branch not on origin, extra arguments) and runs no other container command.
- [ ] A caller that is not the home container is refused.
- [ ] The home container still has no container engine and no Docker socket.
- [ ] VS Code can attach to the started container (documented steps).
- [ ] The service and its docs state the Linux-only scope.
- [ ] Tests cover the request validation, the refusal cases and the no-service fallback.

**Out of scope.** Sandboxes (being phased out), macOS and Windows hosts, a pool of servers (the Day-2 follow-up), opening a shell or VS Code window for you, and replacing `codeo go`.

**Open at intake.** How the home container reaches the service (a mounted Unix socket, a host-local port, or a request through the repository) and how a caller is authenticated; how, and whether, the new container is signed in with `claude auth login`. The issue marks both "nobody can answer yet", so `/codeo:plan` decides them. Related: #133, #152, and #268 (a pool of hosts, which builds on this; the protocol must not hard-code one host). Overlap to plan around: #199 (in flight, `feat/199-give-containers-sandboxes-volumes-owner`) edits `.devcontainer/codeo-container.sh`, `devcontainer.json` and the start script, which this issue's container start also touches; `/codeo:plan` runs `overlap.sh` and should sequence accordingly.

## Log
- 2026-12-04 — initialized: branch feat/267-host-service-that-starts-issue off main at 160e4b7 · cost: unavailable

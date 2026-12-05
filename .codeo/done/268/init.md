# Issue #268 — init

| | |
|---|---|
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Owner | kbajpai |

## Where this stands

Initialized. Branch `feat/268-run-issue-containers-pool-macos` off `main` at `6d076a5337c58ec081d5de521a6c09af917e3496`. Next: `/codeo:plan` in the issue's container.

## Questions

1. The issue says "Depends on #267". — answered: #267 closed 2026-12-05 (PR #285), so #268 can start now

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 — Run issue containers on a pool of macOS, Linux and WSL2 hosts, chosen round-robin |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/268-run-issue-containers-pool-macos` off `main` at `6d076a5337c58ec081d5de521a6c09af917e3496` |
| Board | Ready → In progress |

**Problem.** The home container should be able to ask any server in a configured pool of macOS, Linux and WSL2 hosts to start an issue container. Requests go round-robin, skipping down hosts, and the host holding `codeo-<N>` is recorded so later commands find it. #267's single Linux host is a limit.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Successive starts rotate across the healthy hosts.
- [ ] A down host is skipped and reported.
- [ ] `codeo shell/rm/done <N>` act on the host that holds the container.
- [ ] The service runs on macOS and WSL2 hosts as well as Linux.

**Out of scope.** Weighting or load-aware scheduling, and moving a running container between hosts.

**Open at intake.** Depends on #267 (closed, PR #285).

## Log

- 2026-12-05 — initialized: branch feat/268-run-issue-containers-pool-macos off main at 6d076a5 · cost: codeo 1.0.14 · 2m · sonnet-5-5 22k in + 742k cached / 5k out

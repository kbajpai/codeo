# Issue #199 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` |
| Owner | kbajpai |
| Updated | 2026-12-04 |

## Where this stands

Initialized: branch `feat/199-give-containers-sandboxes-volumes-owner` cut off `origin/main` at `160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f` and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 — Give containers, sandboxes and volumes an owner, and close the low-severity container gaps |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` off `main` at `160e4b7` |
| Board | Ready → In progress |

**Problem.** When several engineers share one Docker daemon, every container mounts the same `codeo-gh` and `codeo-git` volumes, so everyone shares one GitHub login and the last `gh auth login` wins, and the start script never overwrites an existing git identity, so a second user's commits are authored as the first. Names are bare (`codeo-<N>`, `codeo-home`, volume `codeo-<N>`, image `codeo-dev:codeo-<N>`) with no repo or user prefix and no ownership label; `codeo rm` restarts a running container before removing it and `--force` skips all checks; a leftover `codeo-N` volume is reused whatever its owner; cleanup's `docker rm -f` fallback skips the unpushed-work check. The issue also lists lower-severity gaps C9-C14.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Two users and two repos on one host get distinct names and volumes.
- [ ] `rm` of another user's container is refused without restarting it.
- [ ] A leftover volume of a different owner or repo is not reused.
- [ ] The fallback removal in cleanup checks for unpushed work.
- [ ] Tests cover each case.

**Out of scope.** Hardening the sandbox image or download verification (separate low-priority issue).

**Open at intake.** None stated by the issue. Parent is #194 (audit findings C1-C14, B12). Key requirements also name C9-C14 items (pinned downloads, role-guard override documentation, repo-identity comparison, `rm`/`--rebuild` race windows, sandbox `check_name`, fail-open hooks) that no acceptance criterion covers; `/codeo:plan` should say which it takes, given the Out of Scope line on download verification.

## Log
- 2026-12-04 — initialized: branch feat/199-give-containers-sandboxes-volumes-owner off main at 160e4b7 · cost: unavailable

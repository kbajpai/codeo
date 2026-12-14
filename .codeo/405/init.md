# Issue #405 — init

| | |
|---|---|
| Issue | [#405](https://github.com/kbajpai/codeo/issues/405) |
| Branch | `feat/405-make-codeo-home-single-home` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Initialized. Branch `feat/405-make-codeo-home-single-home` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c`. Nothing is open. Next is `/codeo:plan`, in the issue's container; read this file first rather than re-fetching the issue.

## Questions

None.

## Notes

- 2026-12-14 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 — Make codeo home the single home environment and unify codeo go, codeo done, codeo issue and pool behaviour |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/405-make-codeo-home-single-home` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c` |
| Board | Ready → In progress |

**Problem.** Adopting the home container (`codeo home`) still forces a second, host `~/codeo-home` clone plus host `claude` and the `codeo` plugin, with inconsistent rules: `codeo go` and `codeo done` hard-require `CODEO_HOME_CLONE`; `codeo shell`, `rm` and `done` are pool-aware but `go` and `issue` always run locally; `codeo go` silently promotes `Backlog` cards to `Ready` (and mishandles `none`/`unset`, calling `/codeo:init --approved` after a refused move); and `/codeo:close` points to `codeo rm <N>`, which never records the removal in `/codeo:cleanup`'s ledger, unlike `codeo done <N>`. Standardize on `codeo-<owner>-home` as the one home environment and align `go`, `done`, `issue` and `/codeo:close` around one set of rules.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a host with `codeo home` running and **no** host `~/codeo-home` clone and **no** host `claude` install, `codeo go <N>` and `codeo done <N>` succeed by running inside `codeo-<owner>-home`.
- [ ] With a configured board, `codeo go <N>` refuses issues in `Backlog`, `none`, or `unset` (before invoking `claude`) with a clear message naming the current status and `/codeo:triage`, and starts issues in `Ready`.
- [ ] With a host pool configured, `codeo go <N>` starts the issue container on the next healthy pool host (same as `/codeo:init` inside `codeo shell home`) and prints the host and container name.
- [ ] On a host with an explicit `$CODEO_HOME_CLONE` (or inside a host `codeo-home` checkout without a home container), `codeo go` and `codeo done` still work as a fallback.
- [ ] `/codeo:close`'s post-merge instructions recommend `codeo done <N>` for finished issues (keeping `codeo rm <N>` for stashes/abandons/manual removal), so cleanup recording stays in sync.
- [ ] `docs/quickstart.md` presents one clear home-container-first setup with no contradictory host-clone requirement.
- [ ] `scripts/containers.sh --check`, `tools/man-embed.sh --check`, and `bash tests/run.sh` pass with tests covering container-delegated `go`/`done`, the `Ready`-only gate (including `Backlog`, `none`, `unset`), pool scheduling via `go`, and host-clone fallback.

**Out of scope.** Making `codeo list` pool-aware (#383); making `codeo open` attach VS Code to dev containers (#379); persisting `agy` sign-in (#358) or per-owner `claude` sign-in across containers; removing host `codeo-home` support entirely (it stays as a fallback).

**Open at intake.** Both are for `/codeo:plan`: (1) how `codeo go` surfaces active-lease warnings from `/codeo:init` while keeping stdout parseable (`container:` / `branch:`); (2) whether `codeo issue <N>` dispatches to a pool host itself when run on a controller, or stays local-only with a note pointing to `codeo go` / `/codeo:init`. The issue says to sequence it after #382 (merged), and notes #379 (merged), #383 and #337 as related.

## Log

- 2026-12-14 — initialized: branch feat/405-make-codeo-home-single-home off main at 421fced6884f05610757a413ff5620ee15bf8a5c · cost: codeo 1.1.1 · 1m · sonnet-5-5 29k in + 1.8M cached / 6k out · time: model 0m46s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m52s · on linux-x86_64

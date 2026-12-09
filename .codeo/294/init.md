# Issue #294 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/294 |
| Branch | `feat/294-run-live-checks-post-merge` |
| Owner | kbajpai |
| Updated | 2026-12-09 |

## Where this stands

Initialized: branch `feat/294-run-live-checks-post-merge` cut off `origin/main` at `7e94a82b6d38c81766338967be84df17273f55de` and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-09 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/294 — Run the live checks and post-merge steps the dossiers leave to the engineer |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/294-run-live-checks-post-merge` off `main` at `7e94a82` |
| Board | Ready → In progress |

**Problem.** Five merged issues (#194/#201, #267, #268, #271, plus the footprint misses in #199/#272) each ended with a step "on the engineer's host" that no issue tracks. Docs therefore claim behaviour that is unverified, and the server-side ruleset backstop from #201 is not switched on. The issue is one checklist of those live checks, to run on real hosts with each result (or the defect found, filed as its own issue) recorded on #294, plus a one-time decision on whether `/codeo:plan` gets a check for tests and docs a change must touch, or the footprint misses are accepted.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each checkbox above is ticked with the command output or a link to the defect issue it produced.
- [ ] The macOS and WSL2 statements in the docs match what was observed.
- [ ] The footprint decision is recorded.

**Out of scope.** Fixing anything found; each defect is its own issue.

**Open at intake.** The four live checks need real hosts (Linux, a Mac, WSL2) that only the engineer has, so `/codeo:plan` must separate what can be done in a container from what cannot. The footprint question is either a `/codeo:plan` change or an accepted status quo; the issue leaves it to be decided. Release #286 benefits from this running first.

## Log

- 2026-12-09 — initialized: branch feat/294-run-live-checks-post-merge off main at 7e94a82 · cost: codeo 1.1.0 · 0m · sonnet-5-5 16k in + 279k cached / 870 out

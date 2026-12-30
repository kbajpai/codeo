# Issue #711 — issue

| | |
|---|---|
| Draft | `new-spark-worker-test-failures.kbajpai` |
| Updated | 2026-12-28 |

## Where this stands

Filed as #711. No question is open.

## Questions

### Q1 — What do the spark environment and the full failure messages show?

Needed for the reproduction and observed-versus-expected: tool versions, the full `FAIL` blocks, where `clock` stops, and whether `gate-suites.test.sh` hangs when run alone.

**Answer:** Output pasted 2026-12-28; recorded in the draft below.

## Notes

- Gate run for PR #710 on spark (linux/arm64), suite `tests`, runner host: five files failed, `gate-suites.test.sh` never finished (178/179); interrupted by the engineer.
- Run alone on spark at `release/v1.13.2`: `intake-lease`, `gnu-free-intake-lease`, `wiki`, `agy-boundary` exit 1; `clock` exit 5 with no `FAIL` line.
- In the x86_64 home container: `intake-lease` (on `efac254`), `gnu-free-intake-lease`, `wiki`, `agy-boundary`, `clock` and `gate-suites` pass.
- PR #709's Linux suites passed on ubuntu.lan.
- Here, GNU tools first on PATH: `wiki` fails under en_US.UTF-8 as on spark; `intake-lease` passes; `agy-boundary` passes under en_US.UTF-8.
- Engineer removed `~/r710` and the bundle and log afterwards.

## Draft

**Title:** fix: tests fail on the Ubuntu 24.04 arm64 pool worker (clock token table, interrupted lease, file order)
**Labels:** bug, priority: high

### Description

`tests/run.sh` does not pass on `spark`, a Linux pool worker (Ubuntu 24.04.5, aarch64), so `codeo gate` fails any pull request whose `tests` suite runs there. It was seen on the v1.13.2 release PR (#710), whose changes are version and release files.

Each file run on its own on `spark`, at `e491631`:

| Test file | Result |
|---|---|
| `clock` | exit 5. `clock.sh table` with `stepTokens` on prints the time table, then `jq: error (at <stdin>:1): array ([{"model":"...) and string ("true\t-\t3...) cannot be added`, with no token table. |
| `intake-lease` (and `gnu-free-intake-lease`, which runs it) | `interrupted_take_removes_the_lease`: after TERM, and after INT, during `activate`, `.codeo/intake/leases/dev.md` is still there. |
| `wiki` | `stage_copies_the_wiki_clone_pages`, `clone-untouched`: the same files listed in another order. |
| `agy-boundary` | `stage_copied_without_following_links`, `names`: the same files listed in another order. |
| `gate-suites` | passes alone. |

In the full gate run, 178 of 179 files finished and `gate-suites.test.sh` had not finished about 8 minutes after the others, when the run was interrupted.

| | `spark` (fails) | home container (passes) |
|---|---|---|
| Architecture | aarch64 | x86_64 |
| OS | Ubuntu 24.04.5 | Ubuntu 26.04.1 |
| bash | 5.2.21 | 5.3.9 |
| jq | 1.7 | 1.8.1 |
| coreutils | GNU 9.4 | uutils 0.10.0 |
| locale | en_US.utf8 | en_US.UTF-8 |

The `wiki` failure also happens in the home container when its GNU tools are put first on `PATH` with `LC_ALL=en_US.UTF-8`. The other failures were not reproduced there.

### Motivation / Context

- `gate.linuxHost: pool` can pick `spark` for any gate run. Choosing another worker with `CODEO_GATE_LINUX_HOST` avoids it for one run.
- The `clock` and `intake-lease` failures are in codeo's own scripts' behaviour, so users with a similar system may be affected, not only its tests.
- Open: which difference causes each failure. Ordering by locale explains `wiki` and probably `agy-boundary`; jq 1.7 and bash 5.2 are suspects for the other two, not shown.
- Open: why `gate-suites.test.sh` does not finish in the full run.

### Key Requirements

- codeo and its tests work on Ubuntu 24.04's bash, jq and GNU coreutils, on aarch64.
- They keep working on the dev container's newer tools.
- No affected case is skipped or weakened to pass.

### Acceptance Criteria

- [ ] On Ubuntu 24.04 aarch64, `clock.sh table` with `stepTokens` on exits 0 and prints the token table.
- [ ] There, interrupting an intake lease take with INT or TERM leaves no lease file.
- [ ] There, `clock`, `intake-lease`, `gnu-free-intake-lease`, `wiki` and `agy-boundary` pass.
- [ ] A gate run whose Linux suites run on `spark` passes `tests`, with every test file finishing.
- [ ] `tests/run.sh` still passes in the home container.

### Out of Scope

- The container runner's failures: #708.
- Changing which worker the pool picks.
- With GNU tools and `LC_ALL=C` in the home container, `agy-boundary` and `wiki` also fail where an em dash is expected. `spark` uses a UTF-8 locale, so it did not show this.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- PR #710; PR #709's Linux suites passed on `ubuntu.lan`.
- `scripts/clock.sh`, `scripts/intake.sh`, `tests/intake-lease.test.sh`, `tests/wiki.test.sh`, `tests/agy-boundary.test.sh`
- Related: #681 (earlier remote-worker test failures), #708

## Outcome

Filed #711 with `bug` and `priority: high`, approved by the engineer.

## Log

- 2026-12-28 — filed #711 · cost: unavailable

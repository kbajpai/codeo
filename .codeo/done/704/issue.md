# Issue #704 — issue

| | |
|---|---|
| Draft | `new-gate-container-self-contained-checkout.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Filed as https://github.com/kbajpai/codeo/issues/704. No question is open.

## Questions

### Q1 — Where does the fix for the local container runner's missing git repository go?

Asked and answered in #701's plan dossier (Q1), copied here.

**Answer:**
Agree — file the local scripts/gate.sh container-runner worktree mount fix as its own issue (matching how scripts/gate-linux.sh creates a self-contained clone from a bundle instead of a linked worktree) and sequence #701 after its release.

### Q2 — Do the gatekeepers run as the container user's UID?

Asked and answered in #701's plan dossier (Q3), copied here.

**Answer:**
On spark.lan, linux and ubuntu.lan the user is UID 1000 and Docker works. (So a UID mismatch is listed as out of scope.)

## Notes

- Phase 1 (2026-12-27, main at 88e55c49), linked worktree with its gitdir absent: shellcheck exit 2, containers exit 1. Self-contained control: both exit 0. tests/run.sh was not rerun; its result is from #701's plan dossier.
- No duplicate issue found.
- Not verified: a real docker run with --network=none and dropped capabilities.

## Draft

**Title:** fix(gate): give local container suites a self-contained git checkout, built as scripts/gate-linux.sh does
**Type:** none (the repository has no Issue Types)
**Labels:** bug, priority: blocker (work already in flight, #701, cannot continue until this is fixed)

### Description

When `codeo gate` runs a `"runner": "container"` suite on the gatekeeper itself, the suite gets a checkout in which `git` does not work. Any suite that calls `git` fails, whatever the pull request contains.

`gate_run_container_suite` (`scripts/gate.sh`) creates the suite's tree with `git worktree add` and mounts only that directory in the container. In a linked worktree `.git` is a file that names a directory inside the gatekeeper's own repository, and that directory is not mounted.

The remote Linux worker does not have this defect: `scripts/gate-linux.sh` gives each container suite its own complete repository.

**Steps to reproduce** (without Docker):

1. Clone this repository and add a linked worktree of `HEAD`.
2. Move the clone away, so the worktree's `gitdir:` path no longer exists, as inside the container.
3. In the worktree, run the suite commands.

| Command | Observed | Expected (same commit, self-contained checkout) |
|---|---|---|
| `bash tools/shellcheck.sh` | exit 2 | exit 0 |
| `bash scripts/containers.sh --check` | exit 1, `codeo: not inside a git repository` | exit 0 |
| `bash tests/run.sh` | exit 1, several files fail on `fatal: not a git repository` | exit 0 |

The first two rows were reproduced on `main` at `88e55c49`. The third comes from the plan dossier of #701.

### Motivation / Context

- #701 moves this repository's three Linux suites to the container runner, so pull request code no longer runs as the user who can read the GitHub App key. It is blocked: with the installed gate, all three suites would fail locally. It needs a release that contains this fix, installed on the gatekeepers.
- Any project with a container suite that uses `git` has the same failure.
- The existing container-runner tests use suites that never call `git`, so they do not catch it.

### Key Requirements

- A local container suite runs in a self-contained git repository: it needs no path outside its own mounted directory.
- That repository has the same shape as the one `scripts/gate-linux.sh` builds: the trial merge checked out detached, `origin/<base branch>` at the base commit the gate validated against, and `origin/HEAD` pointing to it.
- Each suite keeps its own checkout, so suites cannot change each other's files or the gatekeeper's repository.
- The container's isolation is unchanged: no additional host path is mounted, and the dropped capabilities, `no-new-privileges`, limits and network rules stay as they are.
- A checkout that cannot be prepared is an infrastructure failure, not a failure of the pull request.

### Acceptance Criteria

- [ ] In a local container suite, `git status` and `git ls-files` succeed, and `HEAD` is the trial merge commit.
- [ ] In the same suite, `origin/<base branch>` and `origin/HEAD` resolve to the base commit of the run, including when the base branch is not `main`.
- [ ] The suite's `.git` does not refer to any path outside the mounted directory.
- [ ] A commit or ref a suite creates in its checkout does not appear in the gatekeeper's repository.
- [ ] When the checkout cannot be prepared, the gate exits 4, keeps the queue label and names the suite.
- [ ] After a pass, a failure and an interrupted run, no suite checkout or `refs/codeo-gate/*` ref is left behind.
- [ ] A test fails on today's `scripts/gate.sh` because `git` does not work in the mounted checkout, and passes with the fix.
- [ ] With the gate's `docker run` flags, `tools/shellcheck.sh`, `scripts/containers.sh --check` and `tests/run.sh` pass in a checkout prepared by the gate.
- [ ] `docs/gate.md` describes the checkout a local container suite gets.

### Out of Scope

- Changing `runner` for this repository's suites: that is #701, after the release.
- Local `"runner": "host"` suites and the Mac worker.
- Gatekeepers whose user ID differs from the container user's (1000).
- `scripts/gate-linux.sh`'s behavior.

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

- `scripts/gate.sh`: `gate_run_container_suite`, `gate_container_teardown`
- `scripts/gate-linux.sh`: `unpack_ref` and the container runner's checkout
- `tests/gate-suites.test.sh`: `t_container_runner_builds_runs_compose_and_cleans_up`
- Surfaced in #701's plan: `.codeo/701/plan.md`, Q1 and `## Notes`, on branch `chore/701-chore-gate-run-linux-suites`
- Related: #616, #681, #701

## Outcome

Filed #704 (https://github.com/kbajpai/codeo/issues/704) with `bug` and `priority: blocker`, approved by the engineer.

## Log

- 2026-12-27 — draft prepared for the review gate · cost: codeo 1.13.1 · 2m · opus-5-6 156k in + 479k cached / 6k out
- 2026-12-27 — filed #704 · cost: codeo 1.13.1 · 8m · opus-5-6 160k in + 655k cached / 9k out · sonnet-5-6 54k in + 128k cached / 1k out

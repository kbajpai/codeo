# Issue #704 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/704 |
| Branch | `fix/704-fix-gate-give-local-container` |
| Owner | kbajpai |
| Updated | 2026-12-27 |

## Where this stands

Branch `fix/704-fix-gate-give-local-container` cut off `main` at `88e55c492f7dfc0461bd8212786ac07bbc4f31ae`. Nothing is open. Next step: `/codeo:plan`, in the issue's container.

## Questions

None.

## Notes

- 2026-12-27 — approved in advance by the command that started this run
- #701 (in flight, in plan) lists `docs/gate.md` among its files, which this issue's acceptance criteria also touch. #701 waits on this fix.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/704 — fix(gate): give local container suites a self-contained git checkout, built as scripts/gate-linux.sh does |
| State | open · labels `bug`, `priority: blocker` |
| Branch | `fix/704-fix-gate-give-local-container` off `main` at `88e55c492f7dfc0461bd8212786ac07bbc4f31ae` |
| Board | Ready → In progress |

**Problem.** A local `"runner": "container"` suite gets a linked worktree whose `.git` points into the gatekeeper's repository, which is not mounted.
So `git` fails inside the container, and any suite that calls it fails whatever the pull request contains.
`scripts/gate-linux.sh` already gives each container suite a complete repository; `scripts/gate.sh` should do the same.
This blocks #701.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] In a local container suite, `git status` and `git ls-files` succeed, and `HEAD` is the trial merge commit.
- [ ] In the same suite, `origin/<base branch>` and `origin/HEAD` resolve to the base commit of the run, including when the base branch is not `main`.
- [ ] The suite's `.git` does not refer to any path outside the mounted directory.
- [ ] A commit or ref a suite creates in its checkout does not appear in the gatekeeper's repository.
- [ ] When the checkout cannot be prepared, the gate exits 4, keeps the queue label and names the suite.
- [ ] After a pass, a failure and an interrupted run, no suite checkout or `refs/codeo-gate/*` ref is left behind.
- [ ] A test fails on today's `scripts/gate.sh` because `git` does not work in the mounted checkout, and passes with the fix.
- [ ] With the gate's `docker run` flags, `tools/shellcheck.sh`, `scripts/containers.sh --check` and `tests/run.sh` pass in a checkout prepared by the gate.
- [ ] `docs/gate.md` describes the checkout a local container suite gets.

**Out of scope.** Changing `runner` for this repository's suites (#701, after the release); local `"runner": "host"` suites and the Mac worker; gatekeepers whose user ID differs from the container user's (1000); `scripts/gate-linux.sh`'s behavior.

**Open at intake.** No question was left open. The issue's dossier notes that a real `docker run` with `--network=none` and dropped capabilities was not verified.

## Log

- 2026-12-27 — initialized: branch fix/704-fix-gate-give-local-container off main at 88e55c49 · cost: codeo 1.13.1 · 1m · sonnet-5-6 63k in + 507k cached / 4k out · time: model 0m11s · tools 0m00s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m20s · on unrecorded

# Issue #220 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Owner | kbajpai |
| Updated | 2026-11-28 |

## Where this stands

Branch `fix/220-make-shell-tests-deterministic-under` cut off `main` at `ca8683f9c24fba677f5f05ecdc2979f5fcf893f1`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 — Make the shell tests deterministic under CI load: pipefail SIGPIPE races, the live-signal race and the sandbox test's global gitignore |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/220-make-shell-tests-deterministic-under` off `main` at `ca8683f` |
| Board | Ready → In progress |

**Problem.** The required check `tests` failed four times on #214 and twice on `main` at `00de557` for reasons the release did not touch: `producer | grep -q` assertions die of SIGPIPE under `set -o pipefail`, `tests/live.test.sh`'s simultaneous-beats test is racy, and `tests/sandbox.test.sh` depends on the machine's global gitignore. Each red run costs a rerun and can hide a real failure.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tests/run.sh` passes 20 times in a row under parallel load, and the `tests` check no longer needs a rerun for these causes.
- [ ] No test pipes a producer into `grep -q` under `pipefail` without capturing the output first.
- [ ] `tests/sandbox.test.sh` passes with a global excludes file that lists `.sbx`.
- [ ] The `live.test.sh` race has a recorded cause and a fix or a stated bound.

**Out of scope.** Changing the scripts under test, and the CI configuration.

**Open at intake.** None.

## Log

- 2026-11-28 — initialized: branch fix/220-make-shell-tests-deterministic-under off main at ca8683f9c24fba677f5f05ecdc2979f5fcf893f1 · cost: unavailable

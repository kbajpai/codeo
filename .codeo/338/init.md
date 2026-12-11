# Issue #338 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/338 |
| Branch | `fix/338-tests-home-launch-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Branch `fix/338-tests-home-launch-test-sh` cut off `main` at `b575258f2d26c7b917a772490edf713eea5436e9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-11 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/338 — tests/home-launch.test.sh fails in the full suite in the dev container |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/338-tests-home-launch-test-sh` off `main` at `b575258` |
| Board | Ready → In progress |

**Problem.** `bash tests/run.sh` exits 1 in the dev container on an unchanged tree: `home-launch.test.sh` fails `t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind`, and `home-guard.test.sh` failed once. `bash tests/home-launch.test.sh` alone passes (three runs). The container shows seven `sleep infinity` processes from other containers, which the test may be counting (not confirmed).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash tests/run.sh` exits 0 in the dev container with other containers running.

**Out of scope.** Other tests.

**Open at intake.** None. Found by #294 (`.codeo/294/implement.md`, Task 8); same failure with and without the #294 doc edits.

## Log

- 2026-12-11 — initialized: branch fix/338-tests-home-launch-test-sh off main at b575258f2d26c7b917a772490edf713eea5436e9 · cost: codeo 1.1.1 · 0m · sonnet-5-5 20k in + 327k cached / 2k out · time:  · time: model 0m11s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m17s · on linux-x86_64

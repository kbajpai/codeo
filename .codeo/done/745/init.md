# Issue #745 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 |
| Branch | `feat/745-feat-update-update-pool-workers` |
| Owner | kbajpai |
| Updated | 2026-12-30 |

## Where this stands

Branch `feat/745-feat-update-update-pool-workers` off `main` at `f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f`.
Ready for `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-30 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/745 — feat(update): update pool workers from the controller, or one host with --host |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/745-feat-update-update-pool-workers` off `main` at `f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f` |
| Board | Ready → In progress |

**Problem.** `codeo update` updates only the machine it runs on. A pool controller already reads each
worker's version and tells the engineer to run `codeo update` on each by hand, so workers left behind
cause version skew. The controller should update the workers too, and `--host <name>` should update
one machine.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a controller with two reachable workers on an older release, one `codeo update` leaves all three on the same release.
- [ ] `codeo update --version <tag>` on a controller puts every machine on `<tag>`, including a worker that was on a newer release.
- [ ] `codeo update --host <worker>` updates only that worker, to the controller's current version; the controller and other workers are unchanged.
- [ ] `codeo update --host local` updates only the current machine.
- [ ] With one worker unreachable, the others are updated, the unreachable one is named, and the exit status is non-zero.
- [ ] `codeo update --check` writes nothing on any machine and exits `100` when any targeted machine would change, `0` when none would.
- [ ] `--host <unknown>` anywhere, and `--host <worker>` on a worker or unconfigured machine, exit non-zero with an error naming the problem, and change nothing.
- [ ] The help text, `.devcontainer/codeo.1`, the completions, `docs/updating.md` and the tests cover the new behaviour.

**Out of scope.** Running `codeo home --rebuild` on any machine; installing codeo on a machine that
does not have it, or enrolling hosts in the pool; updating several named hosts in one `--host` option.

**Open at intake.** None stated in the issue.

## Log

- 2026-12-30 — initialized: branch feat/745-feat-update-update-pool-workers off main at f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f · cost: codeo 1.14.1 · 1m · sonnet-5-6 72k in + 666k cached / 5k out · time: model 0m43s · tools 0m01s · network 0m03s · engineer 0m00s · idle 0m00s · wall 0m47s · on unrecorded

# Issue #759 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 |
| Branch | `chore/759-test-update-run-record-pool` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

Branch `chore/759-test-update-run-record-pool` off `main` at `200400be4617401428f6319d7b6cd62f9976e31b`.
Ready for `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-31 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/759 — test(update): run and record the pool update on real workers and macOS |
| State | open · labels `priority: medium`, `chore` |
| Branch | `chore/759-test-update-run-record-pool` off `main` at `200400be4617401428f6319d7b6cd62f9976e31b` |
| Board | Ready → In progress |

**Problem.** Updating pool workers from the controller (#745, shipped in v1.15.0) has only been
tested with `ssh` stubbed. It changes other machines, and has not been run and recorded against a
real worker or under macOS Bash 3.2, where the time limit may fall back to the Bash watchdog. The
run is to be on the real pool, with a macOS worker included, and from a macOS controller.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo update --check` and `codeo update` across the pool are recorded on this issue with their output.
- [ ] `codeo update --host <worker>` is recorded on this issue.
- [ ] A run from a macOS controller under `/bin/bash` 3.2 is recorded, or the reason it does not apply.
- [ ] Each failure found has its own issue.

**Out of scope.** The pool rotation and VS Code checks in #339.

**Open at intake.** Nothing was listed as unresolved.

## Log

- 2026-12-31 — initialized: branch chore/759-test-update-run-record-pool off main at 200400be4617401428f6319d7b6cd62f9976e31b · cost: codeo 1.15.0 · 1m · sonnet-5-6 82k in + 997k cached / 8k out · time: model 0m49s · tools 0m01s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m59s · on unrecorded

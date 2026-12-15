# Issue #420 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/420 |
| Branch | `fix/420-fix-flaky-8-second-timing` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Branch `fix/420-fix-flaky-8-second-timing` cut off `main` at `e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-15 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/420 — Fix flaky 8-second timing assertion in tests/wiki-fingerprint.test.sh under load |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/420-fix-flaky-8-second-timing` off `main` at `e10ce4b` |
| Board | Ready → In progress |

**Problem.** `fingerprint_bounds_the_walk_of_ignored_ignore_files` in `tests/wiki-fingerprint.test.sh` (lines 519–551) asserts that `wiki.sh fingerprint` finishes in 8 wall-clock seconds or less (line 537) on a synthetic repo with thousands of ignored files. Under parallel whole-suite load it fails with `fast: want [yes] got [no]` while passing solo; during #387 three consecutive whole-suite runs failed on it. The test's real goal is proving the walk of ignored files is bounded, not racing other CPU-heavy tests, so the load-sensitive bound causes false red runs and QC noise.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `fingerprint_bounds_the_walk_of_ignored_ignore_files` still verifies that `wiki.sh fingerprint` bounds its walk (either via a deterministic behavioral/call-count check or a load-resilient bound justified in `/codeo:plan`) and still fails if `wiki.sh` regresses to hashing every ignored file's contents.
- [ ] All existing functional assertions in `fingerprint_bounds_the_walk_of_ignored_ignore_files` (`fingerprint-exit`, `content-exit`, `named-exit`, `ignorefile-exit`) remain covered and passing.
- [ ] Repeated runs under heavy parallel load (`bash tests/run.sh` / concurrent stress runs) pass with zero `fast: want [yes] got [no]` flakes.
- [ ] `bash tests/run.sh` passes cleanly.

**Out of scope.** Changing what `wiki.sh fingerprint` detects or ignores. Speeding up other slow test files (tracked separately).

**Open at intake.** None stated by the issue. `/codeo:plan` chooses between a deterministic call-count check and a load-resilient bound, and justifies it.

## Log

- 2026-12-15 — initialized: branch fix/420-fix-flaky-8-second-timing off main at e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad · cost: codeo 1.1.1 · 0m · sonnet-5-5 22k in + 411k cached / 861 out · time: model 0m05s · tools 0m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m14s · on linux-x86_64

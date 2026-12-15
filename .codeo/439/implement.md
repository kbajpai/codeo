# Issue #439 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 |
| Branch | `fix/439-fix-image-verify-test-sh` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 is done: all seven tasks of `docs/plans/2026-12-15-pipefail-awk-sigpipe-439.md` are committed. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-15 — No shared environment is configured, so no lease was taken or deployed. The plan's `skill:cleanup` lease (taken by `/codeo:plan`) is still held until QC's clear verdict.
- 2026-12-15 — Full `bash tests/run.sh` exited 1 on one case only: `tests/wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`), the timing flake #420 names, out of scope for this issue. The file is unchanged on this branch and `bash tests/run.sh wiki-fingerprint` passes on its own.

## Outcome

Built the plan's seven tasks. Commits: `0db685b` guard (Task 2), `de0d41c` `agy_comment` and the `fpr` statement in `tests/image-verify.test.sh` (Task 3), `c88d28a` `tests/pins.test.sh` (Task 4), `0b497de` `tests/cleanup-skill.test.sh` (Task 5), `3ff3bd9` `CONTRIBUTING.md`, `changelog.d/439.md` and two wording fixes in `tests/pipefail-safe.test.sh` (Task 6), `45dc7d3` one clause in the guard's `Limits:` comments. Tasks 1 (baseline) and 7 (verification) write no code.

**What changed.** `agy_comment` is one `awk` over the file, with no pipe and no `tac`. `hits.awk` flags a pipeline ending in an `awk` with `exit` outside `END` or a `sed` with a `q` command (`only=quiet` is now `only=hard`); `tests/pipefail-safe.test.sh` uses it over every test file, and the three `producer | awk … exit` statements in `tests/image-verify.test.sh:168`, `tests/pins.test.sh:508` and `tests/cleanup-skill.test.sh:140-141` no longer close a pipe early.

**Documentation changed:** `CONTRIBUTING.md`'s pipefail paragraph; the `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh`. No other page moves.

**Build result:** the `shell` suite's `build` is `true`; it exits 0.

**Proofs run by this skill** (QC re-grades them): `agy_comment` output for the three Dockerfiles is byte-identical to the pre-change baseline; `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`; 200 runs of `tests/image-verify.test.sh`, 16 at a time, gave 0 failures (the unfixed file also passes on this machine, so the structural proof is the guard).

**Deviations from the plan:** (1) Task 6 carried two wording fixes in `tests/pipefail-safe.test.sh` (the scan's failure message and the `pipefail_hits` comment) that Task 2's review parked as minors; the file is in the plan's File Structure. (2) A final commit `45dc7d3` adds "an awk or sed program that spans several lines is not read" to the three `Limits:` comments, from the whole-branch review's minor 1. (3) Task 1 and Task 7 were run by the controller, and Tasks 4-5 were one batched dispatch.

**Deferred minors (whole-branch review, not fixed):** `| { awk … }`, `| (awk …)`, `| env awk` and `| command awk` consumers are not seen (the `Limits:` text covers `command grep` and `sudo grep` only); the "4 kB" in `CONTRIBUTING.md` is the atomic-write size, the kernel pipe buffer is larger, so the sentence errs on the safe side; one sentence in `CONTRIBUTING.md` reads awkwardly and does not say that `exit` inside `END` is exempt. BSD awk and gawk were not run here (only mawk is installed); the `macos` CI job runs `hits.awk` on BSD awk.

## Log

- 2026-12-15 — implemented: seven tasks, build exit 0 · cost: codeo 1.1.1 · 31m · sonnet-5-5 392k in + 9.7M cached / 48k out · time: model 24m25s · tools 6m26s · network 0m00s · engineer 0m00s · idle 0m00s · wall 30m51s · on linux-x86_64

# Issue #572 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Round 2: the `mac` gate failure is fixed. Next is `/codeo:qc`.

## Questions

### Q1 — Proceed alongside #571 and #568?

**Why it matters:** `overlap.sh` reports #571 (`fix/571-timing-sensitive-codeo-go-tests`, kbajpai) as
`glob:tests/codeo-command-go-done-serve.test.sh` and `glob:changelog.d/571.md`, and #568
(`feat/568-wire-single-engine-host-modes`, kbajpai) as `docs/plans/2026-12-23-mac-check-codeo-command-suites-572.md`.
Waiting or re-scoping would hold or shrink this change.
**Options:** proceed and coordinate · sequence after them · re-scope.

**Answer:**
(chosen at the question prompt, 2026-12-23)
Proceed and coordinate.

## Notes

## Outcome

**Built.** `tests/mac-check.sh` selects `^codeo-command` and names a missing `flock`. The
`codeo-command` harness takes its tools from the host and uses a physical scratch path; `stat`,
`find -printf`, `sed -i`, `timeout` and `script` calls work in GNU and BSD forms; the portability
scan in `tests/gnu-free.test.sh` covers the seven suites. No product file changed.

**Documentation.** `docs/gate.md`, `CONTRIBUTING.md`, `changelog.d/572.md`.

**Build.** Suite `shell`, build command `true`: exit 0.

**Not verified.** Nothing has run on a Mac: the BSD `stat` and `script` branches are unexercised.
Task 10 is the engineer's.

**Deviations from the plan.**
- Task 4: the `perl` fallback links `perl` into the case's `bin/`, whose `PATH` has none.
- Added after review: the harness stops when `mktemp` fails; the `codeo-root.sh` case uses the
  host's bash and `jq`; `mac-check.sh` checks for `flock`; `CONTRIBUTING.md` says its timings
  predate these suites.
- Task 11 (whole suite) was not run here; full suites belong to `/codeo:qc`.

**To watch.** `bash tests/mac-check.sh` took 917 s on Linux with 8 workers, over the 900 s bar in
`CONTRIBUTING.md` for the `macos` job. The Mac time is unknown until Task 10.

### Round 2 — SIGINT under the merge gate

2026-12-23
(send-back from close.md round 2)

**Finding checked.** It holds: `codeo-command-rm` and `codeo-command-update-2` fail the same way on
Linux under `trap "" INT`.

**Built.** `tests/mac-check.sh` starts the suites through `perl`, which puts `SIGINT` and `SIGQUIT`
back to their defaults; a failed exec fails the check. `tests/ci-workflow.test.sh` gained
`mac_check_suites_get_default_int_and_quit`, which failed before the change (commit `f1bd0e0`).
No documentation page changed: what the check covers and needs is as described.

**Base branch.** `sync-main.sh` merged `origin/main`, one commit (`f189f3c`), no conflict. It brought
in #570, including `.devcontainer/codeo-container.sh`, which the `bash -n` loop checks.

**Build.** Suite `shell`, build command `true`: exit 0.

**Task checks.** `bash tools/shellcheck.sh` exit 0; `bash -c 'trap "" INT QUIT; exec bash
tests/mac-check.sh'` on Linux ended `mac-check: suites ok (895s)`. Task review: approved, three minor
points on the new case (the failing-stub half checks only the exit status; it does not check that
`CODEO_TEST_TIMES` arrives; no trap removes its temp directory).

**Not verified.** Not run on macOS or under bash 3.2.

## Log
- 2026-12-23 — implemented Tasks 1-9 · cost: codeo 1.7.0 · 94m · sonnet-5-6 996k in + 18.1M cached / 115k out · time: model 79m23s · tools 0m23s · network 0m05s · engineer 14m11s · idle 0m00s · wall 94m02s · on linux-x86_64
- 2026-12-23 — round 2: mac-check restores SIGINT for the merge gate · cost: codeo 1.7.0 · 19m · sonnet-5-6 120k in + 3.3M cached / 16k out · time: model 18m54s · tools 0m12s · network 0m01s · engineer 0m00s · idle 0m00s · wall 19m07s · on linux-x86_64

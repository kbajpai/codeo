# Issue #572 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Round 1. Plan Tasks 1-9 are done and pushed. Task 10 (the Mac run, `bash tests/mac-check.sh` on the
engineer's host) has not run yet.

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

## Log
- 2026-12-23 — implemented Tasks 1-9 · cost: codeo 1.7.0 · 94m · sonnet-5-6 996k in + 18.1M cached / 115k out · time: model 79m23s · tools 0m23s · network 0m05s · engineer 14m11s · idle 0m00s · wall 94m02s · on linux-x86_64

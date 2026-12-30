# Issue #733 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/733 |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Updated | 2026-12-30 |

## Where this stands

Round 2: QC's F1, F3 and F4 are fixed. Next: `/codeo:qc`.

## Questions

### Q1 — How should this run treat the `glob:changelog.d/734.md` overlap with #734?

**Why it matters:** #734 (branch `fix/734-fix-doctor-plugin-allow-lookup`, assignee kbajpai, step
`init (working)`) lists `changelog.d/734.md`, which our footprint's `changelog.d/**` covers.
Waiting would hold this fix; re-scoping would change the plan.
**Options:** proceed and coordinate · sequence after #734 · re-scope.
**Suggested:** proceed and coordinate. This issue adds only `changelog.d/733.md`, a different file,
so the two branches cannot conflict there, and #734 lists no other file of ours.

**Answer:**
Proceed

## Notes

- Out of scope, to be filed with `/codeo:issue` (it cannot run in this container): the same
  unguarded `read -t <tick> <> <(:)` form is at `scripts/gate.sh:453` and `:713`,
  `scripts/release.sh:185` and `:262`, and `install.sh:488`. Where reopening `<(:)` is refused it
  may busy-loop; only the line matches were checked, not the code around them.

## Outcome

**Built.** `ui_spin_stop` stops the spinner with `SIGKILL`: it freezes it with `SIGSTOP`, kills its
children, kills it and waits. On Bash 4 and later the tick is `read -t`. New cases in
`tests/ui.test.sh`; fragment `changelog.d/733.md`. Commits `ac18516f`..`51181e77`.

**Documentation.** No page under `docs/` changed, as the plan says.

**Build.** Each suite's `build` command is `true`; all four exited 0. The implementer of the last
fix reports `bash tests/run.sh` and shellcheck passing; `/codeo:qc` grades that itself.

**Deviations from the plan**, all from review:
- The tick counts `read` as done only on a timeout (status above 128) and otherwise sleeps.
  Reopening `<(:)` can be refused on macOS/BSD, which would have spun the loop.
- stderr is redirected before `<>`, so a refused open prints nothing.
- `SIGSTOP` before the children are killed, so the spinner cannot print a `Killed` notice.

**Not run.** Real Bash 3.2 and macOS/BSD; the `sleep` path was forced by overriding `read`. The
`mac` suite includes `ui.test`.

**Deferred minor.** The refused-open test breaks if `TMPDIR` holds spaces or shell metacharacters.

**Overlaps.** #734: proceed and coordinate (Q1). A check after the build also named #735, through
its `changelog.d/**` glob; it adds only `changelog.d/735.md` and has recorded that it proceeds
beside #733.

### Round 2 — 2026-12-30
(send-back from qc.md round 1)

**Built** (`db12e3fe`).
- F1: the survivor check now runs inside the test driver, right after `ui_spin_stop`. The
  implementer and a reviewer each report that it fails with the child kill removed.
- F3: the `ui_spin_stop` comment names both cases that have a `sleep` child.
- F4: a bounded poll for the sleep child, a guarded read of `driver.pid`, and a skip of the child
  checks without `pgrep`.

**Not changed.** F2 (without `pgrep` one `sleep` may outlive the stop by a tick): the plan accepts it.

**Documentation.** No page changes.

**Build.** Each suite's `build` command is `true`; exit codes: containers=0 shellcheck=0 tests=0 mac=0.

**Not run.** Real Bash 3.2, macOS/BSD, and the no-`pgrep` path on a system without it.

## Log

- 2026-12-30 — Q1 raised · cost: codeo 1.14.0 · 0m · sonnet-5-6 19k in + 628k cached / 3k out · time: model 0m07s · tools 0m03s · network 0m14s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
- 2026-12-30 — built both plan tasks · cost: codeo 1.14.0 · 30m · sonnet-5-6 451k in + 11.1M cached / 59k out · time: model 29m35s · tools 0m09s · network 0m14s · engineer 0m10s · idle 0m00s · wall 30m08s · on linux-x86_64
- 2026-12-30 — round 2: fixed qc F1, F3, F4 · cost: codeo 1.14.0 · 5m · sonnet-5-6 133k in + 2.6M cached / 14k out · time: model 5m10s · tools 0m03s · network 0m03s · engineer 0m00s · idle 0m00s · wall 5m16s · on linux-x86_64

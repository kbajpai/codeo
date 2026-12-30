# Issue #733 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/733 |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Updated | 2026-12-30 |

## Where this stands

Round 3 (gate failure): no code change. Next: `/codeo:qc`.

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

### Q2 — The `mac` gate failure is not caused by this change. How should #733 go on?

**Why it matters:** `close.md` round 2 sends back a `mac` failure in `release-runner.test.sh`, case
`resumes_open_release_pr_and_ignores_fork_or_wrong_base`. What was checked:

- The test's `run_runner` sets `CODEO_PROGRESS=0`, so `ui_spin_start` returns before it starts a
  spinner, and the changed block in `ui_spin_stop` runs only when a spinner exists. The assertion
  reads stdout; the spinner writes stderr.
- The case passed five times out of five here (Linux), with `rc=0 failures=0`.
- The assertion rejects a bare `901` anywhere in the output. The output holds the base and head
  commits (12 hex), the tree (40), the `install.sh` checksum (64) and the published commit (40).
  Base, head and published commit changed on every run; the tree and checksum did not, and neither
  holds `901`.
- In the gate log, base and head are visible and hold no `901`, so it was in a redacted value.
  A chance hit in a commit id is about 1 to 2% per run, estimated from the number of positions.

Not run: the case on macOS. The same test is on `main`, so this can fail any branch's gate.
It is outside this plan's footprint, so changing it here needs a new `/codeo:plan` round.

**Options:** no code change: `/codeo:qc`, `/codeo:close`, queue again · fix the assertion on this
branch (through `/codeo:plan`) · hold #733 until the test is fixed under its own issue.
**Suggested:** no code change. A repeat is unlikely, and the test fix belongs in its own issue.

**Answer:**
Go as recommended: no code change.

## Notes

- Out of scope, to be filed with `/codeo:issue` (it cannot run in this container):
  `tests/release-runner.test.sh:786` asserts that `901` appears nowhere in output that carries
  commit ids, so it fails by chance.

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

### Round 3 — 2026-12-30
(send-back from close.md round 2)

**Built.** Nothing: the `mac` gate failure is not caused by this change (Q2, answered "no code
change"). The evidence is under Q2.

**Base.** `sync-main.sh`: the branch already contains `origin/main`. `overlap.sh`: nothing.

**Documentation.** No page changes.

**Build.** Each suite's `build` command is `true`; exit codes: containers=0 shellcheck=0 tests=0 mac=0.

**Not run.** The failing case on macOS.

## Log

- 2026-12-30 — Q1 raised · cost: codeo 1.14.0 · 0m · sonnet-5-6 19k in + 628k cached / 3k out · time: model 0m07s · tools 0m03s · network 0m14s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
- 2026-12-30 — built both plan tasks · cost: codeo 1.14.0 · 30m · sonnet-5-6 451k in + 11.1M cached / 59k out · time: model 29m35s · tools 0m09s · network 0m14s · engineer 0m10s · idle 0m00s · wall 30m08s · on linux-x86_64
- 2026-12-30 — round 2: fixed qc F1, F3, F4 · cost: codeo 1.14.0 · 5m · sonnet-5-6 133k in + 2.6M cached / 14k out · time: model 5m10s · tools 0m03s · network 0m03s · engineer 0m00s · idle 0m00s · wall 5m16s · on linux-x86_64
- 2026-12-30 — round 3 (close.md round 2): Q2 raised, no code change · cost: codeo 1.14.0 · 1m · sonnet-5-6 26k in + 1.5M cached / 6k out · time: model 0m45s · tools 0m36s · network 0m03s · engineer 0m00s · idle 0m00s · wall 1m24s · on linux-x86_64
- 2026-12-30 — round 3: Q2 answered, no code change · cost: codeo 1.14.0 · 3m · sonnet-5-6 28k in + 2M cached / 8k out · time: model 0m57s · tools 0m36s · network 0m17s · engineer 1m09s · idle 0m00s · wall 2m59s · on linux-x86_64

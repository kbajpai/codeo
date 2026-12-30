# Issue #733 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/733 |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Updated | 2026-12-30 |

## Where this stands

Round 3 is clear. Next: `/codeo:close`. The `mac` suite runs at the merge gate.

## Questions

### Q1 — How should this change sit beside #735, which overlaps on `changelog.d/733.md`, `changelog.d/735.md` and `glob:changelog.d/**`?

**Why it matters:** #735 (branch `docs/735-docs-complete-doctor-warning-rows`, assignee kbajpai, step
`implement (working)`) claims `changelog.d/**`, as this issue does. The three lines are one
overlap. Waiting would hold this fix until #735 merges; re-scoping would send it back to
`/codeo:plan`.
**Options:** proceed and coordinate · sequence after #735 · re-scope.
**Suggested:** proceed and coordinate. This branch adds only `changelog.d/733.md` and #735 adds only
`changelog.d/735.md`, so they merge cleanly. #735 already records that it proceeds beside #733.

**Answer:**
proceed

## Notes

- The other spinners with the same `kill` then `wait` pattern, and the unguarded `read -t` ticks,
  are already noted for `/codeo:issue` in `plan.md` and `implement.md`.

## Outcome

### Round 1 — 2026-12-30

Graded base: 8443b60dcc5d6e584153c216af8453a624e1eb38

**Scope.** `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`.
`overlap.sh`: #735, settled by Q1. `overlap.sh --outside`: nothing.
`scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true`.

**Build.** Each suite's `build` command is `true`; all four exited 0.

**Suites.**

| Suite | Command | Result |
|---|---|---|
| containers | `bash scripts/containers.sh --check` | rc=0, every file `ok` |
| shellcheck | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | rc=0, no output |
| tests | `bash tests/run.sh` | rc=0, `all cases passed` |
| mac | `bash tests/mac-check.sh` | **not run**: its runner is `macos` and this is a Linux container. `gate.macMode` is `required`, so the merge gate runs it |

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A test with a spinner that ignores `SIGTERM` shows `ui_spin_stop` returning, and fails on today's `lib/ui.sh` | met | `t_ui_spin_stop_returns_when_term_is_dropped` passes in `tests/run.sh`; against `origin/main`'s `lib/ui.sh` it reports `ui_spin_stop did not return` (read-tick and sleep-tick) |
| After `ui_spin_stop`, the spinner and its `sleep` child are gone | met | a probe inside the pty with the sleep tick forced: both pids `gone` after the stop. The committed test does not guard this (F1) |
| The existing test suites pass | not yet checkable — `mac` not run | the three Linux suites above passed |

**Documentation.** `docs/gate.md:267` and `docs/review-engine.md:346` describe the spinner's look and
cursor restore, which are unchanged. No page describes the stop signal or the tick.
`changelog.d/733.md` matches the code.

**Review** (independent reviewer on `opus`, given the criteria and the diff without `.codeo/` or the
plan). Its verdict was "with fixes"; it found no Critical defect in `lib/ui.sh`.

**Findings.**

- **F1 — blocking — `/codeo:implement`'s.** `tests/ui.test.sh`, the survivor check of
  `t_ui_spin_stop_returns_when_term_is_dropped`: it runs after the driver has exited, by which time a
  leftover `sleep` has gone with the pty. Reproduced in this pass: with the child kill removed from
  `lib/ui.sh` the test passes (`all 1 cases passed`), while a probe inside the pty shows
  `S+ sleep 30` alive after the stop. The check has to run inside the driver, right after
  `ui_spin_stop`, ignoring zombies. Root cause: the check is in the wrong process's lifetime. The
  plan's test block has the same shape, but the plan's stated intent is that a surviving `sleep` is
  seen, so this is a test to correct, not a design to re-plan.
- **F2 — non-blocking — `/codeo:plan`'s.** `lib/ui.sh`, `ui_spin_stop`: without `pgrep`, on the sleep
  tick, one `sleep` outlives the stop by up to one tick. The plan's Review Focus accepts this.
- **F3 — non-blocking — `/codeo:implement`'s.** `lib/ui.sh`, the `ui_spin_stop` comment says the sleep
  tick is Bash 3.2's; it also runs on Bash 4+ when the timed read is refused.
- **F4 — non-blocking — `/codeo:implement`'s.** `tests/ui.test.sh`: fixed 0.5 s waits could miss on a
  starved machine; `p=$(cat "$d/driver.pid")` aborts the file if the driver never started; without
  `pgrep` the failure message misleads. None seen in the reviewer's 120 runs.

**Not run.** Real Bash 3.2, macOS/BSD and a real Bash 5.2 signal loss.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-30

Graded base: b8e72b6588da46b2101644fb3980f8c63d542873

Behind: merged 1 commit(s) from origin/main before grading

The merge (`8d67afab`, #735's documentation) arrived while this round was being written, so the
three Linux suites were run again on the merged tree, concurrently: `containers rc=0` (22 `ok`
lines), `shellcheck rc=0`, `tests rc=0` with `all cases passed`. `lib/`, `tests/` and
`changelog.d/733.md` are identical to the reviewed head `06fe40eb`. It touched `CONTRIBUTING.md`,
`docs/skills.md` and `docs/troubleshooting.md`, none of which describes the spinner's stop.

**Scope.** `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`.
`overlap.sh` and `overlap.sh --outside`: nothing. `scope.sh origin/main HEAD`:
`suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.

**Build.** Each suite's `build` command is `true`; all four exited 0.

**Suites.**

| Suite | Command | Result |
|---|---|---|
| containers | `bash scripts/containers.sh --check` | rc=0, 22 `containers: ok` lines |
| shellcheck | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | rc=0, no output |
| tests | `bash tests/run.sh` | rc=0, `all cases passed` |
| mac | `bash tests/mac-check.sh` | **not run**: its runner is `macos` and this is a Linux container. `gate.macMode` is `required`, so the merge gate runs it |

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A test with a spinner that ignores `SIGTERM` shows `ui_spin_stop` returning, and fails on today's `lib/ui.sh` | met | `t_ui_spin_stop_returns_when_term_is_dropped`: passes on the branch; against `origin/main`'s `lib/ui.sh` it reports `ui_spin_stop did not return` in both modes |
| After `ui_spin_stop`, the spinner and its `sleep` child are gone | met | the same case. With the child kill removed it reports `sleep-tick: process 4067769 survived ui_spin_stop` |
| The existing test suites pass | not yet checkable — `mac` runs at the merge gate | the three Linux suites above passed |

**Documentation.** `docs/gate.md:267` and `docs/review-engine.md:346` describe the spinner's look and
cursor restore, which are unchanged. No page describes the stop signal or the tick.
`changelog.d/733.md` matches the code, apart from F2's case.

**Review** (independent reviewer on `opus`, given the criteria and the diff without `.codeo/` or the
plan): ready to merge, no Critical or Important finding.

**Findings.**

- F1 (blocking in round 1) — fixed by `db12e3fe`.
- F3 and F4 (round 1) — fixed by `db12e3fe`.
- **F2 — non-blocking — `/codeo:plan`'s.** Carried from round 1: without `pgrep`, on the sleep tick,
  one `sleep` outlives the stop by up to one tick. The plan accepts it.
- **F5 — non-blocking — `/codeo:implement`'s.** `tests/ui.test.sh:370`: if the spinner draws no frame,
  the `grep … | wc -l` assignment exits the file under `set -euo pipefail` before the `fail` line. It
  cannot pass falsely; only the message and the later cases are lost.

**Not run.** Real Bash 3.2, macOS/BSD and a real Bash 5.2 signal loss.

**Verdict: clear — forward to `/codeo:close`.**

### Round 3 — 2026-12-30

Graded base: d532202c822520f704955fe127b73fb7a4db6721

Behind: merged 1 commit(s) from origin/main before grading

**Scope.** The first sync found the branch up to date; `main` then gained #734's commit while this
round ran, so it was merged (`0ac45fd8`) before the verdict. It brought `scripts/doctor.sh`, its
test, `docs/troubleshooting.md` and #734's records. `lib/ui.sh`, `tests/ui.test.sh` and
`changelog.d/733.md` are identical to the reviewed head `5ba8a80c`. `overlap.sh` and
`overlap.sh --outside`: nothing. `scope.sh origin/main HEAD`: `suite.containers=true`,
`suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.

**Build.** Each suite's `build` command is `true`; all four exited 0.

**Suites** (run concurrently on the merged tree `0ac45fd8`).

| Suite | Command | Result |
|---|---|---|
| containers | `bash scripts/containers.sh --check` | rc=0, 22 `containers: ok` lines |
| shellcheck | `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | rc=0, no output |
| tests | `bash tests/run.sh` | rc=0, `all cases passed` |
| mac | `bash tests/mac-check.sh` | **not run here**: runner `macos`. The merge gate runs it |

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| A test with a spinner that ignores `SIGTERM` shows `ui_spin_stop` returning, and fails on today's `lib/ui.sh` | met | `t_ui_spin_stop_returns_when_term_is_dropped`: passes on the branch; against `origin/main`'s `lib/ui.sh` it reports `ui_spin_stop did not return` in both modes |
| After `ui_spin_stop`, the spinner and its `sleep` child are gone | met | the same case. With the child kill removed it reports `sleep-tick: process 1896149 survived ui_spin_stop` |
| The existing test suites pass | not yet checkable — `mac` runs at the merge gate | the three Linux suites above passed |

**The `mac` gate failure** (`close.md` round 2) is not from this change: `tests/release-runner.test.sh`
and `scripts/release.sh` were identical to `main`, and the failing case runs with `CODEO_PROGRESS=0`,
so no spinner starts. The assertion is at line 785; `close.md` and `implement.md` say 786. That gate
log names only `release-runner.test.sh` as failed.

**Documentation.** `docs/gate.md:267` and `docs/review-engine.md:346` describe the spinner's look and
cursor restore, which are unchanged.

**Review** (independent reviewer on `opus`, given the criteria and the diff without `.codeo/` or the
plan): ready to merge, no Critical or Important finding. It reports that the old `lib/ui.sh` hung in
a start/stop loop with a `TERM` trap on Bash 5.3.9 and 4.4.12, and that the new code finished on 5.3,
5.2, 4.4 and 3.2 (Linux builds). That is its run, not repeated here.

**Findings.**

- F1 (blocking in round 1) — fixed by `db12e3fe`. F3 and F4 (round 1) — fixed by `db12e3fe`.
- **F2 — non-blocking — `/codeo:plan`'s.** Without `pgrep`, on the sleep tick, one `sleep` outlives
  the stop by up to one tick. The plan accepts it.
- **F5 — non-blocking — `/codeo:implement`'s.** `tests/ui.test.sh:370`: with no frame drawn, the
  file exits before the `fail` line. It cannot pass falsely.
- **F6 — non-blocking — `/codeo:plan`'s.** `lib/ui.sh:93` and `changelog.d/733.md` name Bash 5.2,
  as the issue does; the reviewer saw the hang on 5.3.9 and 4.4.12 too, so the wording is narrow.
- **F7 — non-blocking — `/codeo:implement`'s.** `t_ui_spin_tick_waits_when_read_cannot` has no
  watchdog: a returning hang would stall it until the runner's per-file limit.
- **F8 — non-blocking — `/codeo:plan`'s.** A caller killed by an untrapped signal between `STOP` and
  `KILL` can leave a stopped spinner. Current callers trap `INT` and `TERM`.

**Not run.** macOS/BSD, and Bash 3.2 outside the reviewer's Linux build.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-30 — Q1 raised (overlap with #735) · cost: codeo 1.14.0 · 0m · opus-5-6 242k in + 279k cached / 2k out · time: model 0m06s · tools 0m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
- 2026-12-30 — round 1: back to implement (F1) · cost: codeo 1.14.0 · 13m · opus-5-6 324k in + 1.2M cached / 15k out · sonnet-5-6 49k in + 2.2M cached / 11k out · time: model 7m30s · tools 0m30s · network 0m13s · engineer 4m34s · idle 0m00s · wall 12m47s · on linux-x86_64
- 2026-12-30 — round 2: clear · cost: codeo 1.14.0 · 11m · opus-5-6 414k in + 1.2M cached / 14k out · sonnet-5-6 33k in + 1M cached / 3k out · time: model 10m44s · tools 0m30s · network 0m04s · engineer 0m00s · idle 0m00s · wall 11m18s · on linux-x86_64
- 2026-12-30 — round 3: clear · cost: codeo 1.14.0 · 18m · opus-5-6 366k in + 1.4M cached / 22k out · sonnet-5-6 39k in + 2.6M cached / 6k out · time: model 16m32s · tools 0m29s · network 0m09s · engineer 0m26s · idle 0m00s · wall 17m36s · on linux-x86_64

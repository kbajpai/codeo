# Issue #572 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Round 2 is clear. Next is `/codeo:close`.

## Questions

### Q1 — Proceed alongside #568 and #570?

**Why it matters:** `overlap.sh` names files this branch changed. #568
(`feat/568-wire-single-engine-host-modes`, kbajpai): `tests/ci-workflow.test.sh`,
`tests/codeo-command-check.test.sh`, `tests/codeo-command-rm.test.sh`,
`tests/codeo-command-update-2.test.sh`, `tests/codeo-command-update.test.sh`,
`tests/codeo-command.test.sh`, `tests/gnu-free.test.sh`, `tests/mac-check.sh`,
`tests/portable-helpers.sh`. #570 (`fix/570-quiet-output-can-hide-real`, kbajpai):
`changelog.d/570.md`, `changelog.d/572.md`, `glob:changelog.d/**`.
**Options:** proceed and coordinate · sequence after them · re-scope.

**Answer:**
(chosen at the question prompt, 2026-12-23)
Proceed and coordinate.

## Notes

- The Mac output below was pasted by the engineer during this pass. It shows no commit hash;
  its 22 files match the pattern list of this branch.
- An earlier paste in this pass was from a Linux host (`Linux x86_64`, `suites ok (745s)`) and
  settles nothing about a Mac.

## Outcome

### Round 1 — 2026-12-23

Graded base: 0bf4a838560d291c63e1e223b77d25bbaa42e555

Graded commit: `896c651`. The branch already contained `origin/main`.

#### Commands

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/572/implement.md
  .codeo/572/init.md
  .codeo/572/issue.md
  .codeo/572/plan.md
  CONTRIBUTING.md
  changelog.d/572.md
suite.shell=true
```

- Build (`true`): `build exit=0`.
- `bash tests/run.sh` (153 test files): `suite exit=0 (2926s)`, `all cases passed`.
- `bash tools/shellcheck.sh`: `shellcheck exit=0`.
- `overlap.sh --outside 572`: nothing printed, exit 0.
- `bash tests/mac-check.sh` on the engineer's Mac:

```
Darwin arm64
GNU bash, version 5.3.20(1)-release (aarch64-apple-darwin27.0.0)
GNU bash, version 3.2.57(1)-release (arm64-apple-darwin26)
jq-1.7.1-apple
(six "bash -n ... ok" lines)
run.sh: files 22, workers 18, total file seconds 1884
all cases passed
mac-check: suites ok (197s)
```

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| `bash tests/mac-check.sh` on a Mac runs every `tests/codeo-command*.test.sh` suite and passes | met | the Mac output above; `^codeo-command` in `tests/mac-check.sh`; `mac_check_runs_every_codeo_command_suite` in `tests/ci-workflow.test.sh` |
| `.devcontainer/codeo` is not added to the `/bin/bash -n` loop | met | the `for file in` list in `tests/mac-check.sh`; the Mac output's six `bash -n` lines |

#### Documentation

`docs/gate.md` (Mac requirements and setup) and `CONTRIBUTING.md` (the `macos` job) name
`flock` and the added suites. `changelog.d/572.md` is present. No product behaviour changed and
no diagram is affected. One claim is wider than the code: F2.

#### Findings

The independent review found no blocking code defect. All findings are non-blocking and
`/codeo:implement`'s.

- **F1 — non-blocking.** `tests/codeo-command-go-done-serve.test.sh`, `go_pty_setup`: the typed
  answer's pipe closes at once, so BSD `script` may deliver end-of-file before the answer, and
  `t_go_quiet_prompt_is_not_held_back` can then fail now and then on a Mac. Read from source, not
  observed; the Mac run passed. #571 also edits this function.
- **F2 — non-blocking.** `tests/gnu-free.test.sh`, `bsd_re`, misses `script -q -c`,
  `script --command`, `stat --format` and `stat --printf`, and a line holding `stat -f` skips the
  whole check. `CONTRIBUTING.md` says `script -c` is scanned for.
- **F3 — non-blocking.** `tests/fixtures/codeo-command-lib.sh`: the comment above
  `cm_sys_shared` says every link comes from the mirror; five tools now come from the host.
- **F4 — non-blocking.** `CONTRIBUTING.md` gives no timing that includes the added suites. The
  run above is 197 s with 18 workers, which says nothing about a 3-worker CI runner.
- **F5 — non-blocking.** Small points left by implementation: the harness-tools case skips a tool
  the host lacks; the `perl` alarm fallback does not kill child processes; a redundant
  `make_pty_run` call in the TERM case.

Recorded from the review and not findings: `script </dev/null` on older macOS releases was not
checked.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-23

Graded base: e51765d7847d23296fa8f4710a00510e33da8195

Graded commit: `467e9fd`. The branch already contained `origin/main`.

#### Commands

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/572/close.md
  .codeo/572/implement.md
  .codeo/572/init.md
  .codeo/572/issue.md
  .codeo/572/plan.md
  .codeo/572/qc.md
  CONTRIBUTING.md
  changelog.d/572.md
suite.shell=true
```

- Build (`true`): `build exit=0`.
- `bash tests/run.sh`: `suite exit=0 (1095s)`, `all cases passed`.
- `bash tools/shellcheck.sh`: `shellcheck exit=0`.
- `bash -c 'trap "" INT QUIT; exec bash tests/mac-check.sh'` on Linux: `exit=0 (358s)`,
  `run.sh: files 22, workers 8, total file seconds 2134`, `mac-check: suites ok (358s)`.
- `overlap.sh 572` and `overlap.sh --outside 572`: nothing printed, exit 0.
- The same command on the engineer's Mac, from `~/Downloads/codeo-572`:

```
Darwin arm64
GNU bash, version 5.3.20(1)-release (aarch64-apple-darwin27.0.0)
GNU bash, version 3.2.57(1)-release (arm64-apple-darwin26)
jq-1.7.1-apple
(six "bash -n ... ok" lines)
run.sh: files 22, workers 18, total file seconds 1857
all cases passed
mac-check: suites ok (197s)
```

The paste shows no commit hash. Its 22 files are this branch's pattern list, and the two signal
suites cannot pass with `SIGINT` ignored without commit `f1bd0e0`. A run from
`~/Source/codeo-home` earlier in this pass showed `files 15`, which is not this branch, and
settles nothing.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| `bash tests/mac-check.sh` on a Mac runs every `tests/codeo-command*.test.sh` suite and passes | met | the Mac output above, run with `INT` and `QUIT` ignored as the gate starts it; `mac_check_runs_every_codeo_command_suite` |
| `.devcontainer/codeo` is not added to the `/bin/bash -n` loop | met | the `for file in` list in `tests/mac-check.sh`; the six `bash -n` lines |

#### Documentation

The `flock` requirement and the added suites in `docs/gate.md`, `CONTRIBUTING.md` and
`changelog.d/572.md` match the code. Two sentences no longer tell the whole story: F6 and F7.

#### Findings

No blocking finding. All are non-blocking and `/codeo:implement`'s.

- **F6 — non-blocking.** `docs/gate.md`, the paragraph on how gates are started, says the Mac
  pipeline does not reset `SIGINT` and `SIGQUIT`. It does not say that `tests/mac-check.sh` now
  resets them for its suites, so a reader may conclude tests that trap `INT` cannot work there.
- **F7 — non-blocking.** `CONTRIBUTING.md`, the `macos` job paragraph, quotes the suites call
  without the `perl` wrapper it now goes through.
- **F8 — non-blocking.** `tests/gnu-free.test.sh`, `macos_tests`, lists the seven suites by name
  while `mac-check.sh` selects `^codeo-command`; a new suite would run on a Mac without being
  scanned.
- **F9 — non-blocking.** `tests/mac-check.sh`: a Mac without `flock` exits 1, which the gate
  reads as the pull request's failure and not as infrastructure.
- **F10 — non-blocking.** `tests/ci-workflow.test.sh`, the signal case: its failing-stub half
  checks only the exit status, `CODEO_TEST_TIMES` is not checked, and no trap removes its temp
  directory.
- **F1, F2, F3, F5** from round 1 stand as recorded. **F4** stands: `CONTRIBUTING.md` still gives
  no timing that includes the added suites.

#### Review

Independent review (opus): no Critical finding. Its one Important point was that the only Mac
output it had seen was the 15-file run; the 22-file run above settles it. Its Minor points are
F6-F9. Its verdict: "Ready to merge? With fixes". It could not check BSD `script`, `stat`, `cp`
or `pkill` behaviour from Linux.

**Verdict: clear — forward to `/codeo:close`.**

## Log
- 2026-12-23 — round 1: clear · cost: codeo 1.7.0 · 51m · opus-5-6 536k in + 2.4M cached / 28k out · sonnet-5-6 43k in + 2.2M cached / 6k out · time: model 22m28s · tools 0m16s · network 0m01s · engineer 28m22s · idle 0m00s · wall 51m07s · on linux-x86_64
- 2026-12-23 — round 2: clear · cost: codeo 1.7.0 · 30m · opus-5-6 433k in + 1.5M cached / 15k out · sonnet-5-6 39k in + 1.3M cached / 4k out · time: model 5m37s · tools 0m12s · network 0m01s · engineer 24m19s · idle 0m00s · wall 30m09s · on linux-x86_64

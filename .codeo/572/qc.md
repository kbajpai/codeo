# Issue #572 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/572 |
| Branch | `feat/572-mac-check-runs-no-codeo` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 is clear. Next is `/codeo:close`.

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

## Log
- 2026-12-23 — round 1: clear · cost: codeo 1.7.0 · 51m · opus-5-6 536k in + 2.4M cached / 28k out · sonnet-5-6 43k in + 2.2M cached / 6k out · time: model 22m28s · tools 0m16s · network 0m01s · engineer 28m22s · idle 0m00s · wall 51m07s · on linux-x86_64

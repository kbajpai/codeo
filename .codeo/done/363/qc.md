# Issue #363 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/363 |
| Branch | `fix/363-make-no-jq-cases-tests` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is written: clear, forward to `/codeo:close`. Build, the full suite, the 100-run loaded repeat and the review all came out clean.

## Questions

None.

## Notes

Base: `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 363`: nothing. `overlap.sh --outside 363`: nothing, so the diff stays inside the footprint. Graded base `89255cf`, head `f932a7a`.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier files, `CONTRIBUTING.md`, `changelog.d/363.md`). No `deploy=` line: no environment is configured, so no lease and no environment block.

Build: the `shell` suite's `build` is `true`: exit 0.

Suite: `bash tests/run.sh` → `all cases passed`, exit 0, no `=== FAIL` line.

Repeat (criterion 1): `seq 100 | taskset -c 0,1 xargs -P 8 -I{} bash -c 'bash tests/home-guard.test.sh …'` → 0 failing runs (the reviewer's own 100 runs on a detached worktree of the head: all 100 exited 0, none 141).

Mutants (criterion 2), each a scratch copy of the head with one change to `hooks/home-guard.sh`: no-jq path returning non-zero with the final `exit 0` made `exit $?` → `no jq status: want [0] got [1]` and `no jq, cwd project: status`; message reworded → `no jq, cwd project: notice`; a stray `echo` in `main` gated on the override → `override stays silent without jq: want [] got [stray]`. The reviewer's mutants (exit 3, exit 4, override output, role.sh-less output and exit 6) each failed the intended assertion.

`shellcheck -S warning tests/home-guard.test.sh`: exit 0. Plain `shellcheck` prints six SC2016 info notes; the base file prints the same six.

Further rules (`overlay.sh qc invariants-extra`): none. No invariants file, no wiki module (`wiki-rules`: none).

## Outcome

### Round 1 — 2026-12-12

Graded base: 89255cffc2f576b1c8c3e74e27a744cb51c6a635

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `tests/home-guard.test.sh` passes in a repeat of at least 100 runs, 8 at a time and pinned to 2 CPUs, with no 141 and no `no jq status` failure. | the 100-run repeat above: 0 failures; the reviewer's independent 100 runs: all passed | met — the unfixed file passes this on an idle machine too, so the slow-`jq` red run in `implement.md` (141 before, pass after) is what shows the fix did the work |
| 2 | The no-jq cases still fail when the hook returns the wrong status, the wrong message or any output where silence is expected. | the mutant runs above, against `tests/home-guard.test.sh:427-456` | met — status, message and output mutants each fail a no-jq assertion |
| 3 | `bash tests/run.sh` passes and `shellcheck` is clean. | `bash tests/run.sh`: exit 0; `shellcheck -S warning`: exit 0 | met — plain `shellcheck` prints the same six SC2016 info notes the base file already printed, none on a changed line |

Documentation: `CONTRIBUTING.md` (Tests) names the two paths where the hook skips its input (no `jq`, `CODEO_HOME_EDITS=allow`), which matches `hooks/home-guard.sh:256-264`; `changelog.d/363.md` is in the format of CONTRIBUTING.md's changelog section. No `docs/` page moves, as the plan said.

#### Review

One independent review (Claude, opus), unlabelled. Its assessment, in its words: ready to merge.

Findings:
- **F1 — non-blocking, nobody's.** `tests/home-guard.test.sh:140, 143, 413, 503` still pipe a `printf` into the hook. None can race: `jq` is present and the override is unset there, so the hook always reads its input first. Converting them would only unify the file's feeding style.
- **F2 — non-blocking, `/codeo:implement`'s if anyone's.** Task 4's "wrong status" mutant as the plan wrote it is equivalent: the hook ends `main 2>/dev/null; exit 0`, so a non-zero return from `main` never reaches the exit status. Recorded in `implement.md`; the plan text is not edited. No code changes.

No issue was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — qc round 1: clear · cost: codeo 1.1.1 · 35m · opus-5-5 301k in + 2.5M cached / 12k out · sonnet-5-5 174k in + 608k cached / 661 out · time: model 28m38s · tools 6m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 34m57s · on linux-x86_64

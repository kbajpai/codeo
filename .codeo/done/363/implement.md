# Issue #363 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/363 |
| Branch | `fix/363-make-no-jq-cases-tests` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is built: all six tasks of `docs/plans/2026-12-12-no-jq-sigpipe-363.md` are done and committed, nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- `sync-main.sh`: the branch already contains `origin/main`. `overlap.sh 363`: nothing.
- No shared environment is configured, so no lease and no deploy.
- Subagents ran on sonnet; tasks 1-3 and 4-5 were dispatched as two batches (same file, coupled), task 6 was run by the controller. The SDD whole-branch review was left to `/codeo:qc`.

## Outcome

### Round 1 — 2026-12-12

Built, in three commits after the plan (`9e220fb`): `53172c4` (the four no-jq statements build the JSON first and give it to the hook as a here-string; the override case gets `|| rc=$?` and a status assertion), `6dfdfe5` (the `hook()` helper the same way), `e4f77de` (`CONTRIBUTING.md` Tests sentence, `changelog.d/363.md`). `hooks/home-guard.sh` is untouched.

Documentation: `CONTRIBUTING.md` (Tests), `changelog.d/363.md`. No `docs/` or wiki page moves.

Build: the `shell` suite's `build` is `true`. Checks run this round (QC grades them again): the unmodified file under a `jq` that sleeps 0.1 s failed with `no jq status: want [0] got [141]`, exit 141; the fixed file passes under it. 100 plain runs of `tests/home-guard.test.sh`, 8 at a time on 2 CPUs: 0 failures. 24 runs under the slow `jq`: 0 failures. `bash tests/run.sh`: exit 0, `all cases passed`. `shellcheck -S warning tests/home-guard.test.sh`: clean (plain `shellcheck` prints six SC2016 info notes that the file already had).

Deviation from the plan: Task 4's "wrong status" mutant (`return 0` to `return 1` in the no-jq path) passes the test file, because the hook ends with `main 2>/dev/null; exit 0` and never uses main's return code, so that mutant changes nothing the test can see. With the final `exit 0` also changed to `exit $?`, the test fails on `no jq status: want [0] got [1]` and `no jq, cwd project: status`. The message mutant failed `no jq, cwd project: notice`; the stray-output mutant failed `override stays silent without jq`. All three are caught.

Deployed revision: none (no environment).

## Log

- 2026-12-12 — implemented round 1: 6 tasks · cost: codeo 1.1.1 · 54m · sonnet-5-5 118k in + 3.6M cached / 17k out · time: model 42m12s · tools 7m08s · network 0m00s · engineer 4m14s · idle 0m00s · wall 53m34s · on linux-x86_64

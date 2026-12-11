# Issue #338 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/338 |
| Branch | `fix/338-tests-home-launch-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Round 1 is done: all five plan tasks are complete and reviewed; nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-11 — the plan's step "agy tests" was not asked for; no spec tests were landed.
- Every subagent ran on sonnet (`models.subagent` unset), none escalated.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-home-launch-stragglers-338.md` (c85f7f4) |
| Build | the `shell` suite's `build` is `true`: exit 0 |
| Deployment | none; no shared environment is configured |
| Base | `sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 338`: nothing (at the start and at the end) |

**Built** (commits `3efc3bc`..`b939244`):
1. `tests/fixtures/sleep-ledger.sh` — `sleep_ledger_install`, `sleep_ledger_left` — and `tests/sleep-ledger.test.sh` (7 cases). One fix round: `await_exec` could return while the stub was still bash; it now waits for the ledger entry and for the command's first word to be `sleep`.
2. `tests/home-launch.test.sh`: installs the stub, `hp_timed` and the exit-trap case run with it on their `PATH`, `no_stragglers` reads the ledger, and the decoy case `t_the_straggler_check_ignores_sleeps_it_did_not_start` (failed first with `1 sleep process(es) left behind`).
3. `tests/codeo-pool.test.sh`: the same, with `t_holder_hung_host_check_ignores_sleeps_it_did_not_start`.
4. `CONTRIBUTING.md` (one paragraph in *Tests*) and `changelog.d/338.md`.
5. A final-review fix wave (`b939244`): the paragraph names `sleep_ledger_install`; a vanished pid in the `sleep-ledger` test now fails with a message rather than killing the file under `set -e`.

**Documentation pages changed:** `CONTRIBUTING.md`; no `docs/` page moves, as the plan said.

**Proof (Task 5, run by the controller; nothing was modified):**
- `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <file>` 20 times each: `sleep-ledger` 20/20, `home-launch` 20/20, `codeo-pool` 20/20 `all cases passed`.
- The same loaded full suite, once: exit 0, `all cases passed` (1301 s).
- `home-guard.test.sh` did not fail in that run, so step 3's capture had nothing to capture and no issue was filed. It remains the unexplained failure the plan recorded: it failed once, with an empty log, in the first of three unmodified full runs before this change (the other two exited 0). That is a flake still open in the project, not fixed or reproduced here.

**Deviations from the plan.**
- Ruling 1 (pre-flight): the non-empty-ledger assertion in the two decoy cases is added with the wiring, not in the failing-first step, so the expected RED message is exactly the old check's.
- Task 2 step 5's mutation check is not in the approved plan (the draft lost it); the proof is five consecutive `bash tests/run.sh home-launch` passes plus the loaded runs.
- `codeo-pool` had only one `ps … grep` count (in `t_holder_gives_up_on_a_hung_host_with_exit_5`); the plan's "both holder cases" was wrong about `t_holder_bound_needs_no_pkill`, which only checks the exit status. Only that case changed.

**Deferred minors** (not blocking): the ledger is file-wide, so a leaked sleep from one case is reported again by every later `no_stragglers` call, with the failure attributed to the later case's name.

## Log

- 2026-12-11 — implemented: 5 tasks, build exit 0, loaded runs green · cost: codeo 1.1.1 · 55m · sonnet-5-5 471k in + 11.5M cached / 56k out · time: model 54m54s · tools 0m23s · network 0m00s · engineer 0m00s · idle 0m00s · wall 55m17s · on linux-x86_64

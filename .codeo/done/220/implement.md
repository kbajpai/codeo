# Issue #220 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-29 |

## Where this stands

Round 2 done: tasks 10-14 of `docs/plans/2026-11-28-test-determinism-220.md` (tasks 1-9 stand from round 1) are complete, reviewed and pushed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- No shared environment is configured: no lease was taken and nothing was deployed.
- Plan task 9 produced no commit; it is the acceptance run recorded below.
- Later work, for `/codeo:triage` (no issue number): `tests/inflight.test.sh:243` asserts a signal age of 35 s as `, 3` (a 5 s margin; match `"  live:      bob on codeo-7 (container), "` instead) and `tests/scope.test.sh:169` bounds a 400-file diff to under 5 s; both files are outside this plan's footprint.

## Outcome

**Built** (the commits on the branch since the plan, `ff0e77d`..`c1ad9a1`):
- Task 1 — `tests/pipefail-safe.test.sh`, a guard that fails any `tests/*.test.sh` ending a pipeline in `grep -q` (also across a line break), with a self-check of five flagged and five unflagged forms; it started with an allowlist so every commit stayed green.
- Tasks 2-5 — the 41 `producer | grep -q` lines rewritten to `grep -q X <(producer)` or `<<<"$v"`: `cmd-mode` 13, `devcontainer` 15, `close-skill` 6, `role-guard` 1, `init-skill` 1, `codeo-command` 2, `example` 1, `install` 1, `sync-main` 1 — the two CI failures (`close-skill.test.sh:522`, `role-guard.test.sh:26`) among them. The allowlist and `--all` were then deleted. The `head` / `grep -m` audit (49 lines) converted none: each producer prints under 4 KB or its status is ignored; `tests/skills-lint.test.sh:97` (`yes … | head -c`) is intentional.
- Task 6 — `tests/sandbox.test.sh` `isolate_git_config` (empty scratch `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM=1`, scratch `XDG_CONFIG_HOME`), called once at the top, and a case that proves a hostile global excludes file listing `.sbx` bites and is neutralised.
- Task 7 — `tests/live.test.sh`: `next_n` and `live_as` give each backgrounded beat its own date, allocated in the parent shell; a distinct-dates assertion; diagnostics when a round fails; the bound is stated in a comment.
- Task 8 — `CONTRIBUTING.md` `## Tests` (the rule, the guard, the isolation) and `changelog.d/220.md`.
- Final-review fix wave `c1ad9a1` — the sandbox case strengthened (it was vacuous: it overwrote its hostile environment before `pin_setup`), the CONTRIBUTING sentence reworded as a rule for new tests, the guard's known misses listed in its comment.

**Documentation pages changed:** `CONTRIBUTING.md` only, as planned.

**Build result:** the shell suite's build command is `true`; it exited 0. The full suites are `/codeo:qc`'s.

**Acceptance run (plan task 9):** 20 runs of `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`, each ending `all cases passed` (`run 1 ok` … `run 20 ok`). The loop started on `62089d7`; the fix wave `c1ad9a1` (sandbox test, CONTRIBUTING, a guard comment) landed during it, so later runs include it and none was repeated afterwards. That the `tests` check no longer needs a rerun can only be seen on `main` after the merge.

**Review:** every task passed its spec and quality review on the subagent model (sonnet); the whole-branch review said ready to merge with three Minor findings, fixed in `c1ad9a1` and re-reviewed as approved.

**Cause of the `live.test.sh` failure (criterion 4):** the test helper's shared date counter (`$scratch_root/seq`), read and rewritten by both backgrounded beats, gave two beats the same date, or restarted one at 1 when it read the file mid-truncate; two byte-identical commits in consecutive rounds leave the ref unchanged (`round 9 published: want [1] got [0]`). This is the most probable cause, not a reproduced one: 4,300 instrumented rounds under load here (git 2.53.0; CI runs 2.56.1) never reproduced the failure. The fix removes the race; the bound — at most one of two simultaneous beats may be refused (`scripts/live.sh`, "Limits worth knowing") and a round passes when the ref changed — is stated in the test, and a failing round now prints what is needed to find any other cause.

**Deviations from the plan:**
- Task 5 ran no separate RED step (the files were allowlisted, so the guard was green before the change); the final state is verified.
- Task 6's non-vacuity proof, as written, did not prove the top-level isolation; the review caught it and `c1ad9a1` fixed it.
- Nothing else; no scripts, CI files or other skills' dossiers were touched.

### Round 2

2026-11-29
(send-back from qc.md round 1)

**Why:** QC's 20-run load check failed at run 19 on `tests/home-guard.test.sh` (F6, Q2 "fix it here"), a file round 1 had not touched. Plan round 2 (tasks 10-14) answered it; the findings were checked against the code before any edit (F6, F1, F2, F3 all held; none was rejected).

**Built** (commits `9996b8b`..`385773a`):
- Task 10 — `tests/fixtures/pipefail-safe/hits.awk` gains an `only` variable (`only=quiet` reports `grep -q`/`--quiet`/`--silent` statements and ignores `head` and `grep -m`; unset it behaves as before, so `tests/readme.test.sh` is unchanged); the suite-wide guard `tests/pipefail-safe.test.sh` calls it and drops its own awk, so quoted strings and comments no longer trip it (F1).
- Task 11 — `tests/home-guard.test.sh`: the 30 KB check's bound is 15 s (`CODEO_HOME_GUARD_BOUND`) and a failure prints `diagnostics: elapsed <n> s, command length <len> bytes`; the cause of the failed run is recorded as most probable, not reproduced (F6).
- Task 12 — elapsed-time bounds that load could trip: `tests/live.test.sh` (unreachable origin `<= 10`; hung login lookup: stub sleeps 30 s, bound `<= 10`), `tests/devcontainer.test.sh` (three bounds `< 15`, the cmd-mode case with `DS_GITCONFIG_WAIT=30`), `tests/live-signal.test.sh` (polls 50 → 150 iterations); one fix round widened the beat-freshness check `tests/live.test.sh:193` to 60 s.
- Task 13 — the sandbox negative control checks that git's refusal names the ignored path (F3); `CONTRIBUTING.md` `## Tests` states what the guard fails and that a bound has room (F2); `changelog.d/220.md` updated.
- Final-review fix wave `385773a` — the age bounds (`tests/live.test.sh` 414, 497, 550 to 60 s), the TTL fixtures (`now - 30`, `now + 100`) and `tests/live-signal.test.sh` `< 25` against the hook's 8 s timeout.
- Task 14 — no commit: the acceptance run below.

**Documentation pages changed:** `CONTRIBUTING.md` `## Tests` (and the changelog fragment), as planned.

**Build result:** the shell suite's build command is `true`; exit 0. The full suites are `/codeo:qc`'s.

**Acceptance run (plan task 14):** `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh` 20 times on `385773a`, each log kept, each ending `all cases passed` (`run 1 ok` … `run 20 ok`, about 72 s each). The earlier 30-run capture loop (on `595e4cd`) and 268 single-file runs had not reproduced the `home-guard.test.sh` failure either; its cause stays most probable, not reproduced. That `tests` no longer needs a rerun on CI can only be seen on `main` after the merge.

**Review:** every task passed its spec and quality review on the subagent model (sonnet); Task 12 needed one fix round (an in-footprint 5 s freshness bound the audit had left); the round's final review said "Ready to merge: With fixes" and its six items were fixed in `385773a` and re-reviewed (6 of 6 addressed).

**Deviations from the plan:**
- Task 12's audit missed the age and TTL-fixture bounds in `tests/live.test.sh` and a wrong margin claim for `tests/live-signal.test.sh` (the hook bounds the take at 8 s, not 30 s); the final review found them and the fix wave widened them.
- Two thin bounds are not fixed here because their files are outside the plan's footprint: `tests/inflight.test.sh:243` (a signal age of 35 s asserted as `, 3`, a 5 s margin) and `tests/scope.test.sh:169` (`< 5` for a 400-file diff, 0.5 s idle). They are recorded under `## Notes` for `/codeo:triage`; a loaded `tests` run could still fail on `inflight.test.sh:243`, and the acceptance run is the evidence on whether it does.
- The devcontainer empty-gitconfig case (wait 2 s, bound 15 s) is 7.5 times its idle time, not 10; its idle time is the designed wait and the stall it catches is 15 s or more.

## Log

- 2026-11-29 — round 1: tasks 1-9 done, build passed, 20 acceptance runs ok · cost: 41m · sonnet-5-5 673k in + 17.2M cached / 104k out
- 2026-11-29 — round 2: tasks 10-14 done, build passed, 20 acceptance runs ok · cost: 54m · sonnet-5-5 494k in + 29M cached / 90k out

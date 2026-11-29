# Issue #220 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 done: all nine tasks of `docs/plans/2026-11-28-test-determinism-220.md` are complete, reviewed and pushed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- No shared environment is configured: no lease was taken and nothing was deployed.
- Plan task 9 produced no commit; it is the acceptance run recorded below.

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

## Log

- 2026-11-29 — round 1: tasks 1-9 done, build passed, 20 acceptance runs ok · cost: 41m · sonnet-5-5 673k in + 17.2M cached / 104k out

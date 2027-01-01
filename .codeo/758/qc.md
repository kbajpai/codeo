# Issue #758 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Round 3 is graded: clear. Both acceptance criteria are met. Next: `/codeo:close`.

## Questions

### Q1 — How should #758 go ahead beside #759?

**Why it matters:** it decides whether this pass carries on now. `overlap.sh` prints one overlap with #759 (`chore/759-test-update-run-record-pool`, kbajpai, `plan (working)`, waiting on `/codeo:implement`):

- `glob:changelog.d/759.md`

It matches only because this issue's footprint says `changelog.d/**`. This branch changes `changelog.d/758.md` and no other file there. #759's own dossier already records `beside #758` for the same glob (its Q5).

**Options:**
- *Proceed and coordinate* (recommended): no file is shared.
- *Sequence after #759*: stop until #759 has merged.
- *Re-scope*: drop part of this issue.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-31).

### Q2 — How should #758 go ahead, given that #757 now also changes `tests/codeo-command-update-2.test.sh`?

**Why it matters:** it decides whether round 2 is graded now. `overlap.sh` prints, for #757 (`fix/757-fix-update-pool-update-can`, kbajpai, `implement (working)`, waiting on its engineer for plan.md Q5):

- `glob:tests/codeo-command-update-2.test.sh`
- `tests/codeo-command-update-2.test.sh`

`implement.md` Q1 answered *proceed and coordinate* for the other files shared with #757; this file was not among them. #757 changes one expected `ssh` line there; this branch adds two new cases and their names. A trial merge of the two pushed branches (`git merge-tree`, nothing written to either) merges this file cleanly. Its one conflict is `templates/containers.manifest`, which Q1 already covers and a re-stamp resolves.

**Options:**
- *Proceed and coordinate* (recommended): grade now; whichever merges second merges `main` and re-stamps.
- *Sequence after #757*: stop until #757 has merged.
- *Re-scope*: drop part of this issue.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2027-01-01).

## Notes

- `tests/agy-spike-fixtures.test.sh` fails on the F29 case on `origin/main` too (run below). It is not this change's; `implement.md`'s Notes already carry it as later work.

## Outcome

### Round 1 — 2026-12-31

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Head graded: `f3e4dc44`. `scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`, each "needed for unclassified paths" (the dossiers and `changelog.d/758.md`), and no `deploy=` line. No environment is configured.

**Build:** every suite's `build` is `true`; nothing to build.

**Suites:**

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | every managed file `ok`, `exit=0` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | no output, `exit=0` |
| `bash tests/run.sh` | `failed: agy-spike-fixtures.test.sh` (F29 case), `exit=1`; no other file failed |
| `bash tests/mac-check.sh` | `all cases passed`, `mac-check: suites ok (172s)`, `exit=0` |
| `bash tests/agy-spike-fixtures.test.sh` on `git archive origin/main` | the same `FAIL  item_env workspace fallback removes $work/.agents (F29)`, `exit=1` |

`tests/mac-check.sh` ran on Linux here, not on macOS.

**Acceptance criteria:**

| Criterion | Verdict | Settled by |
|---|---|---|
| After `codeo update --check`, the home checkout's `.git/index` is unchanged. | met | `t_check_leaves_the_home_checkouts_index_alone` and `t_check_takes_no_optional_lock_in_the_home_container` (`tests/codeo-command-update-2.test.sh`, passed) |
| A cleanup error written during an INT or TERM exit appears on stderr. | met | `t_interrupt_shows_a_cleanup_error` (`tests/codeo-command-update-3.test.sh`, passed) |

**Footprint:** `overlap.sh --outside 758` printed nothing.

**Documentation:** `docs/updating.md` and `changelog.d/758.md` checked against the diff; `codeo help update` and `codeo.1` say `--check` writes nothing, which the change supports. One sentence overclaims (F2). No diagram changes.

**Findings:**

- F1 — blocking, `/codeo:plan`. The descriptor opened by `exec {upd_err_fd}>&2` (`templates/containers/.devcontainer/codeo:6265`, `:6717`) is inherited by every child, so a child that outlives the run keeps the caller's stderr pipe open even with its own stdout and stderr redirected: `codeo update 2>&1 | tee log` then waits for it. Root cause: bash does not close such a descriptor on exec, and the home sync and plugin update run while it is open. Reproduced in this pass with a scratch script of the same shape: `none: 3 ms`, `keep: 3005 ms` behind a 3 s background child. The reviewer also ran the real `home-sync.sh` with `git`'s detached maintenance delayed by a hook: about 0.1 s without the line, 12.4 s with it. That a pool worker's `ssh` session is held the same way is inferred, not run. The code does what the plan says; the plan's statement that all children are stopped before the run exits is true only of the worker call's own jobs.
- F2 — non-blocking, `/codeo:plan`. `docs/updating.md:287` says "No git index is refreshed, on the host or in a home container". A worker on an older release runs its own `codeo update --check`, whose container `git status` has no `--no-optional-locks`, and `docker exec` does not carry the controller's `GIT_OPTIONAL_LOCKS=0` into the container. The plan gave this sentence verbatim.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2027-01-01

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Head graded: `47a1f88b`. `sync-main: the branch already contains origin/main`. `scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`, each "needed for unclassified paths" (in round 2's run: the dossiers and `changelog.d/758.md`), and no `deploy=` line. No environment is configured. `overlap.sh 758` printed nothing after Q2's answer.

**Build:** every suite's `build` is `true`; nothing to build.

**Suites**, run one at a time:

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | 22 files `ok`, `exit=0` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | no output, `exit=0` |
| `bash tests/run.sh` | `all cases passed`, `exit=0` (470s); the F29 case noted above did not fail |
| `bash tests/mac-check.sh` | `all cases passed`, `mac-check: suites ok (204s)`, `exit=0` |

`tests/mac-check.sh` ran on Linux here, not on macOS.

**Acceptance criteria:**

| Criterion | Verdict | Settled by |
|---|---|---|
| After `codeo update --check`, the home checkout's `.git/index` is unchanged. | met | `t_check_leaves_the_home_checkouts_index_alone` and `t_check_takes_no_optional_lock_in_the_home_container` (`tests/codeo-command-update-2.test.sh`, in the passing `tests` suite) |
| A cleanup error written during an INT or TERM exit appears on stderr. | not met | Holds for worker calls (`t_interrupt_shows_a_cleanup_error`, passed). Fails for TERM during a download and during the login lookup (F3). Round 1 marked it met after testing worker calls only. |

**Footprint:** `overlap.sh --outside 758` printed nothing.

**Documentation:** `docs/updating.md`, `changelog.d/758.md` and `codeo help update` checked against the diff; no false statement found. The changelog bullet claims only "during a worker call", which is true and narrower than the criterion. No diagram in `docs/` changes.

**Earlier findings:** F1 (blocking in round 1) — fixed by `ae5faf06`, covered by `t_no_child_holds_stderr_after_the_run`. F2 — fixed by `ae5faf06`.

**Findings:**

- F3 — blocking, `/codeo:plan`. An INT or TERM outside a worker call, under a redirect, still loses cleanup errors. `upd_fetch` (`fetch_src … 2>/dev/null`, `.devcontainer/codeo:6372`) and `upd_find_running_home` (`need_login 2>/dev/null`, `:5791`) redirect a function that runs in the run's own shell, so the trap exits with the redirect in effect, and `upd_err_fd` is empty there. Reproduced in this pass with the repo's fixtures and a failing `rm` of the staging directory, TERM in `update --check`: `head download TERM: stalled=yes exit=1 error_on_stderr=NO left=1`, `head login TERM: stalled=yes exit=1 error_on_stderr=NO left=1`; the base gives the same, so it is not a regression. (The exit status 1 is the failing cleanup command itself, which `plan.md`'s Notes already leave out of scope.) The reviewer saw the same for INT. The code does what the plan says: the plan's goal is limited to worker calls, while the criterion and the issue's requirement are not. The issue's description names only worker calls, so the re-plan either covers these two calls or records the engineer's decision to narrow the criterion.
- F4 — non-blocking, `/codeo:plan`. `upd_clone_behind` (`.devcontainer/codeo:5825`) reads empty output as a clean tree. A git older than 2.15 rejects `--no-optional-locks` with its error discarded, so a dirty home checkout would be reported as "Would fast-forward". Inferred from the code and git's option history; not run, as only git 2.53 is here. The container call fails safe (`|| dirty="x"`).
- F5 — non-blocking, `/codeo:plan`. The `pipe` iteration of `t_interrupt_shows_a_cleanup_error` redirects on the `exec` line, which leaves the pipe on a second descriptor, so its "still held open" assertion says nothing about the kept one. `t_no_child_holds_stderr_after_the_run` covers that property. The plan gave this form.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2027-01-01

Graded base: 200400be4617401428f6319d7b6cd62f9976e31b

Head graded: `d49cec10`. `sync-main: the branch already contains origin/main`. `scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`, each "needed for unclassified paths" (the dossiers and `changelog.d/758.md`), and no `deploy=` line. No environment is configured. `overlap.sh 758` printed nothing.

**Build:** every suite's `build` is `true`; nothing to build.

**Suites**, run one at a time:

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | 22 files `ok`, `exit=0` |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | no output, `exit=0` |
| `bash tests/run.sh` | `all cases passed`, `exit=0` (498s) |
| `bash tests/mac-check.sh` | `all cases passed`, `mac-check: suites ok (211s)`, `exit=0` |

`tests/mac-check.sh` ran on Linux here, not on macOS.

**Acceptance criteria:**

| Criterion | Verdict | Settled by |
|---|---|---|
| After `codeo update --check`, the home checkout's `.git/index` is unchanged. | met | `t_check_leaves_the_home_checkouts_index_alone` and `t_check_takes_no_optional_lock_in_the_home_container` (`tests/codeo-command-update-2.test.sh`, in the passing `tests` suite) |
| A cleanup error written during an INT or TERM exit appears on stderr. | met | `t_interrupt_shows_a_cleanup_error` (worker calls) and `t_interrupt_outside_a_worker_call_shows_a_cleanup_error` (download and login lookup, TERM and INT), in the passing `tests` suite. The reviewer also saw the error in 8 runs on a pseudo-terminal, during a download and a worker update. |

**Footprint:** `overlap.sh --outside 758` printed nothing.

**Documentation:** `docs/updating.md` and `changelog.d/758.md` checked against the diff; no false statement found. The changelog bullet now matches the criterion. No diagram in `docs/` changes.

**Review:** an independent reviewer (opus) got the criteria and the diff, without the dossiers or the plan. It reported no critical, important or minor defect in the changed lines, and both criteria met. It set aside, as unchanged from the base or outside the criteria: a failing `rm -rf` ending the EXIT trap early (already later work in `plan.md`'s Notes), a second Ctrl-C during cleanup, HUP and QUIT, the silent exit when `gh` cannot name the user, and `git status` calls `update --check` does not reach.

**Earlier findings:** F3 (blocking in round 2) — fixed by `ed37c80a`, covered by `t_interrupt_outside_a_worker_call_shows_a_cleanup_error`. F4 — fixed by `ed37c80a`, covered by `t_check_reads_a_failed_git_status_as_not_clean`. F5 — fixed by `ed37c80a`.

**Findings:**

- F6 — non-blocking, `/codeo:plan`. The plan's Round 3 section puts the `--version` `ls-remote` through `upd_hush` and says no child of it stays behind. The code runs it in a `( )` subshell instead (`3d646d17`), as `implement.md` records. The code is right for the criteria; only the plan's text differs from it. Nothing to change in the code.
- F7 — non-blocking, `/codeo:implement`. No test covers the `--version` subshell or the two `read` lines of the rejected-token retry that lost their `2>/dev/null` (`3d646d17`). Nothing needs to change before merge.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-31 — round 1: back to /codeo:plan (F1) · cost: codeo 1.15.0 · 20m · opus-5-6 378k in + 1.7M cached / 17k out · sonnet-5-6 51k in + 1.6M cached / 6k out · time: model 6m21s · tools 0m14s · network 0m02s · engineer 13m36s · idle 0m00s · wall 20m13s · on linux-x86_64
- 2027-01-01 — round 2 stopped before grading: Q2 raised (overlap with #757) · cost: codeo 1.15.0 · 0m · opus-5-6 142k in + 491k cached / 2k out · time: model 0m19s · tools 0m10s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m30s · on wsl2-x86_64
- 2027-01-01 — round 2: back to /codeo:plan (F3) · cost: codeo 1.15.0 · 14m · opus-5-6 100k in + 351k cached / 8k out · sonnet-5-6 182k in + 2.4M cached / 12k out · time: model 13m17s · tools 0m29s · network 0m02s · engineer 0m00s · idle 0m00s · wall 13m48s · on wsl2-x86_64
- 2027-01-01 — round 3: clear · cost: codeo 1.15.0 · 13m · opus-5-6 403k in + 1.6M cached / 18k out · sonnet-5-6 45k in + 804k cached / 4k out · time: model 13m24s · tools 0m08s · network 0m02s · engineer 0m00s · idle 0m00s · wall 13m34s · on wsl2-x86_64

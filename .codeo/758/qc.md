# Issue #758 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Round 2 has not been graded: it waits on Q2. The base is in sync, and no changed file is outside the footprint.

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

## Log

- 2026-12-31 — round 1: back to /codeo:plan (F1) · cost: codeo 1.15.0 · 20m · opus-5-6 378k in + 1.7M cached / 17k out · sonnet-5-6 51k in + 1.6M cached / 6k out · time: model 6m21s · tools 0m14s · network 0m02s · engineer 13m36s · idle 0m00s · wall 20m13s · on linux-x86_64
- 2027-01-01 — round 2 stopped before grading: Q2 raised (overlap with #757) · cost: codeo 1.15.0 · 0m · opus-5-6 142k in + 491k cached / 2k out · time: model 0m19s · tools 0m10s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m30s · on wsl2-x86_64

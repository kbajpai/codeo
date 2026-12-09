# Issue #324 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 |
| Branch | `feat/324-run-agy-s-reviews-plan` |
| Updated | 2026-12-09 |

## Where this stands

Round 3 is written and the verdict is clear: forward to `/codeo:close`. The independent review found no Critical or Important defect, round 2's blocking finding (G1) is fixed and tested, all six criteria are met (criterion 4 within the canary's stated roots), and only the two environmental test files failed, identically on the base commit. Six non-blocking points (H1-H6) are recorded. Nothing is open.

## Questions

None.

## Notes

- 2026-12-09 — later work, promised and not filed: tests/hardening left from round 3's non-blocking findings H1-H6 (an untested uuid filter in `list_brain`; the canary's blind spots for empty directories, deletions and the real checkout, and its swallowed `ls` failure; two doc sentences stronger than the record; concurrent `review.sh run` calls under one `HOME` can remove each other's directory). File with `/codeo:issue`.
- 2026-12-08 — later work, promised and not filed: the `codeo-pool` and `home-launch` tests count the VS Code server's own `sleep 1` watcher loops as leaked sleeps, so they fail inside a container with an editor attached (identical on the base commit); `live-signal.test.sh` failed once under load in the full run and passed three times alone. File with `/codeo:issue`.

## Outcome

### Round 1 — 2026-12-08

Graded base: f95d3213ce1a2b31ca32afcd2438b5202e2e1b51

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`); no `Behind:` line. `overlap.sh 324` printed nothing and `overlap.sh --outside 324` printed nothing.

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true`, the only configured suite; unclassified paths `.codeo/324/*` and `changelog.d/324.md`. No `deploy=` line (no environment configured). Diff: 15 files, +837/-19; outside `.codeo/` it is exactly the plan's File Structure.

**Build.** The suite's `build` is `true`; exit 0.

**Tests** (`bash tests/run.sh`, 11m27s): exit 1, three files failed and every other file passed, `readme.test.sh`, `inventory.test.sh`, `review.test.sh`, `agy-fixtures.test.sh` and `review-docs.test.sh` among them:
- `codeo-pool.test.sh` — `t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind`
- `home-launch.test.sh` — four `t_*` cases, `sleep process(es) left behind`
- `live-signal.test.sh` — `hook_two_simultaneous_hooks_take_once — pair 3 lock.sh calls: want [1] got [2]`

Root cause (Phase 1): the first two fail identically on the base commit `f95d321` (`bash tests/run.sh home-launch`) and on `83710ba` (`bash tests/run.sh codeo-pool`): the VS Code server in this container runs `sleep 1` watcher loops, and the tests count every `sleep`. `live-signal.test.sh` passed on three solo re-runs (`all cases passed` each); the full run overlapped the reviewer's own test runs, so this is a load-dependent race. None touches a file this change edits.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A test against the stub shows `review.sh run` passes agy the plan mode | met | `tests/review.test.sh` `run_passes_agy_the_plan_mode` (qc, plan, issue, triage; `--mode` then `plan`, once); reviewer's mutation run (flag removed) failed it |
| `review.sh manifest` output and `docs/review-engine.md` name the mode | met | `manifest_and_run_name_the_mode`; the manifest example and Limits in `docs/review-engine.md`; `review-docs.test.sh` `plan_mode` |
| A test with an isolated `HOME` shows the run's own `brain/<uuid>/` is gone after a successful, a failed and a timed-out run, and a pre-existing directory is still there | met | `run_removes_its_brain_directory_after_success`, `…_after_failure`, `…_after_a_helper_timeout`, `…_after_a_print_timeout` (each keeps the pre-existing directory); `review.test.sh` exports `HOME` into its scratch directory. Finding F1 concerns a signal, which the criterion does not name. |
| The canary procedure and a recorded real-agy result are in the fixtures; in the recorded run nothing is written to the scratch directory, the repository or any path outside them, other than agy's own state | met — within the stated roots | `tests/fixtures/agy/canary.sh`, `canary-result.txt` (`changed-outside-agy-state: none`, six `prompt:` lines); the roots are the stand-in root, `$HOME` except `~/.gemini` and `~/.vscode-server`, and `$TMPDIR`, as Q4 and the engineer's ruling set them. The run used a stand-in repository and working directory, not `review.sh`'s scratch directory or the real checkout, and scans nothing beyond those roots; the README and the page say so. |
| `docs/review-engine.md` states what plan mode does and does not prevent, citing the recorded behaviour | met | the Limits section cites `canary-result.txt` and marks the spike-only facts as unrecorded (see F4 for one detail) |
| The existing test suite, including `tests/readme.test.sh` and `tests/inventory.test.sh`, still passes | met — no test that passed on the base fails here | the suite run above: only the three files named failed, the first two identically on the base commit, the third passing alone three times |

**Documentation check.** The pages that describe behaviour the diff changes are `docs/review-engine.md` (changed: flow, scratch directory, manifest, Privacy, Limits) and `tests/fixtures/agy/README.md` (changed). `docs/troubleshooting.md`, `docs/configuration.md`, `docs/skills.md`, `README.md`, `docs/quickstart.md` and `docs/handoff.md` do not describe the manifest lines or the agy arguments; a grep of `skills/` and `docs/` found no other quote of either. No page uses an issue number, "now" or "no longer" in new text. One statement is narrower than the code (F2), and the fixtures README omits `--mode` (F5).

**Independent review** (`QC review:`, opus): no Critical finding; one Important, five Minor; "With fixes". A mutation check in a scratch worktree (cleanup and the flag removed) failed 16 assertions, so the new tests do fail without the code. Its findings are classified below.

**Findings**

- **F1 — blocking, `/codeo:implement`'s.** `scripts/review.sh:455-456`: `brain_before` is set by `mktemp` before `list_brain` has filled the file. A SIGINT or SIGTERM between the two runs the EXIT cleanup against an empty or partial "before" file; no `conversation_id` can be read, so the fallback treats every existing uuid directory as new and removes them, including other agy sessions' state that the issue says is untouched. The window is milliseconds, but the damage is outside codeo's own state. Root cause: the cleanup guard checks only that the file exists, not that the listing finished. The same pattern is in `tests/fixtures/agy/canary.sh` (cleanup checks only that `brain-before` exists). Needed: the cleanup acts only after the listing is complete (a flag set after `list_brain` returns, or the variable set only then), in both files, with a test that a signal before the listing completes removes nothing.
- **F2 — blocking, `/codeo:implement`'s.** `docs/review-engine.md`, the scratch-directory paragraph: it says a concurrent session can lose its directory "only when a run ends without an answer naming its id". The code also takes the remove-everything fallback when the answer names an id that is not a new directory (a non-uuid id, or a mismatch). It should say "without an answer naming a new directory of its own", and that the exposure lasts as long as the review, up to `review.agy.timeout` (600 s by default).
- **F3 — non-blocking.** `tests/fixtures/agy/canary.sh`: without GNU `timeout` (stock macOS) each run exits 127 with `status: none`, yet the script writes "file not written" and `changed-outside-agy-state: none` over the committed result; it also needs `sha256sum`. It should check both tools up front and refuse to write a result unless every run produced a `status`.
- **F4 — non-blocking.** `docs/review-engine.md`, Limits: "an inspecting or empty reply" — `canary-result.txt` records no empty reply (prompt 5's reply says plan mode needs approval first).
- **F5 — non-blocking.** `scripts/review.sh:121` says `--mode` is in agy 1.5.26's `--help`, but the committed `help.txt` (1.5.25) already lists it, and `tests/fixtures/agy/README.md` "Flag names" does not list `--mode` although the helper now depends on it.
- **F6 — non-blocking.** No test shows the run's `brain/` directory is removed after a SIGTERM, although the page claims it; the trap path is the one the tested endings use, so the risk is low.

`F1` and `F2` are what `/codeo:implement` fixes; `F3`-`F6` are recorded and routed with them and do not on their own send the change back. The environment-test failures above are pre-existing and not findings against this change.

No shared environment is configured; there is no `#### Environment` block. No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-08

Graded base: 47cb99866015852da008f6de30b8a6372bf188d5

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`); no `Behind:` line. `overlap.sh 324` and `overlap.sh --outside 324` printed nothing. Graded tree: `ecbb741`.

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true`; unclassified paths `.codeo/324/*` and `changelog.d/324.md`; no `deploy=` line. Diff: 16 files, +990/-19.

**Build.** The suite's `build` is `true`; exit 0.

**Tests** (`bash tests/run.sh`, 7m52s): exit 1; two files failed, every other file passed (`readme`, `inventory`, `review`, `agy-fixtures`, `review-docs` and `live-signal` among them):
- `codeo-pool.test.sh` — `t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind`
- `home-launch.test.sh` — four `t_*` cases, `sleep process(es) left behind`

Cause as in round 1: the VS Code server in this container runs `sleep 1` watcher loops and these tests count them; both fail identically on the base commit `f95d321` (round 1 ran them there). `live-signal.test.sh`, the one that failed under load in round 1, passed here.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A test against the stub shows `review.sh run` passes agy the plan mode | met | `tests/review.test.sh` `run_passes_agy_the_plan_mode`; the suite run above |
| `review.sh manifest` output and `docs/review-engine.md` name the mode | met | `manifest_and_run_name_the_mode`; the manifest example and Limits in the page; `review-docs.test.sh` `plan_mode` |
| A test with an isolated `HOME` shows the run's own `brain/<uuid>/` is gone after a successful, a failed and a timed-out run, and a pre-existing directory is still there | met | `run_removes_its_brain_directory_after_success`, `…_after_failure`, `…_after_a_helper_timeout`, `…_after_a_print_timeout`, and `…_after_a_sigterm`; `review.test.sh` exports `HOME` into its scratch directory. Finding G1 concerns a failing listing, which the criterion does not name. |
| The canary procedure and a recorded real-agy result are in the fixtures; in the recorded run nothing is written to the scratch directory, the repository or any path outside them, other than agy's own state | met — within the stated roots | `canary.sh`, `canary-result.txt` (re-recorded in implement round 2: `changed-outside-agy-state: none`, six `prompt:` lines, `excluded-roots:`); the roots are the stand-in root, `$HOME` except `~/.gemini` and `~/.vscode-server`, and `$TMPDIR`, and the run used a stand-in repository and working directory, as the README and the page say |
| `docs/review-engine.md` states what plan mode does and does not prevent, citing the recorded behaviour | met | the Limits section cites `canary-result.txt` and marks the spike-only facts as unrecorded (G3 and G4 are wording points) |
| The existing test suite, including `tests/readme.test.sh` and `tests/inventory.test.sh`, still passes | met — no test that passed on the base fails here | the suite run above: only the two files named failed, identically on the base commit |

**Documentation check.** `docs/review-engine.md` and `tests/fixtures/agy/README.md` are the pages the change moves, and both were changed. No other page quotes the manifest lines or the agy arguments (grep of `docs/` and `skills/` in round 1; the diff since touches none). A grep of the new page text for issue numbers, "now" and "no longer" found none. Round 1's F2 is fixed: the scratch paragraph now states when a concurrent same-user session can lose its directory and for how long. G3 and G4 below are wording points.

**Independent review** (`QC review:`, opus): no Critical finding; one Important, six Minor; "With fixes". In a scratch worktree it ran the new tests against the helper from before the listing guard: `run_removes_nothing_when_a_signal_arrives_before_the_listing_is_complete` fails there (`old: want [yes] got [no]`), so that test does catch the bug it targets.

**Findings**

- F1 (blocking in round 1) — fixed by `09e8e9a` and `dbe54ec`.
- F2 (blocking in round 1) — fixed by `a9e82e0`.
- F3-F6 (non-blocking in round 1) — fixed, `09e8e9a`, `dbe54ec`, `a9e82e0`.
- **G1 — blocking, `/codeo:implement`'s.** `scripts/review.sh:456-459` (with `list_brain` at 289-297): `list_brain > "$brain_before" 2> /dev/null || true` is followed by `brain_listed=1`, so the flag is set whether or not the listing succeeded; and `list_brain` ends in `| LC_ALL=C sort || true` with a `$(basename …)` fork per directory. A listing that fails part-way (a write error on `$TMPDIR`, `sort` failing, a `basename` fork failing) leaves `brain_before` short or empty while `brain_listed` is 1. Every already-existing uuid directory then looks new, and a run that ends without an answer naming a new id (failure, timeout, signal: the common failure paths) removes them all, including other sessions' state that the issue says stays. Root cause: round 1's fix guarded the signal path but not a failing listing; the `|| true` hides the status the guard needs. Needed: `list_brain` propagates failure (no inner `|| true`; parameter expansion instead of `basename`), `brain_listed=1` only when the listing succeeded, and a test showing that a failing listing removes nothing.
- **G2 — non-blocking.** `tests/review.test.sh` `run_removes_its_brain_directory_after_a_helper_timeout` and `run_removes_every_new_directory_when_there_is_no_answer` use a 1 s timeout with grace 0 and assert only that directories are absent; if the stub is killed before its `mkdir` on a loaded machine they pass without testing anything. They should assert the stub created the directory first, as the SIGTERM case does.
- **G3 — non-blocking.** `docs/review-engine.md` Privacy: "Plan mode changes writes" implies a comparison; the recorded canary ran plan mode only and the contrast with `--mode auto` comes from the unrecorded spike. Say "in the recorded plan-mode runs agy wrote nothing under the canary's roots" or cite the spike.
- **G4 — non-blocking.** `docs/review-engine.md` Limits attributes "a plan file per run is written under `brain/`" to the canary; `canary-result.txt` records that brain directories were created, not their contents.
- **G5 — non-blocking.** `canary.sh` cleanup removes every new `brain/` directory and `conversations/*.db` file, including a concurrent agy session's; the README does not warn of it as the page does for the helper.
- **G6 — non-blocking.** `list_brain` and `remove_run_state` fork `basename` and `grep` per directory; with thousands of directories the cleanup, signal path included, takes seconds. Fixing G1 with parameter expansion fixes this too.

`G1` is what `/codeo:implement` fixes; `G2`-`G6` are recorded and routed with it and do not on their own send the change back. The two environment-test failures above are pre-existing and not findings against this change.

No shared environment is configured; there is no `#### Environment` block. No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-09

Graded base: 47cb99866015852da008f6de30b8a6372bf188d5

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`); no `Behind:` line. `overlap.sh 324` and `overlap.sh --outside 324` printed nothing. Graded tree: `e31f59c`.

**Scope** (`scope.sh origin/main HEAD`): `suite.shell=true`; unclassified paths `.codeo/324/*` and `changelog.d/324.md`; no `deploy=` line. Diff: 16 files, +1090/-19.

**Build.** The suite's `build` is `true`; exit 0.

**Tests** (`bash tests/run.sh`): exit 1; two files failed, every other file passed (`readme`, `inventory`, `review`, `agy-fixtures`, `review-docs` and `live-signal` among them):
- `codeo-pool.test.sh` — `t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind`
- `home-launch.test.sh` — four `t_*` cases, `sleep process(es) left behind`

Cause as in rounds 1 and 2: the VS Code server in this container runs `sleep 1` watcher loops and these tests count them; both fail identically on the base commit `f95d321`. Neither file is touched by this change.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A test against the stub shows `review.sh run` passes agy the plan mode | met | `tests/review.test.sh` `run_passes_agy_the_plan_mode`; the reviewer removed `--mode plan` and the test failed |
| `review.sh manifest` output and `docs/review-engine.md` name the mode | met | `manifest_and_run_name_the_mode`; the page's manifest example and Limits; `review-docs.test.sh` `plan_mode` |
| A test with an isolated `HOME` shows the run's own `brain/<uuid>/` is gone after a successful, a failed and a timed-out run, and a pre-existing directory is still there | met | `run_removes_its_brain_directory_after_success`, `…_after_failure`, `…_after_a_helper_timeout` (now asserting the stub made its directory), `…_after_a_print_timeout`, `…_after_a_sigterm`; the reviewer removed the cleanup call and the success, failure and both timeout tests failed |
| The canary procedure and a recorded real-agy result are in the fixtures; in the recorded run nothing is written to the scratch directory, the repository or any path outside them, other than agy's own state | met — within the stated roots | `canary.sh`, `canary-result.txt` (`changed-outside-agy-state: none`, six `prompt:` lines, `excluded-roots:`); unchanged since implement round 2; see H4 for what the scan does not see |
| `docs/review-engine.md` states what plan mode does and does not prevent, citing the recorded behaviour | met | the Limits section cites `canary-result.txt` and separates the spike-only facts; H3 is a wording point |
| The existing test suite, including `tests/readme.test.sh` and `tests/inventory.test.sh`, still passes | met — no test that passed on the base fails here | the suite run above: only the two files named failed, identically on the base commit |

**Documentation check.** `docs/review-engine.md` and `tests/fixtures/agy/README.md` are the pages the change moves, and both were changed. No other page quotes the manifest lines or the agy arguments. A grep of this round's added page text for issue numbers, "now" and "no longer" found none. Round 2's G2-G6 are addressed in `b6c828a`; H3 and H6 are wording points.

**Independent review** (`QC review:`, opus): no Critical or Important finding; five Minor; "Ready". In a scratch worktree it broke the helper five ways: without the `brain_listed` gate, the listing-fails and signal-mid-listing tests fail; without `--mode plan`, `run_passes_agy_the_plan_mode` fails; without the preference for the answer's id, `run_keeps_another_sessions_directory…` fails; without the `remove_run_state` call, five tests fail; without the uuid filter in `list_brain`, no test fails (H1).

**Findings**

- F1, F2 (blocking in round 1) — fixed by `09e8e9a` and `a9e82e0`.
- G1 (blocking in round 2) — fixed by `b6c828a`: `list_brain` propagates failure, `brain_listed=1` is set only when the listing succeeded, and `run_removes_nothing_when_the_before_listing_fails` fails on the old script. The reviewer removed the gate and that test and the signal test both failed.
- **H1 — non-blocking, `/codeo:implement`'s.** `scripts/review.sh:296`: no test shows the uuid filter in `list_brain` does anything; dropping it leaves every test green. The no-answer case should create a new non-uuid directory and assert it survives.
- **H2 — non-blocking.** `scripts/review.sh:316-329`: two `review.sh run` calls at once under one `HOME` can remove each other's live directory when one ends without an answer. The page discloses this for concurrent sessions, so it is a documented trade-off.
- **H3 — non-blocking.** `docs/review-engine.md:71` states as fact that plan mode writes a plan file per run under `brain/<id>/`; the record shows only that directories are created (the Limits section says so), and "every ending the helper can handle" does not cover a descendant that outlives the group kill, which the page admits elsewhere.
- **H4 — non-blocking.** `canary.sh:299-303` looks only for regular files and symlinks newer than a stamp, so an empty directory or a deletion (other than the two checksummed files) goes unseen, and the real checkout is never scanned, only the stand-in `repo/`. The README states the roots but not these two limits.
- **H5 — non-blocking.** `canary.sh:221-222, 245-246`: a failed `ls` is swallowed and the listing treated as complete, the pattern fixed in the helper by G1. Run alone it needs a failing `ls` on the before-listing only; the README already says to run it with no other agy session.
- **H6 — non-blocking.** `tests/fixtures/agy/README.md`: the canary paragraph says its cleanup removes what "its runs created (new against a listing taken before)" and, in the next sentence, that it removes every new directory including a concurrent session's; the two should be one statement.

None of H1-H6 blocks the merge; they are recorded and routed to `/codeo:implement`'s next round or `/codeo:triage`. The two environment-test failures above are pre-existing and not findings against this change.

No shared environment is configured; there is no `#### Environment` block, and no lease to release. No issue was filed by this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-08 — qc round 1: back to implement, F1-F2 blocking · cost: codeo 1.1.0 · 14m · opus-5-5 340k in + 1.8M cached / 15k out · sonnet-5-5 38k in + 1.7M cached / 7k out
- 2026-12-08 — qc round 2: back to implement, G1 blocking · cost: codeo 1.1.0 · 9m · opus-5-5 409k in + 1.6M cached / 17k out · sonnet-5-5 31k in + 2.5M cached / 5k out
- 2026-12-09 — qc round 3: clear, H1-H6 non-blocking · cost: codeo 1.1.0 · 8m · opus-5-5 198k in + 1.5M cached / 13k out · sonnet-5-5 124k in + 316k cached / 3k out

# Issue #324 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 |
| Branch | `feat/324-run-agy-s-reviews-plan` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 is written. One finding blocks: a signal that arrives while the helper is writing its `brain/` listing can make the cleanup delete every uuid-named `brain/` directory, the user's other sessions' included. The documentation also says a narrower thing than the code does about when a concurrent session can lose its directory. The change goes back to `/codeo:implement`. Nothing is open.

## Questions

None.

## Notes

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

## Log

- 2026-12-08 — qc round 1: back to implement, F1-F2 blocking · cost: codeo 1.1.0 · 14m · opus-5-5 340k in + 1.8M cached / 15k out · sonnet-5-5 38k in + 1.7M cached / 7k out

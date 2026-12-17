# Issue #457 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/457 |
| Branch | `feat/457-add-codeo-gate-local-serialized` |
| Updated | 2026-12-17 |

## Where this stands

Round 3 is written and the verdict is clear: no blocking finding. Round 2's F5 is fixed and verified. Non-blocking findings N19-N27 are recorded for triage. Nothing is open.

## Questions

### Q1 — #463 also edits `docs/skills.md`. Proceed alongside it?

**Why it matters:** `overlap.sh 457` printed `463	docs/skills.md` and `463	glob:docs/skills.md`. #463 is on branch `feat/463-make-clock-performance-token-output`, assignee kbajpai, step `qc` (its round 2 went back to `/codeo:plan`). Its footprint already records `beside #457 — docs/skills.md; only the clock clause in five Writes bullets is reworded (Q5)`. This branch changes one paragraph of `docs/skills.md`: the `doctor` section's "The script runs twenty-one checks…" paragraph, which adds the conditional `gate` row. #463 rewords the clock clause in the skills' *Writes* bullets. These are different lines, so a textual conflict is unlikely, and whichever branch merges second takes the other's text through its sync with `main`.
**Options:**
- **(a) Proceed and coordinate (recommended).** Grade as is. If #463 merges first, the next sync brings its lines in and the `doctor` paragraph stays this branch's.
- **(b) Sequence after #463.** Wait for #463 to merge, then re-run `/codeo:qc` on the synced tree.
- **(c) Re-scope.** Drop the `docs/skills.md` edit. Then `docs/skills.md` would no longer list the `gate` row the doctor prints, which would be a documentation finding of its own.

**Answer:** **(a)** — proceed and coordinate with #463.

## Notes

- Sync at the start of this pass: `sync-main: merged origin/main (1 commit(s))`, `sync-main: also changed on main: docs/configuration.md`. The merged commit is `58da6c3 feat: add a cross-cutting agy PR-diff review point to review.sh (#455) (#464)`. #455's `review.sh run pr` now exists on `main`, so the round must check `scripts/gate.sh`'s `review_pr` against the real contract, not only the stub.
- `scope.sh origin/main HEAD` printed `suite.shell=true`. No `deploy=` line was printed because no environment is configured.

## Outcome

### Round 1 — 2026-12-17

Graded base: 58da6c36877cdaa11c7dc2f5158a8fe1a25a67e3
Behind: merged 1 commit(s) from origin/main before grading

The sync merged `58da6c3 feat: add a cross-cutting agy PR-diff review point to review.sh (#455) (#464)` (`also changed on main: docs/configuration.md`). A second sync after Q1 reported `the branch already contains origin/main`.

**Overlap.** `overlap.sh 457` printed `463 docs/skills.md` (and `glob:docs/skills.md`); raised as Q1, answered (a) proceed and coordinate. `overlap.sh --outside 457` printed nothing: the branch changed no file outside its footprint.

**Scope.** `scope.sh origin/main HEAD` printed `suite.shell=true` (unclassified paths: the three `.codeo/457` dossiers, `README.md`, `changelog.d/457.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`). No environment is configured, so there is no `deploy=` line and no environment evidence.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suites.** `bash tests/run.sh` (the whole `shell` suite) exited 1:

```
=== FAIL: gate-mac.test.sh
FAIL: t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac — after a suite failure with the mac running: no remote dirs: want [] got [codeo-gate.XZUnT9]
=== FAIL: gnu-free-release.test.sh
FAIL tests/release.test.sh exited 1 under BSD-style tools: FAIL: accepts_pin_agreeing_with_version — no disagreement: unwanted substring [disagree] in [changelog: fragments disagree on Config schema: #455 says unchanged, #457 says 1 (adds the optional gate.* keys)]
=== FAIL: release.test.sh
FAIL: accepts_pin_agreeing_with_version — no disagreement: unwanted substring [disagree] in [changelog: fragments disagree on Config schema: #455 says unchanged, #457 says 1 (adds the optional gate.* keys)]
FAIL: accepts_pin_agreeing_with_version — rc: want [0] got [1]
FAIL: prepare_can_cut_the_next_release — rc first: want [0] got [1]
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: gate-mac.test.sh gnu-free-release.test.sh release.test.sh review.test.sh
```

- `release.test.sh` and `gnu-free-release.test.sh` fail because of this change: F4 below.
- `gate-mac.test.sh` failed only in this load run. `bash tests/gate-mac.test.sh` alone printed `all cases passed` three times, and the reviewer's `bash tests/run.sh '^gate'` passed. It is a timing-sensitive case (non-blocking N1).
- `review.test.sh` fails on the `rm` shim case: environmental, the shim execs the harness's rm guard; the same failure is expected on `main`. Not a finding.
- `doctor.test.sh` passed in this run.
- `bash tools/shellcheck.sh`: exit 0, no output. `bash scripts/containers.sh --check`: exit 0, every file `ok`. `bash tools/man-embed.sh --check`: exit 0.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `run <PR#> --dry-run`: disposable trial merge, `qc-verdict.sh` from origin/main, `containers.sh --check`, shellcheck, `tests/run.sh`, SSH `mac-check.sh`, cleans up, no merge | `t_dry_run_builds_the_trial_merge_and_cleans_up`, `t_dry_run_green_runs_the_gates_in_order`, `t_dry_run_never_merges_or_comments`, `t_a_pr_cannot_replace_the_qc_verdict_script` (tests/gate.test.sh); `run_gates` in `scripts/gate.sh`; F3 is a defect inside the shellcheck step | met, except F3 |
| 2 | `run <PR#>` merges on green with `--match-head-commit`, posts proof, refuses when the head changed | `t_green_run_merges_with_match_head_commit`, `t_head_moved_during_validation_exit_3`, `t_origin_main_moved_during_validation_exit_3`, `t_github_reports_a_head_mismatch_exit_3` | met |
| 3 | Any gate failure or conflict: label removed, summary posted, `main` untouched, temp worktrees (Linux and Mac) cleaned, non-zero exit | `t_trial_merge_conflict_exit_1_and_main_untouched`, `t_conflict_now_removes_the_label_and_comments`, `t_qc_verdict_failure_stops_the_rest`, `t_suite_failure`, `t_the_local_bundle_is_removed_on_every_path`, `t_mac_temp_files_removed_after_term`; but a PR-caused `shellcheck` exit 2 is exit 4 with the label kept and no comment (F3) | not met for one input class (F3) |
| 4 | Concurrent invocations serialize via the lock | `t_second_run_is_busy_75`, `t_busy_run_leaves_the_holders_run_file_alone`, `t_next_busy_75`, `t_lock_info_written_after_the_lock_and_removed_on_exit` | met (per clone; N3) |
| 5 | Mac dispatch runs only `tests/mac-check.sh`, cleans up, honours `required` / `advisory` / `off` | `t_mac_required_pass`, `t_mac_required_failure_exit_1`, `t_mac_advisory_failure_is_noted_and_merges`, `t_mac_off_makes_no_ssh_call`, `t_the_bundle_is_complete`, `t_gate_mac_runs_standalone_with_the_stream_as_the_mac_gets_it` | met |
| 6 | `gate.mode: "local"` documented and supported by `doctor.sh` | `doctor_gate_local_skips_the_ruleset_reads`, `doctor_gate_row_ok`, `doctor_gate_row_invalid_mode_fails` (tests/doctor.test.sh); `docs/gate.md`, `docs/configuration.md`, `docs/skills.md` | met |
| 7 | Tests cover the listed cases; `bash tests/run.sh` and `tools/shellcheck.sh` pass | every listed case has a test (conflict, `qc-verdict` failure, suite failure, head race, lock contention, Mac required and advisory, doctor local); `tools/shellcheck.sh` passes; `bash tests/run.sh` does not (the `release.test.sh` pair above, F4) | not met (F4) |

**Documentation.** The pages the plan named are all present and written in the present tense without issue numbers. Two sentences in `docs/gate.md` say something untrue: line 108 says `review.sh` is the gatekeeper's own copy, "never the pull request's", while its settings come from the PR (F1); line 48 says `--match-head-commit` "covers the rest" of the base-moved window, but it pins only the PR head (N2). `docs/gate.md:57` says `tar` is needed only for the Mac gate while the doctor row and `docs/configuration.md` require it always (N8).

#### Review

The independent review is Claude's, on opus. It judged the diff against the criteria and read the #455 `review.sh run pr` that arrived with the sync: the arguments, the findings shape, the severity vocabulary, the empty-diff behaviour and the exit statuses match what `review_pr` expects (`run pr --base <BASE_SHA>` with cwd the trial worktree; `blocking` / `non-blocking`; exit 0 with `findings: []`; 1, 2 and 10-15 are no verdict). The reviewer ran `bash tests/run.sh '^gate'` (passed) and `bash tools/shellcheck.sh` (passed). Its verdict, quoted in plain text: not ready to merge as it stands, no Critical defect.

#### Findings

**Blocking** (all `/codeo:implement`'s: the code does not do what the plan and the docs say, or a later merge to `main` exposed it; each fix is small).

- **F1 — blocking — the required agy review reads the pull request's own `.codeo/config.json`.** `scripts/gate.sh:666-667` runs the gatekeeper's `review.sh run pr --base <sha>` with cwd the trial worktree, but `lib/env.sh:88-89` recomputes `CODEO_PROJECT_ROOT` and `CODEO_STATE_DIR` from the cwd every time, so `env -u CODEO_PROJECT_ROOT` changes nothing. The PR therefore controls `review.agy.command` (a relative path resolves against the cwd, so it can be a script in the PR), the model, the timeout and `plansDir`. A PR can make `gate.prReview: required` pass with a stub that prints `{"summary":"","findings":[]}`, or hide paths from the reviewed diff. The test stub in `tests/fixtures/gate-lib.sh:221-244` ignores config, so nothing catches it, and `docs/gate.md:108` is untrue. Fix: run `review.sh` so it reads the gatekeeper's configuration (the checkout the gate runs in, or the `main-<sha>` worktree) while the diff comes from the trial worktree, which needs an explicit root `review.sh` honours, or else make `docs/gate.md` state that the trial's `review.agy.*` settings apply, which defeats "required". Add a test whose PR config names a different `review.agy.command`. source: claude
- **F2 — blocking — a missing or invalid `.codeo/config.json`, or a run outside a git repository, exits 1 with no message.** `scripts/gate.sh:57` runs `_codeo_config_file > /dev/null 2>&1 || die …` in the current shell, so `codeo_die`'s own `exit 1` fires with stderr discarded and the `die` never runs. Reproduced here: in a freshly `git init`ed directory `bash scripts/gate.sh settings` printed nothing and exited 1. Exit 1 is documented as "a gate failed or the trial merge conflicted" (`docs/gate.md`, the host help, the man page); a missing prerequisite is documented as exit 2, and every message is documented to start `codeo gate: `. A timer with a wrong `WorkingDirectory` therefore fails silently as a "gate failure". Fix: test the config file in a way that cannot exit the shell (a subshell, or `[[ -f ... ]]` on the path it resolves), print the `codeo gate: ` line and exit 2; add tests for no `.codeo`, an invalid config and no git repository. source: claude
- **F3 — blocking — a PR-caused `tools/shellcheck.sh` exit 2 is reported as "shellcheck is not installed" and blocks the queue.** `scripts/gate.sh:611-614` turns any exit 2 into exit 4 (label kept, no comment). `tools/shellcheck.sh` passes shellcheck's status through, and shellcheck exits 2 for a file it cannot open: a PR that tracks a dangling `*.sh` symlink, or deletes every script (so the scope is empty), produces it. That is a failure of the PR, so criterion 3 requires the label removed and a failure summary; instead the PR stays first in the queue and `watch` retries it every interval. Fix: check `command -v shellcheck` in the gatekeeper (a missing tool is exit 4) and treat the trial's exit 2 as a gate failure; add a test with a dangling symlink in the PR. source: claude
- **F4 — blocking — `changelog.d/457.md` disagrees with `changelog.d/455.md` on `Config schema`, and `bash tests/run.sh` fails.** `tools/changelog.sh` requires every fragment to give the same `Config schema:` value; #455's merge brought `Config schema: unchanged`, and this branch says `1 (adds the optional gate.* keys)`. The tool prints `changelog: fragments disagree on Config schema: #455 says unchanged, #457 says 1 (adds the optional gate.* keys)`, and `release.test.sh` and `gnu-free-release.test.sh` fail on it (`accepts_pin_agreeing_with_version`, `prepare_can_cut_the_next_release`). The schema number does not change (`CODEO_SCHEMA=1`; the keys are optional), so the fragment should say `Config schema: unchanged`, with the new keys in a bullet. Criterion 7 requires `bash tests/run.sh` to pass. source: claude

**Non-blocking** (recorded and routed; none sends the change back on its own).

- N1 — non-blocking — `t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac` failed once under the load of the whole suite (`no remote dirs: want [] got [codeo-gate.XZUnT9]`) and passed three times alone: the remote directory is removed asynchronously by the remote trap, and the test asserts at once. Poll for it with a bound. Route: `/codeo:implement`, with the F1-F4 round.
- N2 — non-blocking — `docs/gate.md:48` says `--match-head-commit` "covers the rest" of the base-moved window; it pins only the PR head, so `origin/main` moving between `recheck_moved` and the merge squashes onto an unvalidated base (documented elsewhere as accepted). Reword.
- N3 — non-blocking — the lock lives under `git rev-parse --git-common-dir`, so it serializes only within one clone; `docs/gate.md:25` ("never validated against the same origin/main at once") holds per clone. Say so.
- N4 — non-blocking — a PR's own `mac-check` exiting 3, 124 or 255 reads as infrastructure (exit 4, label kept, head-of-line blocking), and the gatekeeper's own `timeout -k` KILL (137) reads as a PR failure. Documented codes, ambiguous causes; a follow-up.
- N5 — non-blocking — if `gh pr edit --remove-label` fails and the comment succeeds, `next` exits 1, `watch` does not nap after 1, and picks the same still-labelled PR again, posting a failure comment every few seconds on a fast failure. Nap after 1 when the label could not be removed, or stop after one comment per head. Follow-up.
- N6 — non-blocking — the doctor `gate` row does not probe `setsid --wait` (it says `ok` where `gate.sh` refuses with exit 2) and fails a missing `tar` even with `gate.macMode` off, while `docs/gate.md:57` says `tar` is Mac-only. Make the three places agree.
- N7 — non-blocking — `scripts/gate.sh:315` prints a multi-line `FAIL_TEXT` under one `codeo gate: ` prefix, and `gate.sh:576` copies the tail of `mac.log` to stderr without the control-character strip `gate_fail` applies.
- N8 — non-blocking — the 60000-byte cut in `gate_compose_comment` can split a multibyte character.
- N9 — non-blocking — the man page and host help say "the latest main of origin" where the gate uses the configured base branch, and `status` is described as printing settings and the lock holder while it also lists the queue.
- N10 — non-blocking — the host command exits 1 both for "plugin not found" and for "a gate failed", so a timer cannot tell them apart.
- N11 — non-blocking — the `tests/doctor.test.sh` shared `GIT_CONFIG_GLOBAL` flake predates this change (commit `254a5935`); file it with `/codeo:issue` from a checkout that allows it.

**Declined to judge** (the reviewer set these aside as outside the criteria): the trust model (a writer's PR runs `tests/run.sh` with the gatekeeper's credentials, accepted by design); the gate assumes this repository's layout (`scripts/qc-verdict.sh`, `tools/shellcheck.sh`, `tests/run.sh`); `--delete-branch` under `--repo` not verified offline; head-of-line blocking on exit 2, 3 and 4 (documented); the systemd example's `PATH`; template and manifest line-count numbers; `review.sh`'s own timeout against the 3-second TERM-to-KILL escalation; hooks from the gatekeeper's git config; bot authors fail closed; `(#457)` suffixes in the changelog fragment follow `changelog.d/455.md`. Not verified by any test: a real Mac under zsh and a dropped ssh connection (the docs say so).

No issue was filed from this pass (N11 is a note for `/codeo:triage`: file a separate issue for the `tests/doctor.test.sh` flake).

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-17

Graded base: 58da6c36877cdaa11c7dc2f5158a8fe1a25a67e3

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so no `Behind:` line. `overlap.sh 457` printed nothing (exit 0), and `overlap.sh --outside 457` printed nothing: the branch changed no file outside its footprint (plan.md has only Round 1). Q1 (#463) stands answered (a). `scope.sh origin/main HEAD` printed `suite.shell=true`, with the same unclassified paths as round 1; no environment is configured, so there is no `deploy=` line and no environment evidence. The graded tree is `d513cdf`.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suites.** `bash tests/run.sh` exited 1, with two failing files:

```
=== FAIL: doctor.test.sh
FAIL: expected exit 0 without a codename, got 1      (doctor's own output: "fail git-identity: user.name is not set")
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
failed: doctor.test.sh review.test.sh
```

- Neither failure is this change's. `review.test.sh`'s case is the `rm`-shim versus the harness's rm guard (environmental, as in round 1). `doctor.test.sh` fails because this container has no global `git user.name` and the test writes the shared `GIT_CONFIG_GLOBAL` (since `254a5935`): pre-existing, outside the diff. Not a finding; it should become its own issue.
- Everything round 1 failed on now passes: `release.test.sh`, `gnu-free-release.test.sh` and `gate-mac.test.sh` are not in the failed list. The reviewer also ran `tests/gate.test.sh`, `tests/gate-mac.test.sh` and `tests/doctor.test.sh` (all cases passed) and `tools/shellcheck.sh` (exit 0).
- `bash tools/changelog.sh cat`-side check: both fragments say `Config schema: unchanged`.

**Round 1's blocking findings, rechecked on this tree.**
- F1 (blocking in round 1) — fixed by `501720c`: `review_prepare` makes the trial tree's `.codeo/config.json` the gatekeeper's file, in the working tree and in one extra commit, and refuses a relative `review.agy.command`; `stage_pr` excludes `.codeo`, so the extra commit changes nothing the review sees. The reviewer read it and agreed.
- F2 (blocking in round 1) — fixed by `501720c`: in a `git init` directory with no `.codeo`, `bash scripts/gate.sh settings` printed `codeo gate: no usable .codeo/config.json (is this a codeo project?)` and exited 2 (run in this pass).
- F3 (blocking in round 1) — fixed by `501720c`: the gatekeeper probes `command -v shellcheck`; a trial exit 2 is an ordinary gate failure.
- F4 (blocking in round 1) — fixed by `bff67d3`: `changelog.d/455.md` and `changelog.d/457.md` both say `Config schema: unchanged`.
- N1, N2, N3, N5, N6, N7 are fixed by `b0476da`. The reviewer's other round-1 items (N4, N8-N11) stay as recorded.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `run <PR#> --dry-run`: trial merge, `qc-verdict.sh` from origin/main, `containers.sh --check`, shellcheck, `tests/run.sh`, SSH `mac-check.sh`, cleans up, no merge | `t_dry_run_*` and `t_a_pr_cannot_replace_the_qc_verdict_script` in tests/gate.test.sh; the shellcheck-exit-2 tests added by `501720c` | met |
| 2 | `run <PR#>` merges on green with `--match-head-commit`, proof comment, refuses when the head changed | `t_green_run_merges_with_match_head_commit`, `t_head_moved_during_validation_exit_3`, `t_github_reports_a_head_mismatch_exit_3` | met |
| 3 | Any gate failure or conflict: label removed, summary posted, `main` untouched, temp worktrees (Linux and Mac) cleaned, non-zero exit | Linux side and the Mac side on normal completion: `t_trial_merge_conflict_exit_1_and_main_untouched`, `t_suite_failure`, `t_the_local_bundle_is_removed_on_every_path`. But after a Linux gate failure the gate only kills the local `ssh` (`mac_cancel`): the Mac job and its temp directory keep going (F5) | not met on the Mac cancel path (F5) |
| 4 | Concurrent invocations serialize via the lock | `t_second_run_is_busy_75`, `t_next_busy_75`, `t_lock_info_written_after_the_lock_and_removed_on_exit` | met (per clone, documented) |
| 5 | Mac dispatch runs only `tests/mac-check.sh`, cleans up its temporary directory, honours `required` / `advisory` / `off` | `t_mac_required_*`, `t_mac_advisory_failure_is_noted_and_merges`, `t_mac_off_makes_no_ssh_call`, `t_the_bundle_is_complete`; cleanup on a cancelled or killed run is F5 | met for the modes; cleanup on cancel not met (F5) |
| 6 | `gate.mode: "local"` documented and supported by `doctor.sh` | `doctor_gate_local_skips_the_ruleset_reads`, `doctor_gate_row_ok`, `doctor_gate_row_invalid_mode_fails`; `docs/gate.md`, `docs/configuration.md` | met |
| 7 | Tests cover the listed cases; `bash tests/run.sh` and `tools/shellcheck.sh` pass | all listed cases have tests; `tools/shellcheck.sh` exit 0; the two remaining `tests/run.sh` failures are environmental and pre-existing, and are not in the diff | met (the two failures predate this change and fail on `main` in this container) |

**Documentation.** The pages are present, in the present tense, with no issue numbers. Untrue text: `docs/gate.md:108` ("On every exit path, INT and TERM included, … the Mac's temporary files are removed") and the `mac_remote_cmd` comment at `scripts/gate.sh:473` ("removes it on every exit including HUP/INT/TERM (a dropped or killed connection)") both say more than the code does (F5); the same page's Mac section already hedges ("may stay until the remote job ends"). Loose wording from implement's own deferred list (N18): the exit table's row 4 says "no comment" although the stuck-label case posts one, and line 108 says "never read for a setting" and "three gates" before listing four.

#### Review

Claude's independent review (opus, criteria only; no agy cue). Strengths it found: the trust boundary (`pr_trust`, the fetched head compared with the API's), the merge safety, the locking and cleanup, the neutralised comment text, and tests that assert real behaviour. It found no Critical defect; Important 1 and 2 and Minor 3-8 are classified below. The reviewer's overall verdict, quoted in plain text: with fixes.

#### Findings

- **F5 — blocking — `/codeo:implement`'s.** Cancelling or interrupting a run does not stop the Mac job, so the Mac's temporary directory stays and the next queued PR can start a second `mac-check` while the first still runs. `ssh` has no pty, and OpenSSH's `sshd` does not signal a non-pty command when the client goes away, so `mac_cancel` (after every Linux suite failure), the gate's own TERM/INT and the 1800 s `timeout` kill only the local `ssh` (`scripts/gate.sh:472-479`, `:540-549`, `:171-184`). This breaks criterion 3 ("cleans up temp worktrees (Linux + Mac)") on the failure path, and `docs/gate.md:108` and the `mac_remote_cmd` comment say it works. The tests pass only because the stubbed remote is a descendant of the local process group (`t_mac_temp_files_removed_after_term`, `t_the_remote_command_cleans_up_when_the_connection_is_killed`). Cause: the plan chose "clean up on EXIT in the remote shell" and the code does what the plan says for a normal exit, so this is the code's (the stop signal never reaches the remote), not a plan error. The change must make a cancel really stop the remote job (a watchdog tied to the connection, or a pty) and remove its directory, or else state the limit truthfully and keep Mac runs from overlapping (a Mac-side lock); the two tests must model a real dropped connection; both untrue sentences must be corrected.
- **N12 — non-blocking — `/codeo:implement`'s.** A refused PR (draft, fork, non-writer author) that carries the queue label is the oldest in the queue forever: `next` exits 2 on it every interval, keeps the label and posts no comment, so it blocks every PR behind it, while `docs/gate.md` says it "delays" them (`scripts/gate.sh:385-400`, `:951-973`). Skip refused PRs or remove the label with a comment; at least say it blocks until the label is removed.
- **N13 — non-blocking — `/codeo:implement`'s (round 1's N4, still open).** `gate-mac.sh` passes `tests/mac-check.sh`'s own exit status through, so a PR's script exiting 3, 124 or 255 is read as infrastructure (exit 4, label kept, no comment, retried forever) (`scripts/gate.sh:566-570`).
- **N14 — non-blocking — `/codeo:implement`'s.** `gh pr list` returns at most 30 pull requests, newest first, so with more than 30 labelled the oldest are starved and `status` under-reports (`scripts/gate.sh:932`); pass `--limit`.
- **N15 — non-blocking — `/codeo:implement`'s.** If `gh pr merge` merges and then fails (deleting the branch, say), the gate exits 4 with no proof comment although the PR is merged (`scripts/gate.sh:812-825`); re-read the state after a failed call.
- **N16 — non-blocking — `/codeo:implement`'s.** The host `gate` help lists the exit-4 causes incompletely (the merge call failing, a Mac without bash 4.3, a label that could not be removed) and omits `settings` from "works without it" (`templates/containers/.devcontainer/codeo`, and its rendered copy). Regenerate in order if touched.
- **N17 — non-blocking — `/codeo:implement`'s.** A PR whose head or base keeps moving gets a fresh "will be re-validated" comment on every `watch` cycle (`scripts/gate.sh:801-808`); post it once per head/base pair.
- **N18 — non-blocking — `/codeo:implement`'s.** The two wording slips in `docs/gate.md` named above (row 4 and line 108), carried over from round 1's dossier.
- Not findings: the doctor's `gate.mode: local` handling skips all seven ruleset rows, `ruleset-claims` and `ruleset-tags` included, which is plan Q8's decision; and the reviewer's "declined to judge" list (per-clone locking, the documented trust model, the base-moving window, no Linux time limit, dry-run writes nothing) is accepted as documented behaviour. A PR's `.gitattributes` could still shape `review.sh`'s `stage_pr` input (#455's code, pre-existing): worth its own issue; none was filed because the role check allows `/codeo:issue` here only from the engineer's choice. The `tests/doctor.test.sh` shared `GIT_CONFIG_GLOBAL` flake is likewise a separate issue to file with `/codeo:issue`.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-17

Graded base: a6a43ac0993638a40f40cfeb52ee96c11eadf26f

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, so there is no `Behind:` line (the implement round already merged #463, `363850e`, and resolved its conflict in `tests/readme.test.sh`; the gate keys stay before #463's clock keys in `docs/configuration.md`, `lib/config-keys.tsv`, `lib/env.sh` and `tests/readme.test.sh`). `overlap.sh 457` printed nothing (exit 0); `overlap.sh --outside 457` printed nothing: no file outside the footprint. Q1 (#463) stands answered (a). `scope.sh origin/main HEAD` printed `suite.shell=true` for the same unclassified paths as before; no environment is configured, so there is no `deploy=` line and no environment evidence. The graded tree is `9df14bb`.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suites.** `bash tests/run.sh` (the whole `shell` suite) exited 1 with one failing file:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
failed: review.test.sh
```

That case is environmental: the test's `rm` shim execs the harness's rm guard, so it fails on `main` in this container too (round 1 and 2 recorded it). It is not in the diff and not a finding. Everything else passed, `doctor.test.sh`, `release.test.sh`, `gnu-free-release.test.sh`, `gate.test.sh` and `gate-mac.test.sh` included. The reviewer separately ran `tests/gate.test.sh`, `tests/gate-mac.test.sh` and `tests/doctor.test.sh` (all cases passed) and `tools/shellcheck.sh` (exit 0). `tools/shellcheck.sh`, `containers.sh --check` and `man-embed.sh --check` were run by the implement round and re-checked by the reviewer's shellcheck run; the full suite includes the `codeo-help`, `manpage`, `codeo-command` and `readme` tests, which passed.

**Round 2's finding, rechecked.** F5 (blocking in round 2) — fixed by `5c2c3e6`: the stream is sent with its byte count first, the remote reads exactly that many bytes (`head -c "$n" | tar -x`), a watchdog reads the rest of stdin and TERMs the remote shell at EOF, the local feeder holds stdin open until `ssh` returns. The remote one-liner is `mac_remote_cmd` at `scripts/gate.sh:482-492`; the tests stub a remote in its own session that is sent no signal. The reviewer read the one-liner for zsh-isms and found none; `docs/gate.md` states that the Mac path has not run on a real Mac. N12-N16 and N18 (non-blocking in round 2) are fixed by `ec830f4`, `f40b485` and `eecebab`.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `run <PR#> --dry-run`: trial merge, `qc-verdict.sh` from origin/main, `containers.sh --check`, shellcheck, `tests/run.sh`, SSH `mac-check.sh`, cleans up, no merge | `run_gates` in `scripts/gate.sh`; `t_dry_run_*`, `t_a_pr_cannot_replace_the_qc_verdict_script` in `tests/gate.test.sh` | met |
| 2 | `run <PR#>` merges on green with `--match-head-commit`, proof comment, refuses when the head changed | `t_green_run_merges_with_match_head_commit`, `t_head_moved_during_validation_exit_3`, `t_github_reports_a_head_mismatch_exit_3` | met |
| 3 | Any gate failure or conflict: label removed, summary posted, `main` untouched, temp worktrees (Linux and Mac) cleaned, non-zero exit | `t_trial_merge_conflict_exit_1_and_main_untouched`, `t_suite_failure`, the shellcheck-exit-2 tests; Mac cleanup on a cancel, a gate TERM and a closed stdin in `tests/gate-mac.test.sh` (stub remote in its own session, no signal sent) | met |
| 4 | Concurrent invocations serialize via the lock | `t_second_run_is_busy_75`, `t_next_busy_75`, `t_lock_info_written_after_the_lock_and_removed_on_exit` | met (per clone, documented) |
| 5 | Mac dispatch runs only `tests/mac-check.sh`, cleans up, honours `required` / `advisory` / `off` | `t_mac_required_*`, `t_mac_advisory_failure_is_noted_and_merges`, `t_mac_off_makes_no_ssh_call`, `t_the_bundle_is_complete`, the cancel tests above | met |
| 6 | `gate.mode: "local"` documented and supported by `doctor.sh` | `doctor_gate_local_skips_the_ruleset_reads`, `doctor_gate_row_ok`, `doctor_gate_row_invalid_mode_fails`; `docs/gate.md`, `docs/configuration.md` | met |
| 7 | Tests cover the listed cases; `bash tests/run.sh` and `tools/shellcheck.sh` pass | every listed case has a test; `tools/shellcheck.sh` exit 0; the one `tests/run.sh` failure is the environmental `review.test.sh` case that is not in this diff and fails on `main` here | met |

**Documentation.** The pages are present, present-tense, with no issue numbers. Untrue or stale text is recorded as N19 and N20 below; nothing else was found.

#### Review

Claude's independent review (opus, criteria only; no agy cue). Strengths it found: the trust boundary; the Mac dispatch (POSIX one-liner, byte-count framing, the stdin-EOF watchdog, no hang on a normal finish, the EXIT trap); locking and cleanup; the merge path; and tests that exercise real behaviour (99 cases in `gate.test.sh`). No Critical defect. Its verdict, quoted in plain text: with fixes (two Important, both classified non-blocking below).

#### Findings

- **N19 — non-blocking — `/codeo:implement`'s.** The gate assumes codeo's own repository layout: `scripts/qc-verdict.sh`, `scripts/containers.sh`, `tools/shellcheck.sh`, `tests/run.sh` and `tests/mac-check.sh` are fixed paths (`scripts/gate.sh:636-653`). The issue names exactly these scripts and the repository the gate is for is codeo's, so the criteria are met; but in a project without them the first gate exits 127, which is an ordinary failure: every queued PR would lose its label and get a misleading comment. Refuse up front with exit 2 and a clear message when they are missing, or say in `docs/gate.md`, `docs/configuration.md` and the host help that the gate runs codeo's own layout.
- **N20 — non-blocking — `/codeo:implement`'s.** `docs/configuration.md:106` (the `gate.queueLabel` row) and `docs/troubleshooting.md:420` (the **gate.** entry) still say a pull request stuck on exit 2, 3 or 4 delays the ones behind it; `next` now skips refused (exit 2) PRs, as `docs/gate.md` "The queue" says. Change "2, 3 or 4" to "3 or 4" and say refused PRs are skipped.
- **N21 — non-blocking — `/codeo:implement`'s.** `scripts/gate.sh --help` still prints a planning note, "validate one PR (the later tasks add the gates)" (`scripts/gate.sh:5`; also the comments at `:23` and `:445`).
- **N22 — non-blocking — `/codeo:implement`'s.** In `next`, a gh or network failure on the permission read is a refusal (`scripts/gate.sh:394-395` with `queued_pr`), so the oldest queued PR is skipped and a younger one can be merged ahead of it; make a failed read an infrastructure result (exit 4) so `next` waits.
- **N23 — non-blocking — `/codeo:implement`'s.** A remote run ended by a signal from the Mac's side (a shutdown, an sshd restart) exits 143 and is read as the pull request's failure under `required` (`mac_wait`, `scripts/gate.sh:591-595`); the docs state this, so it is accepted behaviour, noted for the record.
- **N24 — non-blocking — `/codeo:implement`'s.** Small gaps in the remote job's lifecycle: `gate-mac.sh:60-63` installs its HUP/INT/TERM trap only after `mac-check.sh` starts, and a TERM during `git fetch`/`checkout` leaves a short-lived git child; the one-liner's `exec 3<&0` leaks fd 3 into `gate-mac.sh` and the `mac-check` tree, so a daemon left behind by `mac-check` keeps the channel open until the 1800 s timeout (suggest `3<&-` on the `gate-mac.sh` call).
- **N25 — non-blocking — `/codeo:implement`'s.** A SIGKILL'd gatekeeper leaves its `setsid` children running (the lock frees at once and the next sweep removes worktrees, not processes), which contradicts "On every exit path … removed" and "stop a stuck run by hand" in `docs/gate.md`: say that stopping by hand means TERM, or record the child process-group ids and kill them in the sweep.
- **N26 — non-blocking — `/codeo:implement`'s.** `gate status` probes the lock by briefly taking it, so a `run` or `next` started at that instant can get a spurious exit 75 (`scripts/gate.sh:1131`); harmless under the documented timer (75 counts as success).
- **N27 — non-blocking — `/codeo:implement`'s.** The exit-1 row of `docs/gate.md` says the label is removed, but under a plain `run` the exit stays 1 even when `gh` could not take it off (stderr says so; the table does not). The ssh stub also never runs a zsh login shell or bsdtar; `docs/gate.md` already says the Mac path has not run on a real Mac.
- Carried over, still open and not asked for: N8-N11 from round 1, N17 from round 3's implement round (the repeated "will be re-validated" comment on a moving pull request), and the lack of a KILL escalation when a PR's `mac-check.sh` ignores TERM. Worth their own issues, to file with `/codeo:issue`: a pull request's `.gitattributes` can still shape `review.sh`'s `stage_pr` input (#455's code), and `tests/doctor.test.sh` writes the shared `GIT_CONFIG_GLOBAL` and fails in a container without a global git identity.
- No environment is configured, so no lease is held or released.

**Verdict: clear — forward to `/codeo:close`.**

## Log
- 2026-12-17 — Q1 raised (overlap with #463 on docs/skills.md) · cost: codeo 1.2.0 · 1m · opus-5-5 249k in + 1.1M cached / 3k out · time: model 0m27s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m38s · on linux-x86_64
- 2026-12-17 — qc round 1: back to /codeo:implement (4 blocking: F1-F4) · cost: codeo 1.2.0 · 32m · opus-5-5 413k in + 3.8M cached / 40k out · sonnet-5-5 64k in + 4.8M cached / 15k out · time: model 10m47s · tools 5m37s · network 0m06s · engineer 15m50s · idle 0m00s · wall 32m20s · on linux-x86_64
- 2026-12-17 — qc round 2: back to /codeo:implement (1 blocking: F5) · cost: codeo 1.2.0 · 22m · opus-5-5 310k in + 4.8M cached / 31k out · sonnet-5-5 182k in + 799k cached / 7k out  · time: model 22m05s · tools 0m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 22m14s · on linux-x86_64
- 2026-12-17 — qc round 3: clear, forward to /codeo:close (no blocking findings; N19-N27 non-blocking) · cost: codeo 1.2.0 · 17m · opus-5-5 414k in + 3.4M cached / 46k out · sonnet-5-5 33k in + 1.1M cached / 6k out  · time: model 16m39s · tools 0m06s · network 0m01s · engineer 0m00s · idle 0m00s · wall 16m46s · on linux-x86_64

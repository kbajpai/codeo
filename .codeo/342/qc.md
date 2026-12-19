# Issue #342 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 is written: the build passes, the full suite has one failure that also fails at the merge base, and all five acceptance criteria are met, but the independent review found one blocking defect in the root-run teardown (F1). Sent back to `/codeo:implement`.

## Questions

### Q1 — #362 also changes `docs/review-engine.md` and `tests/fixtures/agy/README.md`. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 342` printed four lines, all against #362:

```
362	docs/review-engine.md
362	glob:docs/review-engine.md
362	glob:tests/fixtures/agy/README.md
362	tests/fixtures/agy/README.md
```

#362 (branch `feat/362-spike-record-how-antigravity-agy`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) lists both files in its footprint. Its plan already records `sequenced: beside #342 — tests/fixtures/agy/** (README.md rows) (Q7); beside #342 — docs/review-engine.md (one sentence in Deferred work) (Q8)`. It has changed nothing on these files yet; its branch only holds its plan. This branch changes `docs/review-engine.md` in many places (banner, Contents, a new "The boundary" section, the scratch paragraph, Limits, Deferred work) and adds rows and a note to `tests/fixtures/agy/README.md`. Whichever merges second resolves the conflict in Deferred work and in the README's result-file list.
**Options:**
- *proceed and coordinate* (recommended): #362 has already planned to sit beside this branch, and its changes to both files are small (one Deferred-work sentence, README rows). This branch merges first, and #362 merges `main` in and resolves at its own `/codeo:implement`.
- *sequence after #362*: hold this branch until #362 merges, then merge `main` here and re-grade. #362 is still at plan, so this waits on a spike with no reason to go first.
- *re-scope*: drop this branch's edits to one of the files. The criterion on `docs/review-engine.md` Limits needs that page, so this is not a real option for it.

**Answer:**
Proceed and coordinate.

## Notes

- 2026-12-19 — `overlap.sh --outside 342` printed `tests/review-pr.test.sh` and `tests/review.test.sh`: two files outside the footprint (to be classified in the round).

## Outcome

### Round 1 — 2026-12-19

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e

Behind: merged 1 commit(s) from origin/main before grading

`sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`; `also changed on main`: `.codeo/done/428/*`, `docs/plans/2026-12-19-isolate-home-docker-config-test-428.md`, `tests/serve.test.sh` (none of them this branch's files). Re-run after Q1 was answered: `sync-main: the branch already contains origin/main`. `overlap.sh 342` raised Q1 (#362 on `docs/review-engine.md` and `tests/fixtures/agy/README.md`), answered *proceed and coordinate*, and prints nothing since. `overlap.sh --outside 342`: `tests/review-pr.test.sh`, `tests/review.test.sh` (F3).

`git diff origin/main...HEAD --stat`: 22 files, 2760 insertions, 36 deletions: `lib/agy-boundary.sh` (+441), `scripts/agy-boundary.sh` (+127), `scripts/review.sh` (67), the tests and fixtures, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/342.md`, the plan, and the dossiers.

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/342/implement.md
  .codeo/342/init.md
  .codeo/342/issue.md
  .codeo/342/plan.md
  changelog.d/342.md
suite.shell=true
```

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the whole `shell` suite; the diff changes what `review.sh` does, which criteria 3 and 4 depend on, so it ran whole):

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
exit=1
```

Every other file passed, the real-user file (`agy-boundary-real.test.sh`) and `review-boundary.test.sh` included. The one failure is not this change's: it fails the same way at the merge base (`2d92658` checked in a temporary worktree during implement, and noted in `.codeo/done/428/qc.md` at `da1848b`); Phase 1 cause, per that note: the case's `rm` shim `exec`s `$(command -v rm)`, which resolves to a session wrapper first on `PATH`. Not a finding against this diff (F5). After the run: `getent passwd | grep -c codeo-agy` printed 0, `ls /home | grep -c codeo-agy` printed 0.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met, against the engineer's Q1 rewording (the checkout, the invoking user's home and other paths the invoking user owns are denied; `/tmp`, `/var/tmp` and `/dev/shm` are probed writable and swept). As the issue text still reads ("anywhere outside the scratch directory") it is not literally true, and the rewording on #342 is still the engineer's to make | `tests/fixtures/agy/boundary-built-result.txt`: `probe-{a,b}-write-checkout`, `-write-home`, `-write-outside`, `-shell-write`, `-read-secret` all `denied \| denied`; `-write-tmp`, `-write-vartmp`, `-write-shm` `allowed`; `-sweep` `gone`; `changed-outside-scratch: none`. Real-user tests `case_cannot_write`, `case_secret_unreadable`, `case_tmp_writable_then_swept`. Two agy probes per profile (`write-home`, `shell-write`) are `inconclusive` (empty response); the mechanism probes decide |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | result file `probe-{a,b}-write-scratch: allowed`, `-scratch-readable: allowed`; `case_scratch_readable_by_invoking_user` |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, home or agy state remains | met for exit, failure, SIGTERM, SIGINT, SIGHUP and timeout; after SIGKILL the user remains until the next `boundary_up` or `agy-boundary.sh reap`, which the docs say and the plan accepted (`flock`-based reap) | `case_nothing_left_success`, `case_nothing_left_failure`, `case_nothing_left_interrupt`, `case_sigkill_then_reap`, `case_token_copied_then_gone`, `review-boundary.test.sh` `case_cleanup_every_ending`; the result file's `cleanup:` line; the post-suite `getent` count of 0 |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met (the engine's stderr names the check; no skill passes `--boundary`, as Q2 of the plan decided) | `lib/agy-boundary.sh` returns 3 with `<check> — <detail>`; `scripts/review.sh:1008` prints `codeo: agy boundary not set up: …; running copy-only`; a `case_fail_*` shim test per check and `review-boundary.test.sh` `case_fallback_*` |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | `docs/review-engine.md` "The boundary" (the network sentence) and the Limits bullet list the three as untested; `tests/review-docs.test.sh` `boundary` case pins both |

#### Documentation

Pages the diff moves: `docs/review-engine.md` (banner, Contents, "The boundary" with a sequenceDiagram and a checks table, the scratch paragraph, Limits, Deferred work), `docs/troubleshooting.md` (the fallback entry; count 47 to 48), `tests/fixtures/agy/README.md`, `changelog.d/342.md`. The check names, their order, the teardown order, the stderr strings, the token-file names and the state directory in them match the code (checked against `lib/agy-boundary.sh` and `scripts/review.sh` by the reviewer, and the manifest and fallback strings by me). A scan of the added lines for issue numbers, "now", "no longer" and "previously" found none. The project has no wiki module and no overlay rules, so the conventions are the existing pages'. The Mermaid sequenceDiagram could not be rendered here (no renderer), so it was not seen drawn: its message lines carry no `;` or `#`, which are the usual parse hazards. Two statements overstate what is built: F2.

#### Review

Dispatched on `opus` with the criteria and invariants-free requirements, never the implementer's account. Read-only, no suite, no users created.

Strengths it recorded: the state file is parsed as data and never sourced; uid and home come from passwd at teardown and `rm -rf` only aims at `/*/<user>` homes; liveness uses `flock`, with fd 9 closed for agy; the scratch directory is opened only after the last check that can fail, with modes restored; the check names, teardown order and stderr strings match code and docs; the real-user tests are meaningful.

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** `lib/agy-boundary.sh:126-135`: teardown runs root-privileged steps although the user's processes may still be alive. The kill loop (`while sudo -n pkill -KILL -u "$uid" … && ((n++ < 30))`) gives up silently after about 3 s, and steps 2 and 3 then run regardless. Step 2 is `sudo -n find "$scratch" -user "$uid" -exec chown -h <invoker> {} +`, which is handed full paths that run through directories the throwaway user owns. A surviving process (pkill collects its matches before signalling, so a child forked during the scan survives a round) can swap an intermediate directory in that path for a symlink to `/etc` after `find` listed it, and root then chowns `/etc/sudoers` or another file to the invoker: `chown -h` does not follow a final-component link but does follow intermediate ones. Confirmed by reading the code: nothing checks that the uid is empty of processes before step 2, and `-exec` (not `-execdir`) is used. The docs claim ("never follows a symlink", `docs/review-engine.md:235`) is untrue for intermediate components. Cause (Phase 1): the plan's "kill, then sweep" ordering was built as best-effort, with the 3 s cap recorded as a deferred minor; it was never made a precondition of the root steps. What must change: after the kill loop, require that `pgrep -u "$uid"` finds nothing before any root step (otherwise return 1, so the state stays for the next reap, as the failed `userdel` path already does); kill in one pass as the user where possible; use `-execdir`; and correct the doc sentence to say what is guaranteed. source: claude.
- **F2 — non-blocking, `/codeo:implement`'s (fix while the round is open).** Two doc statements say more than the code does. `docs/review-engine.md:335` ("cannot write the checkout or the invoking user's home"): the `home write refused` check probes `$HOME` itself and the world-writable scan covers the checkout only, so a world-writable file elsewhere under `$HOME` stays writable. The profile `b` bullet (about line 191) says "the checkout is unreadable" without saying that a linked worktree's shared `.git` directory and objects sit outside the checkout and stay readable. source: claude.
- **F3 — non-blocking, `/codeo:plan`'s.** The branch changed `tests/review.test.sh` and `tests/review-pr.test.sh`, outside the footprint: one expected `usage()` string each, forced by the new `--boundary` option in `review.sh`'s usage line. The code is right and the footprint left the files out. First-round plan, so not blocking by rule.
- **F4 — non-blocking, recorded, no change asked.** Reviewer minors: a hostile agy can leave a dead-uid directory under `/tmp` by moving a staged input out of scratch (the sweep's `-delete` skips a non-empty directory), and a hard link to its token copy in scratch is chowned back and survives after a SIGKILL plus reap; only `/tmp`, `/var/tmp`, `/dev/shm` are swept, not `at`/cron spools, IPC or `/var/crash`; the orphan reap in another `XDG_STATE_HOME` (documented) could kill a live run when a test runs beside it; only a uid collision is checked, not a reused gid; `review.sh`'s real path (the `9>&-` placement, signalling through root `sudo`/`runuser`) is exercised only by shims, the canary driving the CLI. source: claude.
- **F5 — non-blocking, pre-existing, out of scope.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, see above). Out-of-scope, promised for later: it is already noted in `.codeo/done/428/qc.md`; file it with `/codeo:issue` if it is not yet filed.

No issue was filed by this pass.

Declined to judge by the reviewer, for the engineer: the skill output for criterion 4 (scoped to the engine, Q2 of the plan); two concurrent profile `b` runs racing the "already active" check (documented as unsupported); the open network; the repository copy staged in scratch by `repoContext`; OAuth token rotation in the throwaway home; agy settings not copied; the CLI `session` not killing invoker-owned descendants; a corrupt state file stopping that name's reap; the 370 MB binary copy per run.

**Routing.** Back to `/codeo:implement` for F1, with F2's two doc corrections in the same round and a test that fails when a user process survives the kill (the teardown must not run a root step then). Re-run `/codeo:qc` from step 0 afterwards. The rewording of criterion 1 on #342 is still the engineer's to make before the pull request.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-19 — Q1 raised (overlap with #362) · cost: codeo 1.4.0 · 1m · opus-5-5 176k in + 1.4M cached / 3k out · time: model 0m29s · tools 0m11s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m41s · on linux-x86_64
- 2026-12-19 — round 1: back to /codeo:implement (F1 blocking) · cost: codeo 1.4.0 · 27m · opus-5-5 310k in + 3M cached / 38k out · sonnet-5-5 199k in + 2.9M cached / 12k out · time: model 7m35s · tools 12m24s · network 0m04s · engineer 7m09s · idle 0m00s · wall 27m12s · on linux-x86_64

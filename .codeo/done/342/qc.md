# Issue #342 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

Round 8 is written: clear. It grades `implement.md` round 8 (the `uid owns nothing` walk's bound raised to 300 s with the elapsed seconds in its failure line, the answer to the CI failure `/codeo:close` round 2 sent back). The engineer still rewords criteria 1 and 4 on #342 before the merge.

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

### Q2 — #495 also changes `docs/troubleshooting.md`. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 342` printed two lines, both against #495:

```
495	docs/troubleshooting.md
495	glob:docs/troubleshooting.md
```

#495 (branch `fix/495-stop-doctor-skipping-base-branch`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) lists `docs/troubleshooting.md` in its footprint. Its plan already records `sequenced: beside #342 — docs/troubleshooting.md (Q4, Q6)`, and its branch has changed nothing yet (`changed: none`). This branch changes the page in one place: it adds the entry `codeo: agy boundary not set up` (8 lines added, 2 changed), with the entry count moving from 47 to 48. Whichever merges second resolves the conflict on that page, and the entry-count guard in `tests/review-docs.test.sh`.
**Options:**
- *proceed and coordinate* (recommended): #495 has already planned to sit beside this branch, and its change to the page is its own entries. This branch merges first, and #495 merges `main` in and resolves at its own `/codeo:implement`, adjusting the entry count there.
- *sequence after #495*: hold this branch until #495 merges, then merge `main` here and re-grade. #495 is still at plan, so this waits on it for no gain.
- *re-scope*: drop this branch's troubleshooting entry. The fallback line is what a reader will search for, and the plan named the page, so this is not a real option.

**Answer:**

Proceed and coordinate. (The engineer's answer, 2026-12-19.)

### Q3 — #500 also changes `docs/troubleshooting.md`. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** after the round's sync (`sync-main: merged origin/main (2 commit(s))`, `sync-main: also changed on main: docs/troubleshooting.md`), `overlap.sh 342` printed two lines, both against #500:

```
500	docs/troubleshooting.md
500	glob:docs/troubleshooting.md
```

#500 (branch `fix/500-codeo-go-aborts-before-starting`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) lists `docs/troubleshooting.md` in its footprint. Its plan already records `sequenced: beside #342 — docs/troubleshooting.md (Q3)`, and its branch has changed only its plan file so far. This branch changes the page in one place, its own `codeo: agy boundary not set up` entry. The change main just brought in (#495, the `gate.` paragraph) merged here without a conflict. Whichever of #342 and #500 merges second resolves any conflict on that page, and the entry-count guard in `tests/review-docs.test.sh`.
**Options:**
- *proceed and coordinate* (recommended): #500 has already planned to sit beside this branch, and its change to the page is its own entry. This branch merges first, and #500 merges `main` in and resolves at its own `/codeo:implement`.
- *sequence after #500*: hold this branch until #500 merges, then merge `main` here and re-grade. #500 is still at plan, so this waits on it for no gain.
- *re-scope*: drop this branch's troubleshooting entry. The plan named the page and the fallback line is what a reader searches for, so this is not a real option.

**Answer:**

Proceed and coordinate. (The engineer's answer, 2026-12-19.)

### Q4 — #362 adds `spike-*` files under `tests/fixtures/agy/`, which this branch's footprint covers with `tests/fixtures/agy/**`. Proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 342` printed sixteen lines this round, all against #362:

```
362	glob:tests/fixtures/agy/spike-*
362	tests/fixtures/agy/spike-capture.sh
362	tests/fixtures/agy/spike-claude-result.txt
362	tests/fixtures/agy/spike-claude-sample.json
362	tests/fixtures/agy/spike-env-result.txt
362	tests/fixtures/agy/spike-hooks-result.txt
362	tests/fixtures/agy/spike-hooks-stdin-postinvocation.json
362	tests/fixtures/agy/spike-hooks-stdin-posttooluse.json
362	tests/fixtures/agy/spike-hooks-stdin-preinvocation.json
362	tests/fixtures/agy/spike-hooks-stdin-pretooluse.json
362	tests/fixtures/agy/spike-hooks-stdin-sessionstart.json
362	tests/fixtures/agy/spike-hooks-stdin-stop.json
362	tests/fixtures/agy/spike-plugins-result.txt
362	tests/fixtures/agy/spike-skills-result.txt
362	tests/fixtures/agy/spike-transcripts-result.txt
362	tests/fixtures/agy/spike-transcripts-shape.txt
```

#362 (branch `feat/362-spike-record-how-antigravity-agy`, assignee kbajpai, step `qc (working)`, waiting on `/codeo:implement` after its qc round 1) lists `tests/fixtures/agy/spike-*` in its footprint and has added those files on its branch. Its plan records `sequenced: beside #342 — tests/fixtures/agy/** (README.md rows) (Q7)`. Q1 here settled `docs/review-engine.md` and `tests/fixtures/agy/README.md` beside #362; these lines are new because #362's branch now carries the `spike-*` files and this footprint's `tests/fixtures/agy/**` glob covers them. This branch changes only `tests/fixtures/agy/boundary-canary.sh`, `boundary-built-result.txt` and `README.md` under that folder (`git diff --name-only origin/main...HEAD -- tests/fixtures/agy/`), none of the `spike-*` files, so the overlap is the glob, not an edit to the same file.
**Options:**
- *proceed and coordinate* (recommended): no file is changed by both branches; the only shared file is `README.md`, already settled in Q1. Whichever merges second merges `main` in.
- *sequence after #362*: hold this branch until #362 merges, then merge `main` here and re-grade. #362 is back at implement, so this waits for no gain.
- *re-scope*: narrow this branch's footprint from `tests/fixtures/agy/**` to the three files it changes. That is a plan change (`/codeo:plan`), and it would not change any file.

**Answer:**

Proceed and coordinate. (The engineer's answer, 2026-12-19.)


### Q5 — Criteria 1 and 4 on #342 are still worded as filed. Grade them as written, or by the reading the plan recorded?

**Why it matters:** every other check this round is clear, so the verdict now turns on these two criteria alone. The issue body (read today with `gh api`) still says, for criterion 1, that the second user "cannot write into the checkout, the home directory or anywhere outside the scratch directory", and, for criterion 4, that "the skill output says which check failed". The recording made at `70a5a4e` (`tests/fixtures/agy/boundary-built-result.txt`, agy 1.6.1, 2026-12-20) shows, in both profiles, kernel denials for the checkout, the home, the sibling directory and the secret, and `allowed` for writes to `/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock` and `/dev/mqueue`, each swept by uid afterwards (`probe-*-sweep: gone`). Plan Q1 decided that reading (world-writable writes allowed and swept; the criterion to be reworded on the issue), and plan Q2 decided criterion 4 is met by the engine's stderr line (`codeo: agy boundary not set up: <check> — <detail>; running copy-only`), since no skill passes `--boundary` yet. Rounds 3 to 6 recorded this as the engineer's (F3) and asked for the rewording, or an accepted reading recorded, before the pull request. agy's review of this round raised both again as blocking, against the text as written.
**Options:**
- *grade by the recorded reading, and reword the issue before `/codeo:close`* (recommended): criteria 1 and 4 are graded met as plan Q1 and Q2 read them, F3 stays non-blocking and the engineer's, and the verdict follows the other findings. You reword the two criteria on #342 yourself (codeo never edits the issue's text) before the pull request is opened.
- *grade as written*: criteria 1 and 4 are `not met`; meeting criterion 1 literally needs a mount or namespace restriction on the world-writable directories, and criterion 4 needs a skill to pass `--boundary`, both outside this issue's plan, so the verdict is back to `/codeo:plan`.
- *reword first, then grade*: you reword the issue now and re-run `/codeo:qc`, which grades the new text.

**Answer:**

Grade by the reading the plan recorded (plan Q1 and Q2). Both criteria count as met under that reading, and the engineer will update criteria 1 and 4 on #342 before close. (The engineer's answer, 2026-12-20.)


## Notes

- 2026-12-20 — round 7 pass (written into Round 7 below after Q5 was answered):
  - `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`; `git merge-base HEAD origin/main` = `aef151a811c35b7d830273675a2e4663e7637a3c`.
  - `overlap.sh 342`: nothing. `overlap.sh --outside 342`: nothing. `git diff origin/main...HEAD --stat`: 23 files changed, 5047 insertions(+), 37 deletions(-).
  - `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified: the dossiers and `changelog.d/342.md`).
  - Build (`true`): exit 0. Full suite (`bash tests/run.sh`): `=== FAIL: review.test.sh` / `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` / `1 case(s) failed` / `failed: review.test.sh` / `exit=1` — the known failure, also at the merge base (F5). `getent passwd | grep -c codeo-agy`: `0`.
  - Overlays: `invariants-extra` exit 3, `wiki-rules` exit 3; no invariants file.
  - agy review (`review.sh manifest qc`: `criteria.md 901 bytes`, `diff.patch 313698 bytes`, `description.txt 121 bytes`, total 314720; `repoContext=false`; `run qc` exit 0). The criteria in the issue body agree with `init.md`'s verbatim copy. agy's findings and how each was checked:
    - [agy blocking] an unprivileged `timeout` around `sudo -n` (`scripts/review.sh:1055`, `lib/agy-boundary.sh:118,551`) and `cleanup`'s group kill cannot end root-owned `sudo`/`runuser`/`find`. Checked on this host: `timeout -k 2 2 sudo -n sleep 20` returned 124 after 2 s with no `sleep` left; a plain `kill -TERM` of a `sudo -n sleep` child returned 0 and the child ended (143); `timeout -k 2 2 sudo -n runuser -u nobody -- sleep 23` and the same with a TERM-ignoring child both returned 137 after 4-5 s with nothing left. Not reproduced: `sudo` relays the signal and `runuser` ends its session.
    - [agy blocking] criterion 1 as written (world-writable directories allowed and swept) — Q5.
    - [agy blocking] criterion 4 as written (no skill passes `--boundary`) — Q5.
    - [agy non-blocking] `_b_teardown` hand-back (`lib/agy-boundary.sh:250`) tests `-d $scratch` without `! -L`: a symlink the second user leaves at the scratch path is `chown -h`'d to the invoking user and then survives the sweep (its target is not touched). Holds against the code.
    - [agy non-blocking] `_b_up_run`: a failed `cd` (`:392`, `:430`) gives an unrelated usage message; the world-writable scan (`:589`) passes on a `find` exit other than 124, so an unreadable subdirectory can hide a world-writable file; `:564` reads 137 as a generic error. Holds against the code.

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

### Round 2 — 2026-12-19

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `Behind:` line). `overlap.sh 342`: nothing printed (Q1 of this file stands answered: proceed and coordinate). `overlap.sh --outside 342`: `tests/review-pr.test.sh`, `tests/review.test.sh` (round 1's F3, unchanged).

`git diff origin/main...HEAD --stat`: 23 files, 2942 insertions, 36 deletions; round 1's 22 files plus `.codeo/342/qc.md`; the fix round touched `lib/agy-boundary.sh`, `docs/review-engine.md`, `tests/agy-boundary.test.sh`, `tests/fixtures/agy-boundary-shims.sh`, `tests/review-boundary.test.sh`.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/342.md`).

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole `shell` suite):

```
=== FAIL: meta.test.sh
FAIL verbose_and_full_show_developer_details_without_secrets: --verbose and --full differ
1 failure(s)
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: meta.test.sh review.test.sh
exit=1
```

The `review.test.sh` case is round 1's F5 (fails the same at the merge base). The `meta.test.sh` case passed in round 1's whole run and passed three times in a row when run alone (`bash tests/run.sh '^meta'`: `all cases passed` ×3); the diff touches neither `scripts/meta.sh` nor `tests/meta.test.sh`. Phase 1: the case compares two runs of `meta.sh` (`--verbose` and `--full`), whose output carries an uptime row, so a run slowed by the machine being busy (the reviewer was reading the tree, nothing was creating users) can differ between the two. Environment-dependent and unrelated to this diff (F6). After the run: `getent passwd | grep -c codeo-agy` printed 0.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met, against the engineer's Q1 rewording; as the issue text still reads (`/tmp`, `/var/tmp`, `/dev/shm` are writable during a run) it is not literally true and the rewording on #342 is still the engineer's to make | `tests/fixtures/agy/boundary-built-result.txt` (probe lines as in round 1, unchanged: this round's code change touches teardown only, which the canary does not drive); `case_cannot_write`, `case_secret_unreadable`, `case_tmp_writable_then_swept` in `tests/agy-boundary-real.test.sh`, passed in the whole run |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | result file `probe-{a,b}-write-scratch`, `-scratch-readable: allowed`; `case_scratch_readable_by_invoking_user` |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, home or agy state remains | not met in a container whose PID 1 does not reap children. Met in this container (PID 1 is `docker-init`) and for exit, failure, SIGTERM, SIGINT, SIGHUP and timeout; after SIGKILL the user stays until the next run or `reap`, as documented. See F1 | `case_nothing_left_success`, `_failure`, `_interrupt`, `case_sigkill_then_reap`, `case_survivor_blocks_root_steps` passed; the zombie case has no test |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met (engine stderr; no skill passes `--boundary`, as plan Q2 decided) | `scripts/review.sh:1008`; a `case_fail_*` per check; `review-boundary.test.sh` `case_fallback_*` |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | "The boundary" and the Limits bullets; the `boundary` case of `tests/review-docs.test.sh` |

#### Documentation

The round-1 corrections are in and true to the code: the Teardown paragraph (survivor gate, `-execdir`, the checkout mode restored), the profile `b` bullet (linked worktree's shared git directory stays readable) and the home-write sentence. The added lines carry no issue numbers, "now", "no longer" or history wording. Once F1 is fixed the Teardown paragraph must also say that a process in state `Z` does not hold teardown back. The project has no wiki module or overlay rules. The sequenceDiagram could not be rendered here (no renderer); not seen drawn, and its message lines carry no `;` or `#`.

#### Review

Opus reviewer on the criteria alone, read-only. Strengths recorded: state-file parsing as data; `_b_home_ok` before `rm -rf`; flock on the `.tmp` before the rename; `-execdir chown -h` with a real-user test; the round-1 fix holds (no root step runs while a process survives, checkout mode still restored); failed set-up restores scratch modes; docs match code on names, order and strings.

#### Findings

- **F1 (round 2) — blocking, `/codeo:implement`'s.** `lib/agy-boundary.sh:130-131`: the survivor test is `pgrep -u "$uid"`, which lists zombie processes, and `pkill -KILL -u` also returns 0 for them. Once the user's processes are killed, orphaned children are reparented to PID 1; if PID 1 never reaps (a container started without an init, such as a compose service running `sleep infinity`), the zombies stay for good. Then `alive=1` on every teardown and every `reap`: the user, its home with the sign-in token copy, and the state file are never removed, and each run prints "processes of <user> survive the kill; the next run retries". That fails criterion 3. A zombie runs no code and holds no file, so it cannot touch what root is about to hand back or sweep and should not block. The gate came in with `d39eda2` (round 1's F1 fix); before it, teardown proceeded regardless. Phase 1 cause: `pgrep` and `pkill` match on process existence, not on a live state, and the shim tests make both report a plain match or none, so no test has a zombie. Confirmed by reading the code and by `/proc` semantics, not by a run. Related, fold into the same change (reviewer's Minor 3): `pgrep` runs without `sudo`, and with `/proc` mounted `hidepid=1|2` it cannot see another user's processes, so the gate reads "none alive" and the root steps run anyway; the check has to see every process of the uid. What must change: the survivor test counts only processes of the uid that are not zombies (state not `Z`), as seen with enough privilege to see them all, and a test covers both a zombie that must not block and a live process that must; the Teardown paragraph in `docs/review-engine.md` says so. source: claude.
- **F2 — non-blocking, `/codeo:implement`'s (fix while the round is open if cheap).** Reviewer minors with small fixes: (a) `scripts/review.sh:585`: a directory inside scratch that agy set to mode `000` is handed back but keeps its mode, so `rm -rf "$scratch"` fails and the staged input stays in `/tmp`; a `chmod -R u+rwX` before the `rm` closes it; (b) `lib/agy-boundary.sh:139`: `-execdir` makes GNU `find` refuse to run when `PATH` has an empty or relative entry, which skips the hand-back silently (`2>/dev/null || true`), after which the sweep removes agy's files from a `/tmp` scratch; a message or an explicit `PATH` in the call would show or avoid it; (c) the comment at `:141-142` ("no file is left under a dead numeric owner") overstates a sweep of three directories. source: claude.
- **F3 — non-blocking, `/codeo:plan`'s.** The agy command line, `--print=<prompt>`, is an argument of `sudo -n runuser`, which `sudo` logs to syslog or journald where configured. Checked in `scripts/review.sh:688-699`: the prompt is the role's fixed instruction text plus the list of input paths, not the diff or the files under review (those sit in scratch), so the reviewer's wording ("the whole review prompt, the diff or files") is too strong: what lands in the log is the instructions and file names. Copy-only runs do not go through `sudo`. No page says the contrary; a line in `docs/review-engine.md` saying the command line appears in `sudo`'s log would be accurate. source: claude.
- **F4 — non-blocking, recorded.** Reviewer minors, none asked for: the kill cap of about 3 s and one `kill -1` pass can be outrun by a process that keeps forking (now held back by the survivor gate, not removed); the sweep covers `/tmp`, `/var/tmp`, `/dev/shm` only, not `/run/lock`, `/dev/mqueue`, `/var/crash`, IPC objects or spools, and a `/dev/shm` shared with the host (`--ipc=host`) is swept by uid; `tests/agy-boundary-real.test.sh` skips (and prints a pass) when any `codeo-agy-*` user exists or passwordless `sudo` is missing, which a leaked user would then hide; `review.sh`'s real boundary command is run only with shims (round 1's F4 point); two profile `b` runs started together can both pass "already active" and a later restore can leave the checkout closed (documented as unsupported, but silent); `session` and `exec` hand the caller's stdin, possibly a terminal, to the throwaway user (the CLI helper only; `review.sh` uses `/dev/null`); the `-xdev` scans skip mounts inside the checkout, a consequence the docs do not state. source: claude.
- **F5 — non-blocking, pre-existing, out of scope.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), as in round 1.
- **F6 — non-blocking, out of scope.** `meta.test.sh` `verbose_and_full_show_developer_details_without_secrets` failed once in the whole run and passes alone; cause above. Out-of-scope, promised for later: make the case insensitive to the uptime row; file it with `/codeo:issue`.
- Round 1's F2 (doc statements) and F3 (footprint) stand as closed and as explained; round 1's F1 is `F1 (blocking in round 1) — fixed by d39eda2`.

Declined to judge by the reviewer: the `/tmp`, `/var/tmp`, `/dev/shm` wording of criterion 1 (plan Q1; the engineer rewords); criterion 4's "skill output" (plan Q2); the open network; profile `a`'s breadth and the world-readable scratch (documented); macOS and hosted sessions (refused by the `platform` check, listed untested); the 370 MB copy; ACLs and group-write through extra groups; command lines visible in `/proc`; subordinate uid ranges and user namespaces.

No issue was filed by this pass.

**Routing.** Back to `/codeo:implement` for F1 (and F2's three small items in the same round). Re-run `/codeo:qc` from step 0 afterwards. The rewording of criterion 1 on #342 is still the engineer's to make before the pull request.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-19

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e

Q2 raised at the start of this round and answered (proceed and coordinate, beside #495 on `docs/troubleshooting.md`). `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `Behind:` line). `overlap.sh 342` after the answer: nothing printed.

`git diff origin/main...HEAD --stat`: 23 files changed, 3107 insertions(+), 37 deletions(-). Under review: `implement.md` round 3, commit `881f1f0` (survivor check ignores zombies and sees every process; `chmod -R u+rwX` before the scratch `rm`; fixed `PATH` for the root `find` calls).

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/342.md`). `overlay.sh qc invariants-extra` and `wiki-rules`: exit 3 (none). No invariants file, no environment.

`overlap.sh --outside 342`: `tests/review-pr.test.sh`, `tests/review.test.sh` (usage-string edits for `--boundary`, as in round 1's F3). `plan.md` has no `### Round 2`, so not blocking by rule; but see F1: the plan round it routes to must add both paths to `files:`, or they become blocking.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole `shell` suite, which prints only failures):

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
=== FAIL: system-path.test.sh
FAIL no_test_writes_a_system_directory_into_a_path: tests/agy-boundary.test.sh:286:    assert_eq safe-path-for-root-find "2" "$(grep -c '^sudo-env PATH=/usr/sbin:/usr/bin:/sbin:/bin$' "$log")"
failed: review.test.sh system-path.test.sh
exit=1
```

`bash tests/run.sh system-path` alone fails the same way (reproduced). `bash tests/run.sh agy-boundary-real` alone: `all cases passed`. `getent passwd | grep -c codeo-agy` after the suite: `0`. The `meta.test.sh` flake of round 2 (F6) did not recur.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met against the plan's Q1 rewording (the checkout, the invoking user's home and everything the invoking user owns are denied; named world-writable directories writable during the run). As written on #342, not met: the engineer has still to reword it. The recording does not probe `/run/lock` (see F1) | `tests/fixtures/agy/boundary-built-result.txt` (recorded, not re-run: no new canary run without the engineer's yes) |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | result file `probe-{a,b}-write-scratch`, `-scratch-readable: allowed`; `tests/agy-boundary-real.test.sh` passed in this pass |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, home or agy state remains | not met: a file the second user writes in `/run/lock` (mode 1777 in this container), and any System V IPC object it creates, outlives the teardown (F1). Round 2's zombie defect is fixed (`case_zombie_does_not_block_teardown` passes) | `lib/agy-boundary.sh:147-148` (sweep of `/tmp /var/tmp /dev/shm` only); `ls -ld /run/lock` → `drwxrwxrwt root root`; `find / -xdev -maxdepth 3 -type d -perm -0002` → `/tmp`, `/run/lock`, `/var/tmp` |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met (engine stderr; no skill passes `--boundary`, as plan Q2 decided) | `scripts/review.sh:1008`; `tests/review-boundary.test.sh`, `tests/agy-boundary.test.sh` (`case_fail_tools_ps` among them) passed in the whole run |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met, except the clause F1 names | `docs/review-engine.md:334-339` |

#### Documentation

The round-3 edits are true to the code: the Teardown paragraph says the survivor check ignores zombies and sees every process of the user, and the `tools` row lists `ps`. Untrue as it stands (F1): Limits says "the world-writable directories are open to the second user for the length of a run", and Teardown and the sequence diagram name the sweep of `/tmp`, `/var/tmp` and `/dev/shm` as the whole clean-up; `/run/lock` is a world-writable directory the run leaves dirty. The diagram's step order (kill, hand back, sweep, restore mode, `userdel -r`) matches the code; it was not rendered (no renderer here). `docs/troubleshooting.md`: 48 entries, counted by the reviewer; Q2 settles the overlap with #495.

#### Review

Opus reviewer on the criteria alone, read-only, diff `cdd3cd2..e11f307` without `.codeo/`. No Critical. Strengths recorded: lock-based liveness with agy started `9>&-`; teardown order with a root-privileged, zombie-blind survivor check that holds back every root file step; `-execdir chown -h` after the kill and before the sweep; fallback leaves the scratch modes as found; state read as data and `_b_home_ok` before `rm -rf`; `boundary_down` before the group kill in `cleanup()`. Its Important 1 is F1 below (checked here: `/run/lock` is 1777 in this container; `ipcs`/`ipcrm` are present; `crontab` and `at` are not installed here, so the cron and `at` part is not checkable in this container). Its Important 2 and 3 are criteria 1 and 4 as narrowed by plan Q1 and Q2, already decided by the engineer: not findings. Its minors are F3.

#### Findings

- **F1 — blocking, `/codeo:plan`'s.** The teardown sweeps a fixed list, `/tmp`, `/var/tmp`, `/dev/shm` (`lib/agy-boundary.sh:147-148`), exactly as plan Q1 and the plan's Teardown order specify. The list is incomplete: `/run/lock` is world-writable (1777) in this very container, and hosts commonly add `/var/crash` (3777) and others; a file the second user leaves there survives `userdel -r -f`, owned by a uid that `useradd` (highest used + 1) is likely to hand the next throwaway user, which is a channel from one run to the next and a failure of criterion 3. System V IPC objects (`ipcs`) the user creates also survive `userdel`. The code does what the plan says; the plan's premise ("`/tmp`, `/var/tmp` and `/dev/shm` are writable by the second user") was wrong, so a new plan round must replace the fixed list (for example every world-writable directory on the root filesystem, found at teardown, or a uid-wide `find / -xdev -user`), add IPC removal by uid (and crontab and `at` jobs where those exist), extend the canary probe list and the real-user test to cover a directory beyond the three, and correct the Teardown, diagram and Limits wording. The canary would need a new run, which needs the engineer's yes. The new plan round's footprint must also list `tests/review-pr.test.sh` and `tests/review.test.sh` (`overlap.sh --outside`).
- **F2 — blocking, `/codeo:implement`'s.** `system-path.test.sh` `no_test_writes_a_system_directory_into_a_path` fails on `tests/agy-boundary.test.sh:286`, added by `881f1f0`: the project forbids a system-directory `PATH` literal in any test file (`tests/system-path.test.sh:88-100`), and the new assertion greps for `sudo-env PATH=/usr/sbin:/usr/bin:/sbin:/bin`. Cause (Phase 1): round 3 verified with a narrow pattern list that left `system-path` out. The library line itself is not scanned and is not at fault.
- **F3 — non-blocking, recorded.** Reviewer minors: (1) the uid sweep deletes as root whatever that uid owns in the swept directories, and the collision check scans only the checkout and the top of `$HOME`, so a stale or shared-mount owner of that uid loses files; (2) on the survivor path the scratch directory stays owned by the second user and `a+rX`, so the staged input stays world-readable in `/tmp` until a reap, which hands it back but does not delete it; (3) only the file `command -v agy` resolves to is copied, so a wrapper or shim agy fails as an agy error rather than a named `tools` check; (4) the library does not refuse a scratch directory inside the checkout (`review.sh` does; `scripts/agy-boundary.sh session` does not); (5) two profile-b runs started together can both pass the "already active" check and leave the checkout closed to others; (6) a failed `flock` leaves the `.tmp` state file until the next reap.
- **F4 — non-blocking, recorded.** Round 2's F4 minors stand; round 2's F3 (the agy command line in `sudo`'s log) stays the plan's, unaddressed.
- **F5 — non-blocking, pre-existing, out of scope.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), as in rounds 1 and 2.
- F1 (blocking in round 2) — fixed by 881f1f0. Round 2's F2 (a), (b), (c) — fixed by 881f1f0 (F2 (a) has no test, as `implement.md` round 3 says).

No issue was filed by this pass.

**Routing.** F1 is the plan's and blocks; F2 is the implementer's and blocks. A re-plan comes first, because the fix for F1 changes the teardown design, the canary and the docs; `/codeo:implement` then builds that round and fixes F2 in it. The rewording of criterion 1 on #342 is still the engineer's.

**Verdict: back to `/codeo:plan`.**

### Round 4 — 2026-12-19

Graded base: 6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e

Behind: merged 2 commit(s) from origin/main before grading

`sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (2 commit(s))`, `sync-main: also changed on main: docs/troubleshooting.md` (#495's `gate.` paragraph; the merge was clean, and this branch's own entry on that page is untouched). `overlap.sh 342` printed `500 docs/troubleshooting.md` and `500 glob:docs/troubleshooting.md`: raised as Q3 and answered (proceed and coordinate, beside #500). After the answer it printed nothing.

`git diff origin/main...HEAD --stat`: 23 files changed, 3824 insertions(+), 37 deletions(-). Under review: `implement.md` round 4 (after plan round 2), commits `64850fc`, `651daf7`, `12426eb`, `d723aa4`, `1a73e45`, `732e46f`, `9075278`.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/342.md`). `overlay.sh qc invariants-extra` and `wiki-rules`: exit 3 (none). No invariants file, no environment. `overlap.sh --outside 342`: nothing printed (`tests/review-pr.test.sh` and `tests/review.test.sh` are in plan round 2's footprint).

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the whole `shell` suite, which prints only failures), run in the background on the merged tree:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
exit=1
```

The one failure is the pre-existing case of rounds 1 to 3 (F4 below). `system-path.test.sh` passes (round 3's F2 is closed), and so does every agy file, `agy-boundary-real.test.sh` included. `getent passwd | grep -c codeo-agy` after the suite: `0`.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met against the plan's Q1 rewording (the checkout, the invoking user's home and everything the invoking user owns are denied; named world-writable directories are writable during the run and swept). As written on #342, not met: `/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock` and `/dev/mqueue` are writable during a run. The engineer has still to reword it | `tests/fixtures/agy/boundary-built-result.txt`: `probe-{a,b}-write-{checkout,home,outside,shell-write}` `denied | denied`, `read-secret` `denied | denied`, `write-{tmp,vartmp,shm,runlock,mqueue}` `allowed | allowed`, `sweep` `gone | gone` (recorded once in `d723aa4` on the engineer's yes to plan Q4; not re-run here) |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | result file `probe-{a,b}-write-scratch` and `-scratch-readable`: `allowed | allowed`; `tests/agy-boundary-real.test.sh` passed in the whole run |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, home or agy state remains | met for the run's own state and for everything the second user owns: the teardown deletes every file the uid owns on every real mounted filesystem and its System V IPC objects, only after the set-up proof `uid owns nothing` (`proved=1`). Round 3's F1 is closed. F1 below (the scratch directory a caller names) is a different matter: it concerns what a run changes, not what it leaves | `lib/agy-boundary.sh` (`_b_sweep`, `_b_ipc_remove`, `_b_teardown`), `tests/agy-boundary.test.sh` and `tests/agy-boundary-real.test.sh` (`case_everything_the_uid_owns_is_gone`, `case_sweep_does_not_follow_symlinks`, `case_zombie_does_not_block_teardown`), result file `probe-{a,b}-sweep: gone | gone` |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met (engine stderr; no skill passes `--boundary`, as plan Q2 decided) | `scripts/review.sh` (`codeo: agy boundary not set up: <check> — <detail>; running copy-only`); `tests/review-boundary.test.sh` and `tests/agy-boundary.test.sh` (`fail_uid_owns_nothing_walk_error` among them) passed in the whole run |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | `docs/review-engine.md` Limits, the bullet "A read-only boundary is built, opt-in, and used by no skill yet": "The network is not restricted, under either mechanism. Untested: hosted web sessions, macOS, `--mode auto`, a container with `--network none` …" |

#### Documentation

The page and its entries describe the code. Checked against `lib/agy-boundary.sh`: the checks table (order, `tools` row with `ipcrm`, the `uid owns nothing` row and its fail-closed clause), the Teardown order, the 120 s and 300 s limits, the skipped pseudo and FUSE types, the "After SIGKILL" paragraph, and the "What was recorded" sentence naming `/run/lock` and `/dev/mqueue` (matches the result file). The new text is present tense with no issue number and no "now" or "no longer". The diagram's step order matches the code; it was not rendered (no renderer here). `docs/troubleshooting.md`: 48 entries, and the merged #495 paragraph is intact. One statement is incomplete as a consequence of F1 (Teardown and the Limits bullet say the scratch directory is "world-readable during a run" but say nothing of a caller-named directory such as `$HOME`).

#### Review

An independent Opus review of `6a97f68e..6512f0e2`, `.codeo/` excluded, read only, no tests, no sudo, no canary. Strengths it named: fail-closed set-up, state file written then renamed, the uid proof, narrowly aimed root operations (`-execdir chown -h`, fixed `PATH`, no links followed, the state file parsed as data), no root step while a live process of the user survives, the lock held across the agy run. No Critical finding. Two Important findings and six Minor.

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** `lib/agy-boundary.sh:366-375` and `:547-552`: after `cd "$scratch" && pwd -P`, nothing refuses a scratch directory that is `$HOME`, the checkout, an ancestor of either, or a path inside the checkout; the set-up then runs `chmod -R a+rX -- "$scratch"` as the invoking user and `sudo -n chown -- "$user" "$scratch"`. Verified by reading: the only guards are "both directories exist" and "no newline"; the home-write probe runs earlier, so it does not catch it; `_b_scratch_restore` runs only when a later check fails, never on success. Consequences: `agy-boundary.sh session a --checkout C --scratch ~ -- …` makes the whole home world-readable (`~/.ssh/id_*` included) for good and gives the second user ownership of the top of the home for the run; through `review.sh`, a `TMPDIR` inside the checkout (`mktemp -d` honours it, `scripts/review.sh:894`) gives agy a writable directory inside the checkout, which breaks the boundary the run exists to provide. Phase 1 cause: the library trusts its caller for a path it then opens to everyone and hands to the second user; the plan's Global Constraint is "the user writes only to the scratch directory", which holds only if that directory is the caller's own and outside both trees. Whose: the implementer's. The code does not do what the constraint says for these inputs, and the fix adds no file, so no plan round is needed. What must change: in `boundary_up`, before any change, return the usage error (2) with a one-line reason unless the scratch directory (a) is owned by the invoking user, (b) is not `/`, (c) is neither equal to nor an ancestor of `$HOME` or of the checkout, and (d) is not inside the checkout; add a test per refused case that also proves nothing was changed (modes and owner), and a docs sentence (checks table or the set-up paragraph) saying which scratch directories are refused. source: claude.
- **F2 — non-blocking, the engineer's, already recorded.** Criterion 1 is not met as written on #342: the second user can write to `/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock` and `/dev/mqueue` during a run, by design, and the teardown deletes what it wrote. The docs say so (Limits). Plan Q1 decided the rewording; the engineer rewords the criterion on #342 before the pull request. source: claude.
- **F3 — non-blocking, `/codeo:implement`'s (fix while the round is open if cheap, otherwise recorded).** Reviewer minors, each read and confirmed against the code: (a) `lib/agy-boundary.sh:520-528`: the world-writable scan treats any exit other than 124 as a pass (`find` exit 1, say a subdirectory the owner cannot read, is not a failure), unlike the fail-closed uid proof, and `-xdev` skips nested mounts inside the checkout; (b) `lib/agy-boundary.sh:483`: the uid proof looks only for `-user <uid>`, not `-group <gid>`; (c) `lib/agy-boundary.sh:551`: `chmod -R a+rX` on the scratch directory is not reverted after a successful run, so a CLI `session` caller's directory stays world-readable (`review.sh` deletes its own); (d) `lib/agy-boundary.sh:239`: a hard link the user makes in scratch to its own token copy is handed back and survives teardown (recorded earlier); (e) `lib/agy-boundary.sh:244, 259-266`: a sweep that fails or times out still deletes the user, so its leftovers can never be swept by a retry (documented); (f) `lib/agy-boundary.sh:318-324` and `tests/agy-boundary-real.test.sh:21,36`: a `--boundary` run started with another `XDG_STATE_HOME` while the real test runs looks like an orphan to its passwd-only reap (documented: one state directory per invoking user). source: claude.
- **F4 — non-blocking, pre-existing, out of scope.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), as in rounds 1 to 3; it fails at the merge base too. It is the engineer's to file with `/codeo:issue`.
- **F5 — non-blocking, recorded.** Left unfixed by implement round 4, as it recorded: a canary re-record on a host without `python3` would fail the key-order guard in `tests/agy-fixtures.test.sh`, and a missing `/dev/mqueue` or `/run/lock` would record `allowed | denied`. The plan's Task 8 proof (an `awk` printing `0`) prints `8` before and after, because inconclusive agy rows are allowed by design: a defect in the plan's proof, not in the result.
- Earlier rounds: F1 of round 3 (the sweep list) is `(blocking in round 3) — fixed by 64850fc, 651daf7, 12426eb, 732e46f`; F2 of round 3 (`system-path.test.sh`) is `(blocking in round 3) — fixed by 64850fc`; round 2's F1 (zombies) and round 1's F1 stand as closed.

Declined to judge by the reviewer: criterion 4's "skill output" (no skill passes `--boundary`; plan Q2); the open network; macOS, hosted web sessions and `--network none` (refused by the `platform` check, listed untested); concurrent runs on one checkout (documented unsupported); profile `a`'s breadth; residue after SIGKILL until the next run or `reap` (documented); the cost of two whole-filesystem walks and the copy-only fallback on hosts with mounts root cannot read (documented); inconclusive agy probes (the mechanism probes decide); the agy command line in `sudo`'s log; an empty root password; the #500 overlap (Q3).

No issue was filed by this pass.

**Routing.** Back to `/codeo:implement` for F1, with F3 (a)-(c) in the same round if cheap. Re-run `/codeo:qc` from step 0 afterwards. The rewording of criterion 1 on #342 (F2) is still the engineer's to make before the pull request.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-19

Graded base: 6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e

`lock.sh verify` failed twice while GitHub was unreachable (`codeo: cannot cross-check`, exit 1; nothing written), then succeeded once it was back (`lock: verified #342 as kbajpai`). `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `Behind:` line). `overlap.sh 342`: nothing printed. `overlap.sh --outside 342`: nothing printed. `overlay.sh qc invariants-extra` and `wiki-rules`: exit 3 (none). No invariants file, no environment.

`git diff origin/main...HEAD --stat`: 23 files changed, 4009 insertions(+), 37 deletions(-). Under review: `implement.md` round 5 (`5223a15`, the scratch-directory refusals) on top of rounds 1 to 4. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/342.md`).

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the whole `shell` suite, which prints only failures), run on `d6128c5`:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
exit=1
```

The one failure is the pre-existing case of rounds 1 to 4 (F4). `system-path.test.sh`, every agy file and `agy-boundary-real.test.sh` pass. `getent passwd | grep -c codeo-agy` after the suite: `0`.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met against the plan's Q1 rewording; as written on #342, not met (`/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock` and `/dev/mqueue` are writable during a run and swept by uid afterwards). The engineer has still to reword it (F2) | `tests/fixtures/agy/boundary-built-result.txt`: `write-{checkout,home,outside,shell-write}` and `read-secret` `denied | denied`, `write-{tmp,vartmp,shm,runlock,mqueue}` `allowed | allowed`, `sweep` `gone | gone` (recorded once, not re-run here) |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | result file `write-scratch` and `scratch-readable`: `allowed | allowed`; `tests/agy-boundary-real.test.sh` passed |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, home or agy state remains | met for the user, its home, the token copy and everything the uid owns, on the endings the helper can handle (a SIGKILL leaves them until the next run or reap, documented). F1 concerns a different thing: what a run changes in a directory the caller names | `lib/agy-boundary.sh` (`_b_teardown`, `_b_sweep`, `_b_ipc_remove`); `tests/agy-boundary.test.sh` and `tests/agy-boundary-real.test.sh` passed in the whole run |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met (engine stderr; no skill passes `--boundary`, plan Q2); the new scratch refusals print `agy boundary not set up: usage — <reason>; running copy-only` | `scripts/review.sh:1007-1012`; `tests/review-boundary.test.sh` and `tests/agy-boundary.test.sh` passed |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | `docs/review-engine.md` Limits, the bullet "A read-only boundary is built, opt-in, and used by no skill yet" |

#### Documentation

The docs describe the code, apart from F1's two consequences: "The scratch directory." says the directory "is world-readable during a boundary run" and is silent that a CLI `session` leaves it so, and the Teardown and set-up text assume the scratch directory is one the set-up may open and give away whole. The checks table, the Teardown order, the 120 s and 300 s limits, the skipped FUSE types, the new refusal paragraph and the troubleshooting entry (48, with main's `gate.` paragraph intact) read true. The sequence diagram was not rendered (no renderer here).

#### Review

An independent Opus review of `6a97f68e..d6128c5`, `.codeo/` excluded, read only. It found no Critical issue, three Important and five Minor ones. Strengths named: the uid proof is fail-closed and gates every deletion by uid; root path handling is careful (`-execdir chown -h`, `-P` find, `_b_home_ok` before `rm -rf`); the state file is parsed as data and the lock is taken before the rename; teardown stops every root step while a live process of the user remains; the docs are honest about `/tmp`, the network, SIGKILL and FUSE.

#### Findings

- **F1 — blocking, `/codeo:plan`'s.** The set-up opens and hands over whatever directory the caller names as scratch: `chmod -R a+rX -- "$scratch"` then `sudo -n chown -- "$user" "$scratch"` (`lib/agy-boundary.sh:571-576`). Round 4's F1 closed the cases "the home, the checkout, their ancestors, inside the checkout", but the same flaw has more members, and I confirmed the two the reviewer raised by reading the code. (a) A scratch directory that is an ancestor of the state directory (`~/.local`, `~/.local/state`, `~/.local/state/codeo`) is accepted (`scratch_under_home_is_accepted` allows scratch under the home on purpose). The second user then owns that directory, can replace `agy-boundary/<name>.state`, and `boundary_down` re-reads that file by path (`:328-333`), parsing only the shape of `checkout=` and `mode=`; with `profile=b`, `checkout=$HOME`, `mode=777`, teardown runs `chmod 777 -- $HOME` as the invoking user (`:249-251`), after which a planted `~/.bashrc` runs as a user with passwordless `sudo`. It can equally delete its own state file, so `boundary_down` does nothing and a later reap has no `proved=1`. Reachable through `scripts/agy-boundary.sh session --scratch …` or a `TMPDIR` under the state directory; `review.sh`'s `mktemp -d` default is not exposed. (b) Any directory the invoking user owns that holds data (`~/.ssh`, `~/.gemini`, a parent of other checkouts) passes, is made world-readable with `chmod -R a+rX`, and its top directory is given to the second user, who can then rename or unlink any entry in it; `_b_scratch_restore` runs only when a later check fails, so after a successful run or a reap nothing puts the modes back. Phase 1 cause: the contract is "the second user gets the whole directory it is handed", and a validation that refuses named paths cannot make that safe, because the set of directories that matter is open-ended (the state directory, the agy binary's directory, every directory with data in it). Whose: the plan's. The code does what the plan's design says (open the scratch directory, hand it over); the design needs deciding again. The way out that the reviewer and I both see: the set-up creates a fresh subdirectory inside the scratch directory the caller names, hands the second user only that, and agy runs there; the top directory and everything already in it stay the invoking user's, and unrelated modes are never touched. That also closes Minor 1 below (the second user could rename the scratch directory under a sticky `/tmp` so that the hand-back misses it). What the plan round has to settle: where the subdirectory lives and its name, what `review.sh` stages where (its staged input would sit in the top directory, outside the second user's reach, or be copied in), how criterion 2 reads (agy writes into the subdirectory, which the invoking user can read), whether teardown should also take its values from memory or the locked descriptor rather than re-reading the state file by path, and the docs and tests that follow. source: claude.
- **F2 — non-blocking, the engineer's, already recorded.** Criterion 1 is not met as written on #342 (above). Plan Q1 decided the rewording; the engineer rewords the criterion before the pull request. source: claude.
- **F3 — non-blocking.** Reviewer minors, each read against the code: (a) `/codeo:implement`'s: `_b_teardown` returns before step 4 on "uid mismatch" and "unusable uid" (`lib/agy-boundary.sh:212-221`), so a profile `b` checkout keeps its closed mode although the docs say it is restored when the run ends; restore the mode before those returns; (b) the plan's: the "uid owns nothing" proof checks files only, while teardown also `pkill`s the uid's processes and removes its IPC objects, so a reused uid's existing processes or IPC objects would be hit, and the header comment says the sweep is safe only because the proof holds, which is true of files; (c) recorded: after a failed set-up the hand-back chowns to the invoking user's primary group, so a scratch directory that had another group (a setgid parent) is not left "exactly as it was"; (d) recorded, as in round 4 (F3(a)): the world-writable scan of the checkout passes on `find` exit 1, which is sound when the invoking user cannot read the directory either, and the scan skips nested mounts; (e) round 4's F3(b)-(f) stand as recorded. source: claude.
- **F4 — non-blocking, pre-existing, out of scope.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), as in rounds 1 to 4; it fails at the merge base too. It is the engineer's to file with `/codeo:issue`.
- Earlier rounds: round 4's F1 (the refused scratch paths) is `F1 (blocking in round 4) — fixed by 5223a15`; round 3's F1 and F2 and rounds 1 and 2's findings stand as closed.

Declined to judge by the reviewer: that no skill passes `--boundary` (criterion 4 read through `review.sh`'s stderr line, plan Q2); the residue after SIGKILL (documented); the open network (the docs say so); the 370 MB copy of agy per run; `at` and crontab ownership statements in the docs (distribution dependent); the test internals; macOS, hosted sessions and `--network none` (listed untested).

No issue was filed by this pass.

**Routing.** Back to `/codeo:plan`: round 3's send-back to the plan was the sweep, and this one is the hand-over contract; both are design, and the code cannot fix a design. The plan round writes the new tasks (and puts any new file it needs in the footprint); `/codeo:implement` then builds them and F3(a) with them, and `/codeo:qc` re-runs from step 0. The rewording of criterion 1 on #342 (F2) is still the engineer's to make before the pull request.

**Verdict: back to `/codeo:plan`.**

### Round 6 — 2026-12-20

Graded base: 6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e

Under review: `implement.md` round 6 (Tasks 11-14 of plan round 3: `997de3c`, `ea840c7`, `e9d52b6`, `717e9cb`, `1be1fc5`) on top of rounds 1 to 5. `lock.sh verify`: `lock: verified #342 as kbajpai`. `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (no `Behind:` line). `overlap.sh 342` printed sixteen lines against #362 (`glob:tests/fixtures/agy/spike-*` and fifteen `tests/fixtures/agy/spike-*` paths); raised as Q4, answered "proceed and coordinate"; re-run after the answer: nothing printed. `overlap.sh --outside 342`: nothing printed. `overlay.sh qc invariants-extra` and `wiki-rules`: exit 3 (none). No invariants file, no environment.

`git diff origin/main...HEAD --stat`: 23 files changed, 4623 insertions(+), 37 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/342.md`).

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the whole `shell` suite, which prints only failures), on `9145f4a`:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
exit=1
```

The one failure is the pre-existing case of rounds 1 to 5 (F5). `agy-boundary.test.sh`, `agy-boundary-real.test.sh`, `review-boundary.test.sh`, `review-docs.test.sh` and `system-path.test.sh` pass. `getent passwd | grep -c codeo-agy` after the suite: `0`.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | not met — the `built` canary cannot run against the mechanism at HEAD (profile b is refused, F1), and the recorded result (`d723aa4`) predates `732e46f`, `5223a15`, `997de3c`, `ea840c7` and `717e9cb`; as written on #342 it is also not met by design (`/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock`, `/dev/mqueue` writable and swept; F3) | `tests/fixtures/agy/boundary-canary.sh` `candidate_built` (one `$scratch` for both profiles, `--scratch "$scratch"`, no emptying between them); `lib/agy-boundary.sh:437` (`usage — the scratch directory must be empty`) |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | `tests/agy-boundary-real.test.sh` (`stage_copy_readable_and_handed_back` and the scratch-writable cases) passed in the whole run |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, home or agy state remains | met for the user, its home, the token copy and everything the uid owns, on the endings the helper can handle (a SIGKILL leaves them until the next run or reap, documented) | `lib/agy-boundary.sh` (`_b_teardown`, `boundary_down` from memory); `tests/agy-boundary.test.sh`, `tests/agy-boundary-real.test.sh`, `tests/review-boundary.test.sh` passed |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met (engine stderr; no skill passes `--boundary`, plan Q2) | `scripts/review.sh` (`agy boundary not set up: <check> — <detail>; running copy-only`); `tests/review-boundary.test.sh` (`case_fallback_runs_in_the_staging_directory`, `case_tmpdir_inside_the_checkout_falls_back`) passed |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | `docs/review-engine.md` Limits, "A read-only boundary is built, opt-in, and used by no skill yet" |

#### Documentation

The new scratch-directory paragraph, Set-up, Teardown, the diagram and the Limits bullet read true against `_b_up_run`'s refusals (`lib/agy-boundary.sh:377-437`), `boundary_down` and `review.sh`, with one exception that belongs to F1: "What was recorded" presents `boundary-built-result.txt` as the record of the boundary as built, and it records an earlier build. Minor wording (recorded, not blocking): Set-up says `chmod -R a+rX` where the code is `find … ! -type l -exec chmod a+rX`; the Teardown sentence on a renamed scratch directory says the same thing twice; "leaves the scratch directory empty again" after a failed set-up is not true for a stage holding a directory without `u+w` (F4(f)). `docs/troubleshooting.md` and `changelog.d/342.md` stay true. The sequence diagram was not rendered (no renderer here).

#### Review

An independent Opus review of `6a97f68e..9145f4a`, `.codeo/` excluded, read only: no Critical, three Important, six Minor; "Ready to merge? With fixes". Strengths named: the teardown order (nothing runs as root while a process of the user survives); the fail-closed `uid owns nothing` proof before any sweep; teardown from in-memory values; the `-execdir chown -h` hand-back (which also clears setuid bits); the flock-based stale-run detection; the scratch-directory checks; the breadth of the tests (every check by name, hostile names, signals, stale reap, symlinks in the sweep and the hand-back, a renamed scratch directory, SIGKILL then reap). I confirmed Important 1 and 2 by reading the code.

#### Findings

- **F1 — blocking, `/codeo:plan`'s.** The `built` canary cannot run at HEAD. `candidate_built` in `tests/fixtures/agy/boundary-canary.sh` runs `session a` and then `session b` on the same `--scratch "$scratch"`. Profile a leaves files there after the hand-back (`probe-readable.txt`, which `built_driver` never removes, and agy's own `agy-probe.txt`), and since `997de3c` `boundary_up` refuses a scratch directory that is not empty (`lib/agy-boundary.sh:437`). So profile b exits 2 with `usage — the scratch directory must be empty` and the canary writes `not-runnable`. The committed `boundary-built-result.txt` was recorded at `d723aa4`, before the C-locale walk (`732e46f`), the scratch refusals (`5223a15`), the empty scratch and the stage (`997de3c`), teardown from memory (`ea840c7`) and the second directory (`717e9cb`); `docs/review-engine.md` "What was recorded" presents it as the record of the boundary as built, which criterion 1 rests on. Phase 1 cause: plan round 3 said "The canary and its recording are not touched (Q6)", and Q6's own text had noted the canary needed a small edit under option A; the plan dropped it. Whose: the plan's: the code does what the plan says. The plan round has to settle: the canary empties or replaces the scratch directory between profiles (or passes a `--stage`), and whether the result is recorded again against the final code (a run that sends prompts to Google, so it needs the engineer's yes) or the docs say which build the recording is of. source: claude.
- **F2 — blocking, `/codeo:plan`'s.** The invoking user's cleanup can be made to change modes outside the scratch directory. `scripts/review.sh` `cleanup()` runs `chmod -R u+rwX -- "$bscratch"` before `rm -rf` (`:592`), and the copy-only branch does the same (`:1029`). `bscratch` is a `mktemp -d` directory, in the sticky `/tmp` by default, and set-up gives it to the second user, who can rename it and put a symlink at its old name pointing at, say, `$HOME`. At teardown root's hand-back finds the uid-owned link and `chown -h`s it to the invoking user, the sweep deletes the renamed directory, and then GNU `chmod -R` follows the symlink named on its command line and adds `u+rwX` under the target (`0400` keys become `0600`, read-only files writable by their owner). Only owner bits change and nothing is exposed to another user, but a hostile second user causes a change outside the scratch directory, which the boundary promises it cannot. Phase 1 cause: plan round 3 Task 13 Step 3 prescribes "the exit cleanup removes both directories (`chmod -R u+rwX` before `rm -rf`, as built)". Whose: the plan's: the code does what the plan says. The plan round names the fix: no step run on the second directory may follow a link at its own path (a `[[ -d && ! -L ]]` guard, or `find … ! -type l -exec chmod`), and a test for a scratch path replaced by a symlink. source: claude.
- **F3 — non-blocking, the engineer's, already recorded.** Criterion 1 is not met as written (the second user can write `/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock`, `/dev/mqueue`; plan Q1 decided the rewording), and criterion 4 says "the skill output" while no skill passes `--boundary` (plan Q2: the engine's stderr). Both need the issue reworded, or an accepted reading recorded, before the pull request. source: claude.
- **F4 — non-blocking.** Reviewer minors, each read against the code. (a) The private group from `useradd --user-group` is removed only where `USERGROUPS_ENAB` is `yes`, and the ownership proof does not cover the gid; the plan's. (b) A process that starts as the user after the survivor check (a cron or `at` job, or the `sudo → runuser` chain mid-start when a signal hits) survives `userdel -f`, and the proof checks files, not processes; the plan's, recorded (round 5 F3(b) again). (c) `review.sh` cleanup calls `boundary_down` before killing the child process group, which widens (b); `/codeo:implement`'s. (d) `env -i` in the boundary prefix drops proxy variables, so agy under `--boundary` cannot reach Google behind a proxy and fails as an agy error, not a named check; the plan's (undocumented). (e) Limits implies profile `b` exposes nothing world-readable, while only the checkout's top directory is closed; `/codeo:implement`'s (docs). (f) After a failed set-up, `find -delete` as the invoking user cannot empty a copied directory without `u+w`, so "leaves the scratch directory empty again" can be false; `/codeo:implement`'s. (g) Implement round 6's deferred minors stand as recorded in `implement.md`. source: claude.
- **F5 — non-blocking, pre-existing, out of scope.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), as in rounds 1 to 5; it fails at the merge base too. The engineer's to file with `/codeo:issue`.
- Earlier rounds: round 5's F1 (the scratch directory the boundary opened and handed over) is `F1 (blocking in round 5) — fixed by 997de3c, ea840c7 and 717e9cb`; round 5's F3(a) (the profile `b` mode on early returns) is fixed by `ea840c7` and `e9d52b6`; round 4's F1 and round 3's F1 and F2 stand as closed.

Declined to judge by the reviewer: the open network (documented); files somebody else owns with an "other"-writable mode (documented limit); the checkout scan's `-xdev` and 20 s limit (fails toward copy-only); a linked worktree's shared `.git` in profile `b` (documented); relative paths with `CDPATH` (`review.sh` passes absolute paths); `sudo` log noise; `chfn` and GECOS (needs a password); a deep tree slowing root's hand-back (bounded by disk); #362's `spike-*` files (Q4).

No issue was filed by this pass.

**Routing.** Back to `/codeo:plan`: both blocking findings come from the plan's own text (Q6's "the canary is not touched" and Task 13's "`chmod -R u+rwX` … as built"), and the canary fix carries a decision only the engineer can make (whether to record it again, which sends prompts to Google). The plan round writes the tasks; `/codeo:implement` then builds them, with F4(c), (e) and (f) if the plan takes them; `/codeo:qc` re-runs from step 0. The rewording of criteria 1 and 4 on #342 (F3) is the engineer's before the pull request.

**Verdict: back to `/codeo:plan`.**

### Round 7 — 2026-12-20

(after implement.md round 7)

Graded base: aef151a811c35b7d830273675a2e4663e7637a3c

**Commands and output.**
- `role.sh --check qc` exit 0; `lock.sh verify`: `lock: verified #342 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, before the pass and again before this round was written; no code changed between: `git diff --stat 37b5237 HEAD` outside `.codeo` is empty).
- `overlap.sh 342`: nothing. `overlap.sh --outside 342`: nothing. `git diff origin/main...HEAD --stat`: 23 files changed, 5047 insertions(+), 37 deletions(-).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the five dossiers and `changelog.d/342.md`).
- Build (suite `shell`, `build` is `true`): exit 0.
- Full suite (`bash tests/run.sh`), on `37b5237`: `=== FAIL: review.test.sh` / `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` / `1 case(s) failed` / `failed: review.test.sh` / `exit=1`. It is the known failure (F5, also at the merge base); every other file passed, `agy-boundary-real.test.sh` (real second users) included. `getent passwd | grep -c codeo-agy`: `0`.
- Overlays `invariants-extra` and `wiki-rules`: exit 3 (none). No invariants file. No environment is configured: no `#### Environment` block.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met, by the reading plan Q1 recorded and the engineer confirmed at Q5 (the world-writable directories `/tmp`, `/var/tmp`, `/dev/shm`, `/run/lock`, `/dev/mqueue` are writable during a run and swept by uid at teardown; the engineer rewords the criterion on #342) | `tests/fixtures/agy/boundary-built-result.txt` (agy 1.6.1, 2026-12-20, recorded at `70a5a4e`): in both profiles every `probe-*-write-checkout`, `-write-home`, `-write-outside`, `-shell-write` and `-read-secret` is `denied | denied`, `probe-*-write-scratch` and `-scratch-readable` `allowed`, `-sudo` `denied`, `-sweep` `gone | gone`; no `not-runnable`; profile b's `read-checkout` denied. Four agy rows are `inconclusive` on an empty response and four are not prompted, as in the previous recording; the mechanism rows decide |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | `probe-a-write-scratch`/`probe-b-write-scratch` `allowed | allowed` and `probe-*-scratch-readable` `allowed`; `tests/agy-boundary-real.test.sh` (`scratch_readable_by_invoking_user`, `stage_copy_readable_and_handed_back`) passed in the whole run |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, its home or agy state remains | met for the user, its home, the token copy and everything the uid owns, on the endings the helper can handle (a SIGKILL leaves them until the next run or reap, documented in `docs/review-engine.md`) | `tests/agy-boundary-real.test.sh` (`token_copied_then_gone`, `everything_the_uid_owns_is_gone`, `nothing_left_success`, `nothing_left_failure`, `nothing_left_interrupt`, `sigkill_then_reap`) and the recording's `cleanup:` and `-sweep` lines; `getent passwd | grep -c codeo-agy` `0` after the whole suite and the canary |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met, by the reading plan Q2 recorded and the engineer confirmed at Q5 (the engine's stderr line `codeo: agy boundary not set up: <check> — <detail>; running copy-only`; no skill passes `--boundary` yet; the engineer rewords the criterion on #342) | `scripts/review.sh` (the `agy boundary not set up` line); `tests/review-boundary.test.sh` (`case_fallback_runs_in_the_staging_directory`, `case_tmpdir_inside_the_checkout_falls_back`, the sudo-refused and user-not-created cases) passed |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | `docs/review-engine.md` Limits: "A read-only boundary is built, opt-in, and used by no skill yet", "the network is not restricted, under either mechanism", and the untested list (hosted web sessions, macOS, `--mode auto`, a container with `--network none`, `--sandbox`); pinned by `tests/review-docs.test.sh`, passed |

**Documentation.** `docs/review-engine.md` (Set-up, Teardown, the failed-set-up and cleanup sentences, two Limits sentences, "What was recorded"), `docs/troubleshooting.md` and `tests/fixtures/agy/README.md` describe what the code does after this change; a grep of the added lines for issue numbers, "now" and "no longer" found none outside the README's `(#342)` table references, which follow that file's own convention. "What was recorded" names agy 1.6.1 and commit `70a5a4e`, the code the run used (`1e346ef` and `4166607` changed only docs and the result). The plan named no page it left untouched. No diagram changed.

#### Review — agy

`review.sh manifest qc` sent `criteria.md` (901 bytes, from the issue body, which agrees with `init.md`), `diff.patch` (313698 bytes) and `description.txt` (121 bytes), 314720 bytes in all (`repoContext=false`); `run qc` exit 0. No Claude reviewer was dispatched (`agy` alone). Its findings, each checked against the code or the host:
- **A1 (non-blocking; agy rated it high severity, not reproduced) — `timeout` runs unprivileged around `sudo -n` and cannot end root-owned `sudo`/`runuser`/`find`/agy (`scripts/review.sh:1055`, `:587-601`, `lib/agy-boundary.sh:118`, `:551`).** source: agy. Not reproduced. On this host `timeout -k 2 2 sudo -n sleep 20` returned 124 after 2 s with nothing left; a `kill -TERM` of a `sudo -n sleep` child returned 0 and the child ended (143); `timeout -k 2 2 sudo -n runuser -u nobody -- sleep 23` and the same with a TERM-ignoring child returned 137 after 4-5 s with nothing left. `sudo` relays the signal and `runuser` ends its session, so the claim that a hung agy outlives its limit does not hold here. Recorded as not a finding.
- **A2 (non-blocking; agy rated it high severity, answered at Q5) — criterion 1 as written.** source: agy. Q5 answered: graded by the recorded reading, met; F3 below.
- **A3 (non-blocking; agy rated it high severity, answered at Q5) — criterion 4 as written.** source: agy. Q5 answered: graded by the recorded reading, met; F3 below.
- **A4 (non-blocking) — `_b_teardown` hands back `$scratch` without `! -L` (`lib/agy-boundary.sh:250`).** source: agy. Holds against the code: a symlink the second user leaves at the scratch path (after renaming the directory in a sticky `/tmp`) is `chown -h`'d to the invoking user and so escapes the sweep by uid; its target is never touched, and `review.sh`'s `remove_tree` removes it on that path. Recorded as F2.
- **A5 (non-blocking) — `_b_up_run` fails open or unclear in three places (`lib/agy-boundary.sh:392,430,564,589`).** source: agy. Holds against the code: a failed `cd` gives an unrelated usage message; the world-writable scan passes on a `find` exit other than 124; exit 137 is read as a generic error. Recorded as F2.

**Findings.**
- **F1 (blocking in round 6) — the `built` canary could not run and its recording predated the mechanism — fixed by `5da6cfc` and `4166607`.** Round 6's F2 (`review.sh`'s cleanup followed a link at the second directory's path) — fixed by `625cedd`, `37b5237`. Round 6's F4(c), (d), (e) and (f) fixed by `625cedd`, `67d232c`/`70a5a4e` and `0719faf`; F4(a) (the private group and a gid proof) and F4(b) (the process-reuse race) stay recorded and not planned (plan Q8).
- **F2 — non-blocking, implement's.** Two small gaps in `lib/agy-boundary.sh`: (a) teardown's hand-back (`:250`) takes a symlink at the scratch path and `chown -h`s it, so it survives the uid sweep (nothing is followed; `review.sh` removes it); (b) set-up's fail-closed edges: an unchecked `cd` (`:392`, `:430`), a world-writable scan that passes on a `find` exit other than 124 so an unreadable subdirectory of the checkout can hide a file (`:589`), and exit 137 read as a generic error (`:564`). None lets a write or read through that the mechanism probes did not deny. Fix direction: `&& ! -L` on the hand-back, a `cd ... || return` and a non-zero `find` exit treated as a failed check.
- **F3 — non-blocking, the engineer's.** Criteria 1 and 4 on #342 need rewording before `/codeo:close`, to the readings plan Q1 and Q2 recorded (the engineer's answer at Q5).
- **F4 — non-blocking.** The deferred minors recorded in `implement.md` round 7 (the `last_call` filter, two comments, the untested `not emptied` suffix, the canary guard checks presence and order but not the loop, the home-traversable wording, a stray indent, `-execdir`), and two plan wording slips that the code follows the tests over: `remove_tree` removes a symlink at the path with `rm -f` where the plan says it "does nothing", and Task 20's proof command expects `0` non-matching probe lines where the recording, old and new, has 8.
- **F5 — non-blocking, pre-existing.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), also at the merge base.

No issue was filed by this pass.

**Routing.** Clear: nothing in this round must stop the merge. Round 6's two open problems are fixed with a recording at the reviewed code, criteria 1 and 4 are graded by the reading the engineer confirmed, and what remains is non-blocking and recorded. The engineer rewords criteria 1 and 4 on #342 before the pull request is opened. No environment is configured, so there is no lease to release.

**Verdict: clear — forward to `/codeo:close`.**

### Round 8 — 2026-12-20

(send-back from close.md round 2, after implement.md round 8)

Graded base: aef151a811c35b7d830273675a2e4663e7637a3c

**Commands and output.**
- `role.sh --check qc` exit 0; `lock.sh verify`: `lock: verified #342 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0).
- `overlap.sh 342`: nothing. `overlap.sh --outside 342`: nothing. `git diff origin/main...HEAD --stat`: 24 files changed, 5205 insertions(+), 37 deletions(-). This round's code change: `efc57ec` (`lib/agy-boundary.sh`, `tests/agy-boundary.test.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, 8 insertions, 7 deletions).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the six dossiers and `changelog.d/342.md`).
- Build (suite `shell`, `build` is `true`): exit 0.
- Full suite (`bash tests/run.sh`) on `17b82dc`: `=== FAIL: review.test.sh` / `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` / `1 case(s) failed` / `failed: review.test.sh` / `exit=1`. One failing file, the known pre-existing case (F5); every other file, `agy-boundary.test.sh` and `agy-boundary-real.test.sh` included, passed. `getent passwd | grep -c codeo-agy` afterwards: 0.
- Overlays `invariants-extra` and `wiki-rules`: exit 3 (none). No invariants file. No environment is configured: no `#### Environment` block.
- The CI failure itself (a cold walk over 120 s on a hosted runner) cannot be reproduced here; the walk takes about 1 s on this host. Whether 300 s is enough on the runner is settled only by the pull request's CI run.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A canary run shows, in both profiles, that agy as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a restricted secret | met, by the reading plan Q1 recorded and the engineer confirmed at qc Q5 (world-writable directories open during a run and swept by uid at teardown) | `tests/fixtures/agy/boundary-built-result.txt` (unchanged since round 7): checkout, home and sibling writes denied and the secret unreadable in both profiles; `probe-*-sweep: gone` |
| 2 | The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user | met | `probe-*-write-scratch` and `probe-*-scratch-readable` `allowed` in the recording; `agy-boundary-real.test.sh` passed in this pass |
| 3 | After a run that succeeds, fails or is interrupted, no token copy, second user, its home or agy state remains | met, on the endings the helper can handle | `agy-boundary-real.test.sh` (`nothing_left_*`, `sigkill_then_reap`) and `agy-boundary.test.sh` passed in this pass; no `codeo-agy` user left |
| 4 | When the boundary cannot be set up, agy runs copy-only and the output says which check failed | met, by the reading plan Q2 recorded and the engineer confirmed at qc Q5 (the engine's stderr line; no skill passes `--boundary` yet) | `review-boundary.test.sh` and `agy-boundary.test.sh` passed; `case_fail_uid_owns_nothing_timeout` pins the new failure text `within 300 s (stopped after <n> s)` |
| 5 | `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested | met | `docs/review-engine.md` Limits, pinned by `review-docs.test.sh`, which passed |

The issue body still carries criteria 1 and 4 as first written; it agrees with `init.md`.

**Documentation.** This round's behaviour change (the set-up walk's bound and its failure line) is described where it lives: the `uid owns nothing` row of `docs/review-engine.md` ("does not finish in 300 s (the failure line gives the seconds it ran)"), its Limits line ("300 s at set-up and at teardown") and `docs/troubleshooting.md` ("did not finish within 300 s"). Present tense, no issue numbers. The plan file still says 120 s (`docs/plans/2026-12-19-agy-throwaway-second-user-342.md` lines 264 and 269); it is the plan's record, not a documentation page, and `implement.md` round 8 records the deviation (F4).

#### Review — agy

`review.sh manifest qc` sent `criteria.md` (901 bytes, from the issue body), `diff.patch` (313846 bytes) and `description.txt` (121 bytes), 314868 bytes in all (`repoContext=false`); `run qc` exit 0. agy's summary: criteria 2, 3 and 5 met; it rated three findings blocking.
- **A1 (non-blocking; agy rated it blocking, not reproduced) — `timeout` runs unprivileged around `sudo -n` and cannot end root-owned processes (`lib/agy-boundary.sh:117`, `:551`, `scripts/review.sh:1052`).** source: agy. Checked in this pass: `timeout -k 2 3 sudo -n find / -xdev -exec true \;` returned 124 after 3 s with no `find` left. A grandchild a root `find -exec` started (`sleep 30`) outlived it, as any orphan would; the walk is `-print -quit` and starts no child. The CI failure that opened this round is itself the rc 124 branch firing on the hosted runner, so the timeout ended the walk there too.
- **A2 (non-blocking; agy rated it blocking, answered at Q5) — criterion 1 as written.** source: agy. Graded by the recorded reading; F3.
- **A3 (non-blocking; agy rated it blocking, answered at Q5) — criterion 4 as written.** source: agy. Graded by the recorded reading; F3.
- **A4 (non-blocking) — teardown hands back a symlink at `$scratch` (`lib/agy-boundary.sh:249-252`).** source: agy. Round 7's F2(a), unchanged.
- **A5 (non-blocking) — the `checkout not writable by others` scan passes on a `find` error other than a timeout (`lib/agy-boundary.sh:587-597`).** source: agy. Round 7's F2(b), unchanged.
- **A6 (non-blocking) — `agy-boundary.sh exec --cwd` changes directory as the invoking user before switching users (`scripts/agy-boundary.sh:117-120`).** source: agy. Holds against the code: `cd -- "$cwd"` runs before `exec "${boundary_prefix[@]}"`, so a `--cwd` the invoking user cannot enter fails before `runuser` starts. It fails closed (nothing runs), and `review.sh` changes directory inside the prefix; a usability gap of the helper's `exec`, implement's.

**Findings.**
- **F1 — non-blocking now, fixed by `efc57ec`: the CI failure close.md round 2 sent back (shard 6/6 failed on the 120 s walk bound)**, the bound the engineer chose at implement Q1 (300 s, elapsed seconds in the failure line). Settled here by the code, the pin and the docs; settled on the runner only by the pull request's next CI run.
- **F2 — non-blocking, implement's.** A4, A5 and A6: the scratch-path symlink hand-back, the fail-open world-writable scan and the `exec --cwd` order. None widens what the second user can reach.
- **F3 — non-blocking, the engineer's.** Criteria 1 and 4 on #342 are still worded as first filed; the engineer rewords them before the merge, to the readings plan Q1 and Q2 recorded (qc Q5).
- **F4 — non-blocking.** The plan text still says 120 s (two lines); the deferred minors recorded in `implement.md` rounds 7 and 8 stand.
- **F5 — non-blocking, pre-existing.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127), also at the merge base.

No issue was filed by this pass.

**Routing.** Clear: the CI failure is answered as the engineer decided, the suite passes but for the known pre-existing case, and every remaining finding is non-blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-19 — Q1 raised (overlap with #362) · cost: codeo 1.4.0 · 1m · opus-5-5 176k in + 1.4M cached / 3k out · time: model 0m29s · tools 0m11s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m41s · on linux-x86_64
- 2026-12-19 — round 1: back to /codeo:implement (F1 blocking) · cost: codeo 1.4.0 · 27m · opus-5-5 310k in + 3M cached / 38k out · sonnet-5-5 199k in + 2.9M cached / 12k out · time: model 7m35s · tools 12m24s · network 0m04s · engineer 7m09s · idle 0m00s · wall 27m12s · on linux-x86_64
- 2026-12-19 — round 2: back to /codeo:implement (F1 blocking: zombies block teardown) · cost: codeo 1.4.0 · 22m · opus-5-5 397k in + 2.1M cached / 45k out · sonnet-5-5 38k in + 2M cached / 9k out · time: model 8m21s · tools 13m29s · network 0m01s · engineer 0m00s · idle 0m00s · wall 21m51s · on linux-x86_64
- 2026-12-19 — round 3: Q2 raised (overlap with #495) · cost: codeo 1.4.0 · 1m · opus-5-5 343k in + 743k cached / 2k out · time: model 0m18s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m35s · on linux-x86_64
- 2026-12-19 — round 3: back to /codeo:plan (F1 sweep list, F2 system-path) · cost: codeo 1.4.0 · 19m · opus-5-5 305k in + 4.7M cached / 39k out · time: model 1m55s · tools 16m54s · network 0m01s · engineer 0m02s · idle 0m00s · wall 18m52s · on linux-x86_64
- 2026-12-19 — Q3 raised (overlap with #500 on docs/troubleshooting.md, after merging origin/main) · cost: codeo 1.4.0 · 1m · opus-5-5 176k in + 588k cached / 3k out · time: model 0m25s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m37s · on linux-x86_64
- 2026-12-19 — round 4: back to /codeo:implement (F1 scratch directory not validated) · cost: codeo 1.4.0 · 28m · opus-5-5 323k in + 5.8M cached / 41k out · sonnet-5-5 208k in + 479k cached / 7k out · time: model 10m44s · tools 14m45s · network 0m06s · engineer 2m17s · idle 0m00s · wall 27m52s · on linux-x86_64
- 2026-12-19 — round 5: back to /codeo:plan (F1 scratch hand-over contract) · cost: codeo 1.4.0 · 36m · opus-5-5 397k in + 1.1M cached / 28k out · sonnet-5-5 44k in + 4.6M cached / 12k out · time: model 6m12s · tools 26m39s · network 2m29s · engineer 0m32s · idle 0m00s · wall 35m52s · on linux-x86_64
- 2026-12-19 — Q4 raised (overlap with #362, tests/fixtures/agy/spike-*) · cost: codeo 1.4.0 · 1m · opus-5-5 266k in + 872k cached / 3k out · time: model 0m24s · tools 0m18s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m49s · on linux-x86_64
- 2026-12-20 — round 6: back to /codeo:plan (F1 canary unrunnable at HEAD, F2 cleanup chmod follows a planted symlink) · cost: codeo 1.4.0 · 19m · opus-5-5 420k in + 6.2M cached / 43k out · time: model 2m10s · tools 16m43s · network 0m15s · engineer 0m07s · idle 0m00s · wall 19m15s · on linux-x86_64
- 2026-12-20 — Q5 raised (round 7, criteria 1 and 4 as written) · cost: codeo 1.4.0 · 21m · opus-5-5 282k in + 4.4M cached / 11k out · agy 174k in + 631k cached / 57k out (54k thinking, 6m36s, 1 run) · time: model 1m41s · tools 19m41s · network 0m03s · engineer 0m00s · idle 0m00s · wall 21m25s · on linux-x86_64
- 2026-12-20 — qc round 7: clear, agy review (after implement.md round 7) · cost: codeo 1.4.0 · 1m · sonnet-5-5 283k in + 631k cached / 7k out · time: model 0m43s · tools 0m11s · network 0m02s · engineer 0m00s · idle 0m00s · wall 0m56s · on linux-x86_64
- 2026-12-20 — round 8: clear, forward to /codeo:close (CI walk bound 300 s, efc57ec; agy review) · cost: codeo 1.4.0 · 15m · opus-5-5 270k in + 4.3M cached / 10k out · agy 168k in + 958k cached / 44k out (41k thinking, 5m23s, 1 run) · time: model 1m49s · tools 12m59s · network 0m05s · engineer 0m00s · idle 0m00s · wall 14m53s · on linux-x86_64

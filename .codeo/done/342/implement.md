# Issue #342 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

Round 7 is done: plan round 4 (Tasks 16-20) is built and reviewed, which answers `qc.md` round 6's two blocking findings (F1, the canary could not run and its recording predated the final mechanism; F2, `review.sh`'s cleanup followed a link at the second directory's path) and the small F4 items the engineer took (Q8). Nothing is open; the next step is `/codeo:qc`. No environment is configured, so there is no deploy. The canary was recorded once, on the engineer's yes (plan Q7), at commit `70a5a4e`; it is not to be run again.

## Questions

### Q1 — CI failed on the `uid owns nothing` walk's 120 s bound. Raise it, and what else changes with it?

**Why it matters:** `/codeo:close` sent the pull request back because CI shard 6/6 failed (run 50563688158): `agy-boundary-real.test.sh`, first case `cannot_write` profile a, `uid owns nothing — that uid 1002 owns nothing outside its home could not be proved within 120 s`. Checked against the code: the walk is `timeout -k 5 120 … find <every real mount> -xdev -user <uid> -print -quit` (`lib/agy-boundary.sh:550`), and it fails closed on a timeout, which is the design. Evidence: the failure is only the first real-user case; profile b of the same case and every later case passed on the same runner, and each runs the same walk. A walk that is slow once and quick afterwards fits a cold filesystem cache on a hosted runner. It is a reading, not a measurement: the CI log carries no per-case timings, and the same walk takes 1.3 s here (131,202 entries). The 120 s figure is stated in `docs/review-engine.md` (the `uid owns nothing` row), pinned in `tests/agy-boundary.test.sh:335`, and in the plan, so changing it moves the documented design and is not an implementer's call. The teardown's own sweep already allows 300 s.
**Options:**
- *Raise the bound to 300 s, the teardown sweep's, and put the elapsed seconds in the failure line* (recommended): one number in `lib/agy-boundary.sh`, the docs row, and the pin in `tests/agy-boundary.test.sh`. If CI still fails, its log then shows the walk's real time, so the next round works from a measurement and not a reading. Cost: a set-up on a very slow disk waits up to 300 s before it falls back to copy-only.
- *Keep 120 s and make CI's real-user tests tolerant*: the test warms the filesystem cache first. Hides the slow walk from the one place it was seen, and a user's first run on a cold machine still falls back to copy-only.
- *Narrow the walk*: skip large mounts (for example the runner's tool cache). Weakens the proof the teardown's delete-by-uid rests on; that is a re-plan.

**Answer:**

Raise the bound to 300 s (recommended) to match the teardown sweep, include the elapsed seconds in the failure line, and update the docs row and test pin accordingly.

## Notes

- 2026-12-19 — the engineer approved, through two direct questions, recording the `built` canary (twelve short prompts to Google, no repository content) and one regeneration of it after a defect in the canary's own join; no further runs are approved.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-throwaway-second-user-342.md` (6 tasks) |
| Base | `origin/main` merged at the start of the round (`e087389`: 12 files changed on main, none of them this plan's) |
| Build | the `shell` suite's `build` is `true`: exit 0. (The full suite also ran: its only failure is `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, exit 127, which fails identically on the pre-change commit `2d92658`, so it is not from this change.) |
| Shared environment | none configured: no lease, no deploy |

**Built.** `lib/agy-boundary.sh` and `scripts/agy-boundary.sh` (`session`, `exec`, `reap`): a user `codeo-agy-<8 hex>` created with `sudo -n` per run, eleven ordered checks (platform, sudo, tools, sign-in token, profile b already active, user created, checkout write refused, home write refused, checkout not writable by others, sudo as the second user refused, checkout read, scratch writable), a flock-held state file so a SIGKILLed run is found and reaped by the next run, teardown on every handled ending. `scripts/review.sh run|manifest --boundary a|b`, passed by no skill, with the copy-only fallback line naming the failed check. Tests: `tests/agy-boundary.test.sh` (shims), `tests/agy-boundary-real.test.sh` (a real throwaway user), `tests/review-boundary.test.sh`. Canary candidate `built` and its recorded result `tests/fixtures/agy/boundary-built-result.txt` (agy 1.6.1: every mechanism probe as expected in both profiles; two agy probes inconclusive with empty responses, the mechanism probes deciding).

**Documentation changed.** `docs/review-engine.md` (banner, Contents, new section "The boundary", scratch-directory paragraph, Limits, Deferred work, sign-in bullet), `docs/troubleshooting.md` (the fallback entry and sign-in file names), `tests/fixtures/agy/README.md`, `changelog.d/342.md`.

**Deviations from the plan, and why.**
- Teardown order is kill, hand back scratch, sweep, restore mode, `userdel`: the hand-back moved before the sweep, because scratch lives under `/tmp` by default and sweeping first deleted agy's output (found by the real-user test). The engineer's detail (kill and sweep before `userdel`) still holds.
- The library copies every `antigravity-oauth-token*` file (agy 1.6.1 keeps `antigravity-oauth-token-unified`); the plan named only the 1.5.x file. Found when recording the canary.
- The passwd comment is `codeo-agy-boundary uid=<invoking uid>` and the orphan sweep is scoped to the invoking user (a global sweep could kill another user's live run).
- Two checks the plan did not list were added after the final review: `scratch writable` and a uid-collision scan under `checkout write refused`; the scratch directory is opened up only after the last check that can fail, and modes are restored on every failure return.
- The canary guard tolerates `inconclusive` and `n/a` on `probe-*-agy-*` lines only (the plan's wording required every line to match; the #325 recordings already carry inconclusive agy lines).
- `tests/review.test.sh` and `tests/review-pr.test.sh` changed only in the expected `usage()` string.
- The criterion-1 rewording on #342 is the engineer's to make (plan decision Q1); the issue text was not touched.

**Not done / limits.** Nothing ran against a hosted web session, macOS or `--network none`; the network is not restricted; the canary was recorded before the final fix wave, whose new checks the canary (which drives its own user) does not exercise, and the result file was not re-recorded. No agy review ran with `--boundary` end to end against a real signed-in agy beyond the canary.

### Round 2 — 2026-12-19

(send-back from qc.md round 1)

`sync-main.sh`: `the branch already contains origin/main`; `overlap.sh 342` printed nothing.

**Findings checked, then fixed.**
- **F1 (blocking).** Held on reading `lib/agy-boundary.sh`: the 3 s kill cap fell through to the root-run hand-back and sweep with no check that the user's processes were gone, and the hand-back passed full paths to `chown`. Fix, in `d39eda2`: teardown signals the user's processes once as the user (`runuser -u <user> -- kill -KILL -1`), then runs the capped `pkill` loop, then requires `pgrep -u <uid>` to find nothing. With a survivor it runs no root step on a path the user owns (no hand-back, no sweep, no `userdel`, no home removal), keeps the state file so the next run retries, and prints `codeo: agy boundary: processes of <user> survive the kill; the next run retries`. The checkout's mode is restored even then, because the run is over and that file is the invoking user's own. The hand-back uses `find … -execdir chown -h -- <uid:gid> {} +`.
- **F2.** `docs/review-engine.md`: the "cannot write the checkout or the invoking user's home" sentence now names what is probed (the checkout and the top of the home) and says a world-writable file elsewhere under that home stays writable; the profile `b` bullet says a linked worktree's shared git directory stays readable; the Teardown paragraph describes the survivor gate and `-execdir` and no longer says the hand-back "never follows a symlink".
- **F3, F4, F5.** Not asked for a change. F3 (the two `usage()` strings in `tests/review.test.sh` and `tests/review-pr.test.sh`, outside the footprint) is the plan's to widen, not a code change; F4 stays recorded; F5 is the pre-existing `review.test.sh` failure.

**Tests.** New `case_survivor_blocks_root_steps` in `tests/agy-boundary.test.sh` (shim `flag.survivor` makes `pkill` and `pgrep` report a match): it failed on 8 assertions before the fix and passes after; the existing order case still checks kill, `pgrep`, hand-back, sweep, `userdel` in sequence. Two `runuser` assertions (in `tests/agy-boundary.test.sh` and `tests/review-boundary.test.sh`) now select the `runuser … env -i` line, since the new `runuser … kill` line is logged first; their expected patterns are unchanged. `bash tests/run.sh agy-boundary review-boundary review-docs links changelog docs env-docs skills agy-fixtures`: no FAIL lines, the real-user file included; shellcheck clean; `getent passwd | grep -c codeo-agy` is 0.

**Review.** One sonnet reviewer on the fix diff: no Critical or Important findings. Minors it recorded, not fixed: `pgrep` also matches a zombie of the user (a container whose PID 1 does not reap would then block teardown on every run); a missing `pgrep` reads as "no survivor" (it is not in the tool-presence check, `pkill` is); `-execdir` refuses a `PATH` with a relative or empty entry, which skips the hand-back safely; a kept state file re-applies the recorded checkout mode on each retry. No real-user survivor case was added: a real survivor cannot be arranged safely.

**Build.** Suite `shell`, `build` is `true`: exit 0. No documentation page beyond `docs/review-engine.md` changed. No environment is configured, so no deploy.

### Round 3 — 2026-12-19

(send-back from qc.md round 2)

`sync-main.sh`: `the branch already contains origin/main`; `overlap.sh 342` printed nothing.

**Findings checked, then fixed.**
- **F1 (blocking).** Held on reading `lib/agy-boundary.sh`: the survivor gate was `pgrep -u <uid>`, which lists zombie processes and, without `sudo`, cannot see another user's processes under `/proc` mounted `hidepid=1|2`. Fix, in `881f1f0`: the gate runs `sudo -n ps -u <uid> -o stat=` and counts a process as live when its state does not start with `Z`, so a zombie (which runs nothing and holds no file, and which a PID 1 that never reaps keeps forever) no longer holds teardown back, and every process of the user is seen whatever `/proc` is mounted with. `ps` joins the tool-presence check (`tools`). A live process still blocks every root step on a path the user owns, keeps the state file and prints the same line as in round 2.
- **F2.** (a) `scripts/review.sh` cleanup runs `chmod -R u+rwX -- "$scratch"` on a boundary run before `rm -rf`, so a directory agy set to mode 000 no longer leaves the staged input in `/tmp`; (b) the two root `find` calls run under `sudo -n env PATH=/usr/sbin:/usr/bin:/sbin:/bin`, so a relative or empty entry in the caller's `PATH` cannot make `-execdir` refuse, and a failed hand-back prints `codeo: agy boundary: could not hand back the scratch directory`; (c) the comment above the sweep names the three directories. `docs/review-engine.md` (the Teardown paragraph and the `tools` row) says the same.
- **F3, F4, F5, F6.** Not asked for a change: F3 (the command line in `sudo`'s log) is the plan's and recorded; F4 stays recorded; F5 and F6 are the pre-existing `review.test.sh` failure and the `meta.test.sh` flake.

**Tests.** New `case_zombie_does_not_block_teardown` (a zombie only: hand-back, sweep and `userdel` all run, state removed), `case_handback_failure_is_reported`, `case_fail_tools_ps`; `case_survivor_blocks_root_steps` and `case_teardown_order` now go through a `ps` shim (`flag.survivor`: a live process; `flag.zombie`: zombies only). The zombie case cannot fail against the old `pgrep` code because that shim is gone; the pair of cases catches both a revert to `pgrep` and a removal of the `Z` filter, and the implementer showed the zombie fact with a real zombie (`pgrep` lists it, `ps` reports stat `Z`). F2a (the mode-000 directory) has no test: a faithful one needs a real directory owned by the second user. `bash tests/run.sh agy-boundary review-boundary review-docs links changelog docs env-docs skills agy-fixtures`: no FAIL lines, the real-user file included; shellcheck clean; `getent passwd | grep -c codeo-agy` is 0.

**Review.** One sonnet reviewer on the fix diff: no Critical or Important findings. Unverified by reading: that `userdel -r -f` succeeds with only zombies of the user left (shadow-utils' busy check is skipped by `-f`; the real-user suite has not seen a zombie). Minors recorded, not fixed: `tests/agy-boundary-real.test.sh:107` still counts the user's processes with `pgrep -u`, which includes zombies, so in a container without an init that assertion could fail after a clean teardown; `ps -u` and `pkill -u` select by effective uid (unchanged); the `ps` shim ignores its arguments (the order assertion pins the exact line).

**Build.** Suite `shell`, `build` is `true`: exit 0. No documentation page beyond `docs/review-engine.md` changed. No environment is configured, so no deploy.

### Round 4 — 2026-12-19

(after plan.md round 2)

`sync-main.sh`: `the branch already contains origin/main`; `overlap.sh 342` printed nothing. The plan file `docs/plans/2026-12-19-agy-throwaway-second-user-342.md` was committed (`5f9358a`) before the round started, as the engineer asked.

**Built.**
- **Task 7 (`64850fc`, `651daf7`, `12426eb`, `732e46f`).** `lib/agy-boundary.sh` has the set-up check `uid owns nothing` (after `user created`), which proves the new uid owns nothing on any real mounted filesystem outside its home and the useradd mail spool, and records `proved=1` in the state file. Teardown, only with `proved=1` and no live process left, hands back the scratch directory (`find -execdir chown -h`, no link followed), deletes everything the uid owns depth first from per-mount start points (never `/proc`, `/sys` or the other pseudo filesystems), removes the uid's System V IPC objects (root first, then the user itself where root lacks the capability), restores the checkout mode, then `userdel -r -f`. `ipcrm` joined the `tools` check; the old uid-collision scan inside `checkout write refused` is gone; `tests/agy-boundary.test.sh` no longer carries the system `PATH` literal (`qc.md` round 3, F2).
- **Task 8 (`d723aa4`).** The canary probes `/run/lock` and a POSIX message queue in `/dev/mqueue` (through optional `python3` `ctypes`, skipped cleanly without it); recorded once, exit 0: `write-runlock` and `write-mqueue` `allowed | allowed`, `sweep` `gone | gone`, in both profiles.
- **Task 9 (`1a73e45`, `9075278`).** `docs/review-engine.md` (the checks table, `tools` row, diagram, Teardown, What was recorded, Limits), `docs/troubleshooting.md`, `tests/review-docs.test.sh` pins, `changelog.d/342.md`, and the canary comments and fixtures README wording.

**Review.** Task 7 went through a scoped sonnet review and three fix rounds, each verified: (1) the ownership check failed open when `find` printed nothing but failed, so it now fails closed on a walk it could not run or read (only vanished-file lines are tolerated); (2) its stderr file moved beside the state file so a signal cannot leak it, the tolerated line is matched exactly, and per-user desktop FUSE mounts (`fuse.portal`, `fuse.gvfsd-fuse`, `fuse.gvfs-fuse-daemon`) are skipped, because root is refused there; (3) the walk runs in the C locale and accepts typographic quotes, found when the parallel runner churned `/tmp` and `find` printed `‘…’` (the unit tests used ASCII quotes). A final round review of Tasks 8-9 and the last fix: no Critical or Important findings; its wording minors were fixed in `9075278`. Left unfixed, recorded: a canary re-record on a host without `python3` would fail the key-order guard, and `/dev/mqueue` or `/run/lock` missing would record `allowed | denied`.

**Deviations from the plan.** (a) The FUSE types above are skipped in the walk, a call the plan did not make; the docs name it. (b) The plan's proof for Task 8, an `awk` that prints `0`, prints `8` before and after, because inconclusive agy rows are allowed by design: a defect in the plan's proof, not in the result. (c) Task 10, the whole suite, is not run here (implement builds only); the targeted set `bash tests/run.sh agy-boundary review-boundary system-path review-docs links changelog docs env-docs skills agy-fixtures` printed `all cases passed` twice in the parallel runner, shellcheck is clean on the touched files, and `getent passwd | grep -c codeo-agy` printed `0`.

**Build.** Suite `shell`, `build` is `true`: exit 0. Documentation pages changed: `docs/review-engine.md`, `docs/troubleshooting.md`. No environment, so no deploy.

### Round 5 — 2026-12-19

(send-back from qc.md round 4)

`sync-main.sh`: `the branch already contains origin/main`; `overlap.sh 342` printed nothing. The round-4 dossier commit that the failed push left local was pushed first.

**Findings checked, then fixed.**
- **F1 (blocking).** Held on reading `lib/agy-boundary.sh`: after canonicalising, the only guards on the scratch directory were "both directories exist" and "no newline", and the `chmod -R a+rX` and root `chown` followed. `boundary_up` now refuses with return 2 and `usage — <reason>`, before the platform check and before any state change, unless the scratch directory is owned by the invoking user, is not `/`, is neither the home nor an ancestor of it, is neither the checkout nor an ancestor of it, and is not inside the checkout (`5223a15`). `scripts/review.sh` turns that into `codeo: agy boundary not set up: usage — …; running copy-only` and `scripts/agy-boundary.sh` into a usage error with exit 2, so a `TMPDIR` inside the checkout now falls back to copy-only.
- **F2.** Not asked of this skill: the rewording of criterion 1 on #342 is the engineer's.
- **F3, F4, F5.** Not asked for a change. F3(a), the world-writable scan passing on `find` exit 1, stays as it is: a directory the invoking user cannot read is, in practice, one the second user cannot traverse either, so a pass there is sound; the rest of F3 (the group id in the ownership proof, the scratch directory's modes after a CLI run, a hard link to the token copy, a failed sweep still removing the user, the orphan reap under another state directory) are recorded, not planned. F4 is the pre-existing `review.test.sh` failure; F5 is the canary re-record on a host without `python3` and the plan's Task 8 proof.

**Tests.** Eight new cases in `tests/agy-boundary.test.sh`: six refusals (scratch is the home, an ancestor of the checkout, the checkout, inside the checkout, `/`, not owned by the invoking user) that each assert return 2, the `usage — ` reason, an unchanged mode and owner, no `useradd` or `sudo` call and no user; and two accepted cases (a name that only shares a prefix with the checkout, and a scratch directory under the home). A pin for the new sentence is in `tests/review-docs.test.sh`. The first run of the targeted set found a registration typo in the case list (two names run together, status 127); it was fixed, and then `bash tests/run.sh agy-boundary review-boundary system-path review-docs links changelog docs env-docs skills agy-fixtures` printed `all cases passed`. Shellcheck is clean on the touched files, and `getent passwd | grep -c codeo-agy` printed `0`. A check that the new cases fail without the fix, by reverting the library file, was blocked by the permission gate and not run; the reviewer traced each assertion instead.

**Review.** One sonnet scoped review of `5223a15`: no Critical or Important findings. Minor, left as they are: the `/` case accepts either reason, so as a non-root user it exercises the ownership rule and the `/` rule cannot be told from its absence (the home rule refuses `/` anyway); the not-owned case skips as root; the accepted-under-home case only asserts that the return is not 2; and with `$HOME` empty the home rule compares against the current directory (the library already depends on `$HOME` elsewhere).

**Documentation.** `docs/review-engine.md` gains a paragraph, "The scratch directory.", before "Set-up." in The boundary: the rules above, and that a refused one is a usage error (copy-only under `review.sh`). `changelog.d/342.md` stays true and is unchanged.

**Build.** Suite `shell`, `build` is `true`: exit 0. No environment is configured, so no deploy.

### Round 6 — 2026-12-19

(after plan.md round 3)

`sync-main.sh`: `the branch already contains origin/main`; `overlap.sh 342` printed nothing. The plan file (`964ef5a`) was committed before the round.

**Built, one task per commit, each reviewed by a sonnet task reviewer.**
- **Task 11, `997de3c`.** `boundary_up <profile> <checkout> <scratch> <agy> [<stage>]`: the scratch directory must be a real directory (not a symlink), empty (dotfiles included) and owned by the invoking user, besides round 4's refusals; the stage directory must be a real directory and may not contain, or lie inside, the scratch directory. Every refusal is a `usage — ` return 2 before any `sudo` call. The set-up copies the stage with `cp -R -P` as the invoking user, makes the copies readable (`find … ! -type l -exec chmod a+rX`, the top directory's mode untouched) and gives the copies and the top directory to the second user with `find -xdev -exec chown -h`; `_b_scratch_modes` and `_b_scratch_restore` are gone, and a failed set-up after the copy hands back and empties the scratch directory. `scripts/agy-boundary.sh session` takes `--stage`. New cases for each refusal, the copy without following links, the emptied directory after a failure, and two real-user cases (a staged file readable by the second user and handed back; a scratch directory renamed by the user is swept). Review: approved, no Critical or Important.
- **Task 12, `ea840c7`, `e9d52b6`.** `boundary_down` takes user, uid, home, checkout, mode, profile, scratch and the proof from variables `boundary_up` set; the state file is read by path only by a later run's reap. The profile `b` checkout mode is restored on every return of `_b_teardown`, the "uid mismatch" and "unusable uid" ones included (they skip the kill, the sweep and `userdel`). Review found one Important: the case meant for the unusable-uid branch reached the mismatch branch twice; one fix round (`e9d52b6`) made it a real case (the `uid=` line stripped, passwd uid `0` and `x`); the scoped re-review approved.
- **Task 13, `717e9cb`.** `review.sh --boundary` makes a second empty temporary directory after the listing is written, passes it as the scratch directory and the staging directory as the stage, and runs agy there; a failed check removes it and agy runs copy-only in the staging directory as before; the exit cleanup removes both. `tests/fixtures/agy-boundary-shims.sh` (outside the plan's file list for this task) gained one clause so the fake `ls` treats a directory the fake `chown` handed to the second user as readable, which a real chown gives. Review: approved.
- **Task 14, `1be1fc5`.** `docs/review-engine.md`: the scratch-directory paragraph, Set-up, Teardown, the diagram and Limits describe the above; `tests/review-docs.test.sh` pins them (the one pin the rewording broke is rewritten, not removed). `changelog.d/342.md`, `docs/troubleshooting.md` and the fixtures README stay true and are unchanged. Review: approved.

**qc.md round 5, what was and was not taken.** F1 fixed by Tasks 11-13. F3(a) fixed by Task 12. F2 (criterion 1) is the engineer's; F3(b)-(e) and F4 are recorded and not planned.

**Rulings.** One, at the pre-flight scan: Task 11's proof runs `agy-boundary` and `system-path` and leaves `review-boundary` to Task 13, because until Task 13 `review.sh` passes a non-empty scratch directory and falls back copy-only (it costs nothing if wrong: Task 13 runs `review-boundary`).

**Deferred minors** (from the task reviews; none blocks): the silent `find -delete` after a hand-back that could not run (`lib/agy-boundary.sh`, Task 11); a signal during the copy in the CLI skips the emptying (Task 11); the hard-link case does not compare inodes (Task 11); the sweep is not visible in `teardown_ignores_a_rewritten_state_file` (Task 12; `teardown_without_a_state_file` covers it); `scripts/review.sh` comments at the boundary launch still say "the scratch directory" where agy's directory is the second one, and the in-checkout test of the second directory is skipped without a one-line comment saying why when `$top` is empty (Task 13); the page says `chmod -R a+rX` where the code is `find … ! -type l -exec chmod a+rX`, the Teardown sentence about a renamed scratch directory says the same thing twice, and `docs/troubleshooting.md` could name the `cannot copy` and `cannot hand` messages (Task 14).

**Tests.** `bash tests/run.sh agy-boundary review-boundary system-path review-docs links changelog docs env-docs skills agy-fixtures` printed `all cases passed` (exit 0, real-user cases included); `getent passwd | grep -c codeo-agy` printed `0`. The whole suite and the criteria are `/codeo:qc`'s.

**Documentation.** `docs/review-engine.md` only, as above.

**Build.** Suite `shell`, `build` is `true`: exit 0. No environment is configured, so no deploy.

### Round 7 — 2026-12-20

(after plan.md round 4)

`sync-main.sh`: `merged origin/main (1 commit(s))`, `also changed on main: docs/troubleshooting.md` (not a file this round touches; the beside-#495/#500 clauses stand); `overlap.sh 342` printed nothing. The plan file (`3e9a437`) was committed on the engineer's yes before the round.

**Built, one task per commit, each reviewed by a sonnet task reviewer.**
- **Task 16, `625cedd`.** `scripts/review.sh` `remove_tree <dir>`: for a real directory it makes the entries removable with `find ! -type l -exec chmod u+rwX` and runs `rm -rf`; a symlink at the path is removed with `rm -f` (the link only, never its target). It replaces every `chmod -R u+rwX` on `$scratch` and `$bscratch` (cleanup and the failed-set-up branch). `cleanup` ends the agy child's process group before `boundary_down`. Three tests in `tests/review-boundary.test.sh`: a replaced directory in the boundary run and in the copy-only fallback leaves a victim directory's modes and files unchanged, and the group is ended before the first `pkill`.
- **Task 17, `0719faf`.** A failed set-up makes the copies removable (`find ! -type l -exec chmod u+rwX`) before emptying the scratch directory, and says `; the scratch directory was not emptied` when anything is left. Test: a stage with a `0555` directory and a symlink to an outside `0400` file.
- **Task 18, `5da6cfc`.** `candidate_built` empties the scratch directory (no-follow `chmod`, then `find -delete`) before each profile's `session`; a structural guard in `tests/agy-fixtures.test.sh` pins it.
- **Task 19, `67d232c`, `70a5a4e`, `1e346ef`.** `docs/review-engine.md` and the `boundary` pins in `tests/review-docs.test.sh`: Set-up (`chmod a+rX` over the copies, links skipped), Teardown (the renamed-directory clause once), the failed-set-up sentence, `review.sh`'s cleanup order, and two Limits sentences (profile `b`'s remaining exposure; the empty environment, so proxy variables are not passed). One fix round: the reviewer found a proxy-failure prediction written as fact (`agy fails as an agy error`); it now says only that such a host may not be able to reach the network from agy.
- **Task 20, `4166607`.** `bash tests/fixtures/agy/boundary-canary.sh built`, run once on the engineer's yes (plan Q7): exit 0, status `recorded`, no `not-runnable`, agy 1.6.1, 2026-12-20, `getent passwd | grep -c codeo-agy` 0 afterwards. Every `probe-*` row matches the previous recording; only the date and the wording of agy's replies differ. The docs name the version and the commit the run used (`70a5a4e`; `1e346ef` and `4166607` changed only docs and the result).
- **Final review and one fix wave, `37b5237`.** A whole-range review found no Critical issue and two Important: the docs said a failed set-up "leaves the scratch directory empty" without the case where the code says it could not, and the two replaced-directory tests did not assert that the replacement happened. Both fixed (the new assertion was shown to fail when the stub's `mv`/`ln` is disabled), plus the `remove_tree` comment. The scoped re-review approved.

**qc.md round 6, what was and was not taken.** F1 fixed by Tasks 18 and 20; F2 by Task 16; F4(c) by Task 16, F4(f) by Task 17, F4(d) and (e) by Task 19. F4(a) (the private group and a gid proof) and F4(b) (the process-reuse race) are recorded and not planned (plan Q8). F3 (criteria 1 and 4 on the issue) is the engineer's.

**Deviations from the plan.** (1) Task 16: `remove_tree` removes a symlink at the path with `rm -f` where the plan text says it "does nothing for a path that is not a real directory"; the plan's own test requires no link left in `$TMPDIR`, so the plan text and its test conflicted, and the code follows the test. (2) Task 20's proof command (`awk … bad`) expects `0` non-matching probe lines, but the recording, old and new, has 8 (four agy rows inconclusive on an empty response, four not prompted): a wording defect in the plan, not in the code. The other proofs (`not-runnable` count 0, complete result) hold.

**Deferred minors** (from the task reviews and the final review; none blocks): `last_call` drops every `find` line (Task 16); two over-wide or misplaced comments in `scripts/review.sh` (Task 16); the `; the scratch directory was not emptied` suffix has no test (Task 17); the structural guard checks presence and order before the first `session`, not that the lines sit inside the `for p` loop, and `set -e` aborts the canary if `find -delete` fails (Task 18); the profile `b` sentence about world-readable home files holds where the home is traversable, and a stray indent on the `ipcrm` line in `tests/review-docs.test.sh` (Task 19); `-execdir` for the two `find -exec chmod` calls (final review).

**Tests.** `bash tests/run.sh agy-boundary review-boundary system-path review-docs links changelog docs env-docs skills agy-fixtures` printed `all cases passed` (exit 0, real-user cases included) at `37b5237`; `getent passwd | grep -c codeo-agy` printed `0`; shellcheck on the touched shell files printed nothing. The known `review.test.sh` failure (`run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, exit 127) is not run by this set and is `qc.md` F5.

**Documentation.** `docs/review-engine.md` only, as above; `tests/review-docs.test.sh` pins it.

**Build.** Suite `shell`, `build` is `true`: exit 0. No environment is configured, so no deploy.

### Round 8

2026-12-20

(send-back from close.md round 2)

CI run 50563688158 on #505 failed shard 6/6 (`agy-boundary-real.test.sh`, first case): the `uid owns nothing` walk did not finish in 120 s on the hosted runner. Checked against the code first: the walk and its fail-closed timeout are as designed; the evidence (only the first case failed, the same walk passed in every later case, 1.3 s over 131,202 entries here) fits a cold filesystem cache but is a reading, not a measurement. The bound is documented design, so it was raised as Q1 and the engineer answered: raise it to 300 s to match the teardown sweep, put the elapsed seconds in the failure line, update the docs row and the test pin.

**Built, `efc57ec`** (one sonnet implementer; the controller read the whole diff): `lib/agy-boundary.sh` walks under `timeout -k 5 300` and the timeout failure reads `... could not be proved within 300 s (stopped after <n> s)`; `tests/agy-boundary.test.sh` pins the new text; `docs/review-engine.md` (the `uid owns nothing` row and the Limits line, now "300 s at set-up and at teardown") and `docs/troubleshooting.md` say 300 s. If CI still fails, its log now carries the real walk time.

**Deviation from the plan text.** The plan file (`docs/plans/2026-12-19-agy-throwaway-second-user-342.md`, lines 264 and 269) still says 120 s. The plan's text is `/codeo:plan`'s and was not edited; the code, docs and test follow the engineer's answer. No separate scoped reviewer was dispatched for this six-line change; `/codeo:qc` reviews it.

**Tests.** `bash tests/run.sh agy-boundary review-boundary system-path review-docs links changelog docs env-docs skills agy-fixtures` printed `all cases passed`; `tools/shellcheck.sh` on the two code files exit 0; `getent passwd | grep -c codeo-agy` printed 0. The real-user tests ran on this host; the CI failure itself cannot be reproduced here (cold cache on a hosted runner).

**Build.** Suite `shell`, `build` is `true`: exit 0. No environment is configured, so no deploy.

## Log

- 2026-12-19 — implemented: docs/plans/2026-12-19-agy-throwaway-second-user-342.md, 6 tasks, 5 task fix rounds, 1 final fix wave · cost: codeo 1.4.0 · 112m · sonnet-5-5 1.6M in + 39.3M cached / 320k out · time: model 89m58s · tools 12m53s · network 0m05s · engineer 9m16s · idle 0m00s · wall 112m12s · on linux-x86_64
- 2026-12-19 — implemented round 2: send-back from qc.md round 1 (F1, F2) · cost: codeo 1.4.0 · 7m · sonnet-5-5 140k in + 4.4M cached / 28k out · time: model 7m09s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m26s · on linux-x86_64
- 2026-12-19 — implemented round 3: send-back from qc.md round 2 (F1, F2) · cost: codeo 1.4.0 · 6m · sonnet-5-5 136k in + 3.9M cached / 23k out · time: model 5m56s · tools 0m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 6m05s · on linux-x86_64
- 2026-12-19 — implemented round 4: plan round 2 Tasks 7-9 (after plan.md round 2) · cost: codeo 1.4.0 · 47m · sonnet-5-5 763k in + 21.1M cached / 124k out · time: model 42m20s · tools 5m00s · network 0m04s · engineer 0m00s · idle 0m00s · wall 47m24s · on linux-x86_64
- 2026-12-19 — implemented round 5: qc round 4 F1, scratch directory validated (send-back from qc.md round 4) · cost: codeo 1.4.0 · 10m · sonnet-5-5 146k in + 5.8M cached / 28k out · time: model 4m11s · tools 3m25s · network 0m14s · engineer 2m09s · idle 0m00s · wall 9m59s · on linux-x86_64
- 2026-12-19 — implemented round 6: plan round 3 Tasks 11-14, scratch directory emptied and filled from a stage (after plan.md round 3) · cost: codeo 1.4.0 · 42m · sonnet-5-5 629k in + 15.3M cached / 107k out · time: model 39m20s · tools 2m23s · network 0m04s · engineer 0m00s · idle 0m00s · wall 41m47s · on linux-x86_64
- 2026-12-20 — implemented round 7: plan round 4 Tasks 16-20, cleanup never follows a link, the canary recorded once more (after plan.md round 4) · cost: codeo 1.4.0 · 30m · sonnet-5-5 882k in + 15.9M cached / 95k out · time: model 21m28s · tools 7m24s · network 0m09s · engineer 1m16s · idle 0m00s · wall 30m17s · on linux-x86_64
- 2026-12-20 — implement round 8 stopped at step 4: send-back from close.md round 2 (CI shard 6/6), Q1 raised · cost: codeo 1.4.0 · 1m · sonnet-5-5 207k in + 1.6M cached / 4k out · time: model 0m36s · tools 0m14s · network 0m10s · engineer 0m00s · idle 0m00s · wall 1m00s · on linux-x86_64
- 2026-12-20 — implemented round 8: send-back from close.md round 2, CI shard 6/6, uid walk bound 300 s (send-back from close.md round 2) · cost: codeo 1.4.0 · 5m · sonnet-5-5 78k in + 2.4M cached / 8k out · time: model 3m31s · tools 0m12s · network 0m03s · engineer 1m34s · idle 0m00s · wall 5m20s · on linux-x86_64

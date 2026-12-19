# Issue #342 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

Round 5 is done: `qc.md` round 4's one blocking finding (F1, the unvalidated scratch directory) is fixed and reviewed. Nothing is open; the next step is `/codeo:qc`. No environment is configured, so there is no deploy. The canary was recorded once, in round 4, as the engineer approved; it was not run again.

## Questions

None.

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

## Log

- 2026-12-19 — implemented: docs/plans/2026-12-19-agy-throwaway-second-user-342.md, 6 tasks, 5 task fix rounds, 1 final fix wave · cost: codeo 1.4.0 · 112m · sonnet-5-5 1.6M in + 39.3M cached / 320k out · time: model 89m58s · tools 12m53s · network 0m05s · engineer 9m16s · idle 0m00s · wall 112m12s · on linux-x86_64
- 2026-12-19 — implemented round 2: send-back from qc.md round 1 (F1, F2) · cost: codeo 1.4.0 · 7m · sonnet-5-5 140k in + 4.4M cached / 28k out · time: model 7m09s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m26s · on linux-x86_64
- 2026-12-19 — implemented round 3: send-back from qc.md round 2 (F1, F2) · cost: codeo 1.4.0 · 6m · sonnet-5-5 136k in + 3.9M cached / 23k out · time: model 5m56s · tools 0m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 6m05s · on linux-x86_64
- 2026-12-19 — implemented round 4: plan round 2 Tasks 7-9 (after plan.md round 2) · cost: codeo 1.4.0 · 47m · sonnet-5-5 763k in + 21.1M cached / 124k out · time: model 42m20s · tools 5m00s · network 0m04s · engineer 0m00s · idle 0m00s · wall 47m24s · on linux-x86_64
- 2026-12-19 — implemented round 5: qc round 4 F1, scratch directory validated (send-back from qc.md round 4) · cost: codeo 1.4.0 · 10m · sonnet-5-5 146k in + 5.8M cached / 28k out · time: model 4m11s · tools 3m25s · network 0m14s · engineer 2m09s · idle 0m00s · wall 9m59s · on linux-x86_64

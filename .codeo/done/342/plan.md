# Issue #342 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

Plan round 4 is written and approved: `docs/plans/2026-12-19-agy-throwaway-second-user-342.md`, Tasks 16-21 (modified, unstaged). Nothing is open. Next: `/codeo:implement`. Task 20 records the canary once, on the engineer's yes in Q7.

## Questions

### Q1 — The second user can write `/tmp`, `/var/tmp` and `/dev/shm`. Reword the first criterion, or hold it as written?

**Why it matters:** the first acceptance criterion says agy "cannot write … anywhere outside the scratch directory". The #325 findings note already flags that this is broader than what was proved: any OS user can write the world-writable directories, and the note says the build "must either confine world-writable directories separately or reword the criterion". Probed today in this container: `sudo unshare -m` fails with `Operation not permitted`, so a private `/tmp` for the second user (a mount namespace) cannot be built here, even as root. That leaves no kernel-enforced way to close those directories where codeo runs. What can be built is a sweep: on every handled exit, delete every file the throwaway user owns under `/tmp`, `/var/tmp` and `/dev/shm`. A sweep cleans up; it does not stop the write (agy could park a copy of its own sign-in token there for the length of the run). The issue's text is yours to edit; the plan does not touch it.
**Options:**
- *reword and sweep* (recommended): you edit the criterion on #342 to name what is enforced (the checkout, the invoking user's home, and everything else the invoking user owns), the canary adds probes for the three world-writable directories and records them as `writable, swept`, the sweep is built, and `docs/review-engine.md` Limits says they are writable during a run.
- *hold as written*: the criterion stays and the mechanism cannot meet it in the dev container; the build would have to stop, or switch to the container mechanism the issue rules out.
- *reword, no sweep*: as the first, without the deletion; whatever agy leaves in those directories stays until someone removes it.

**Answer:**
Reword and sweep. The engineer updates criterion 1 on #342 to name what is kernel-enforced (the checkout, the invoking user's home, and everything else owned by the invoking user), with `/tmp`, `/var/tmp` and `/dev/shm` documented as writable during a run and swept on exit. Suggested wording: "...cannot write into the checkout, the invoking user's home directory, or any other path owned by the invoking user outside the scratch directory, and cannot read a secret file with restrictive permissions; world-writable directories (`/tmp`, `/var/tmp`, `/dev/shm`) are probed and recorded as writable during the run and swept on exit."

Three details for the Notes design calls:
1. Kill + sweep before `userdel`: on normal teardown and stale-user cleanup, terminate the throwaway user's processes and sweep `/tmp`, `/var/tmp` and `/dev/shm` for that UID before `userdel -r`. The copied `agy` binary stays owned by root or the invoking user (0755), not writable by the throwaway user.
2. Profile b after SIGKILL: save the checkout's original mode in a per-run state file so stale-run cleanup restores it too; document that concurrent profile a and b runs on one checkout are not supported.
3. Stale-run detection: an `flock` on that per-run state file (the kernel releases it on SIGKILL), not a bare PID check, which PID recycling can fool.

### Q2 — Where does the mechanism plug in, given that no skill switches to it in this issue?

**Why it matters:** the issue asks that "codeo runs agy as a throwaway OS user" and that, when the boundary cannot be set up, "agy runs copy-only and the skill output says which check failed". But the existing reviews stay copy-only (issue-dossier Q2) and the #326 roles are out of scope, so no skill calls the mechanism yet. What is built, and what "falls back to copy-only" can be shown to mean, depends on where it plugs in.
**Options:**
- *a helper plus an opt-in on `review.sh`* (recommended): a new `scripts/agy-boundary.sh` owns the user, the profile, the token copy, the checks and the teardown; `review.sh run` and `manifest` take a new `--boundary a|b` option that no skill passes yet. With it, `review.sh` runs agy through the helper; when a check fails it prints `codeo: agy boundary not set up: <check> — running copy-only` on stderr and runs exactly as today. The fallback is then real and tested in the engine every skill already calls, and #326 only has to pass the option. Cost: `review.sh`'s run path, its process-group kill and its `brain/` cleanup each get a boundary branch, with tests.
- *the helper alone*: only `scripts/agy-boundary.sh` and the canary. `review.sh` is untouched; the helper exits with a named code and line when a check fails, and "runs copy-only" is left for the first caller (#326) to implement. Smaller, but the fourth criterion is then met by a documented contract and not by a run.
- *a helper plus a configuration key*: as the first, switched by a `review.agy.boundary` key instead of an option. This would turn the boundary on for the existing reviews, which issue-dossier Q2 ruled out.

**Answer:**
A helper (`scripts/agy-boundary.sh`) plus an opt-in `--boundary a|b` on `review.sh` (`run` and `manifest`), not passed by any skill yet, so the fallback to copy-only is exercised and tested in `review.sh` itself.

### Q3 — How does teardown find what the throwaway user left behind?

**Why it matters:** `qc.md` round 3 (F1) found the fixed list of round 1 incomplete, and criterion 3 ("no … agy state remains") fails on it. In this container the second user can also write `/run/lock` (1777), `/var/lib/pebble/default`, and `/dev/mqueue` (POSIX message queues, a mount of its own), and can create System V IPC objects; `userdel -r -f` removes none of them, and `useradd` is likely to hand the same uid to the next throwaway user. Any list written into the code goes stale on the next host. Measured here: a search of every mounted filesystem by owner takes about 0.3 s.
**Options:**
- *sweep by uid, everywhere* (recommended): teardown deletes every file the throwaway uid owns on every mounted filesystem (`/proc` and `/sys` left out), after the scratch hand-back, and removes its System V IPC objects (read from `/proc/sysvipc`, removed with `ipcrm`). To make that safe, set-up gains one named check, `uid owns nothing`: straight after `useradd`, the same search must find nothing outside the new home; if the uid already owns a file anywhere (a deleted user's leftovers, a shared mount), the check fails and agy runs copy-only. With that check passed, everything the uid owns at teardown was made by the run. This also closes round 3's minor about the sweep deleting someone else's files.
- *find the world-writable directories at teardown*: search for directories with the "other" write bit and sweep only those. Narrower deletes, but it misses places writable some other way (message queues are covered only if `/dev/mqueue` is found), needs the same whole-filesystem search, and still needs IPC handled apart.
- *a longer fixed list*: add `/run/lock`, `/dev/mqueue`, `/var/crash` and the like. Smallest change, and wrong again on the next host that has one more.

One limit holds under every option and would be documented: a file someone else owns with mode 0666 can be changed by the second user, and no sweep by owner undoes that. The checkout is already checked for such files at set-up; the rest of the machine is not.

**Answer:**

Sweep by uid, everywhere, with the set-up check right after `useradd` proving the new uid owns nothing outside its home (copy-only when it does), plus System V IPC cleanup and the mode-0666 limit documented. On the root walk: prune `/proc` and `/sys` (while keeping `/dev/shm` and `/dev/mqueue` covered), never follow symlinks, and keep teardown ordered as kill processes → sweep files (depth-first) and IPC by uid → `userdel -r`. (The engineer's answer, 2026-12-19.)

### Q4 — May the canary be recorded once more, with probes for the places Q3 adds?

**Why it matters:** `tests/fixtures/agy/boundary-built-result.txt` is the recorded evidence for criterion 1, and its probes cover only `/tmp`, `/var/tmp` and `/dev/shm`. Recording it again runs agy for real, which sends the canary's prompts to Google; you approved two such runs and no more. Without a new run the file stays as it is and the new places are proved only by the real-user tests (which run no agy).
**Options:**
- *yes, one more run* (recommended): the plan adds probes for `/run/lock` and `/dev/mqueue` (written during the run, gone after it) to the canary's built-mechanism driver, and `/codeo:implement` records once, after the code change is reviewed. The recording then matches what the docs say.
- *no new run*: the plan leaves the canary and its recording untouched; the docs say the recording covers three directories and that the others are proved by `tests/agy-boundary-real.test.sh`.

**Answer:**

Yes, record the canary once more, with the `/run/lock` and `/dev/mqueue` probes, after the code change is reviewed. (The engineer's answer, 2026-12-19.)

### Q5 — What does the second user get as its scratch directory?

**Why it matters:** `qc.md` round 5 F1. Today the set-up takes the directory the caller names, runs `chmod -R a+rX` on it and gives its top to the second user. A list of refused paths (the home, the checkout, their ancestors) cannot close this: a directory that holds the state directory lets the second user forge the state file teardown reads, and a directory with data in it (`~/.ssh`) is made world-readable and never restored. `review.sh` is not exposed by default (it passes its own `mktemp -d`); `scripts/agy-boundary.sh session --scratch <dir>` and a `TMPDIR` under the state directory are. The answer decides what "the scratch directory" means in the library, the command, `review.sh`, the canary, the tests and the docs.
**Options:**
- *A — an empty directory, filled by the set-up* (recommended): the scratch directory must be empty, owned by the invoking user and outside the checkout; anything else is a usage error. The caller names a separate stage directory (optional), and the set-up copies its contents in (no link followed), then gives the copies and the top to the second user. Nothing that existed before is opened or given away, the originals keep their modes, and an empty directory cannot hold the state directory, the home or the checkout. Everything in it belongs to the second user, so a renamed scratch directory is deleted whole by the sweep and leaves nothing behind (its output is lost, which harms only that run). Cost: one more copy of the staged input per run (for `repoContext`, the exported tree), and `review.sh` makes a second temporary directory for a boundary run. Teardown also takes its values from memory in the process that set the boundary up; the state file is read by path only when a later process reaps.
- *B — a fresh subdirectory inside the caller's directory*: the top stays the invoking user's; the second user owns only a subdirectory the set-up creates. The input cannot be renamed or unlinked by agy. But the top and every file agy must read still need their modes opened (the same exposure, without the ownership), agy's working directory and "the scratch directory" of criterion 2 become the subdirectory, and `review.sh`, the canary and the prompts change with it.
- *C — a work directory in the throwaway user's home*: input copied in, output copied back to the caller afterwards. The most isolated, and the largest change: two copies per run, a new copy-back step that moves files the second user wrote into the caller's directory as root, and criterion 2 is met only after teardown.
- *D — keep today's contract, restore the modes at every ending and refuse more paths*: the smallest change, and the one QC ruled out: the list of directories that matter has no end.

**Answer:**

A — require an empty, invoking-user-owned scratch directory (real directory, not a symlink, outside the checkout) and copy the staged inputs into it from a separate stage directory without following symlinks. (The engineer's answer, 2026-12-19.)


### Q6 — Should the canary be recorded again after this change?

**Why it matters:** the canary sends short prompts to Google through the signed-in agy, so it runs only on your yes. The change in Q5 moves how the scratch directory is prepared, not what the second user is refused: the denials the recording shows (checkout, home, outside, secret, `sudo`) come from the same mechanism, and the real-user tests exercise the new set-up without agy. The canary script itself needs a small edit under option A (its scratch directory starts empty already; under B or C its probe paths move).
**Options:**
- *No new recording* (recommended under A): the result file stays as recorded on 2026-12-19; the real-user tests prove the changed set-up.
- *Record once more, after the code change is reviewed*: one run, as in Q4, if you want the recording to match the final code exactly; needed under B or C, where the scratch probes' paths change.

**Answer:**

No new canary recording — real-user tests cover the updated setup cleanly under A. (The engineer's answer, 2026-12-19.)


### Q7 — The canary must be fixed to run again. Should it also be recorded once more against the final code?

**Why it matters:** `qc.md` round 6 F1. `candidate_built` runs profile a and then profile b on one scratch directory; profile a leaves `probe-readable.txt` and agy's `agy-probe.txt` there, and an empty scratch directory is now required, so profile b is refused and the canary writes `not-runnable`. The fix to the script is not in question: each profile gets its own fresh, empty scratch directory. What is yours to decide is the recording. `tests/fixtures/agy/boundary-built-result.txt` was recorded at `d723aa4`, before the C-locale walk, the scratch refusals, the empty scratch directory and the stage, teardown from memory and `review.sh`'s second directory; the docs present it as the record of the boundary as built, and criterion 1 rests on it. A run sends the canary's short prompts (no repository content) to Google through the signed-in agy, so it happens only on your yes.
**Options:**
- *Fix the canary and record once more, after the code changes of this round are reviewed* (recommended): one run of `bash tests/fixtures/agy/boundary-canary.sh built`, as in Q4. The recording then matches the code that merges, and criterion 1 is evidenced by a run of the mechanism as built.
- *Fix the canary, do not record*: the result file stays as recorded, and `docs/review-engine.md` and the fixtures README say which build it records (commit `d723aa4`) and what changed since. Criterion 1 then rests on a recording of an earlier build plus the real-user tests; `/codeo:qc` would have to accept that reading.

**Answer:**

Fix and record once more, after this round's code is reviewed (`bash tests/fixtures/agy/boundary-canary.sh built`), so the recorded result matches the merged code and closes criterion 1 cleanly. (The engineer's answer, 2026-12-20.)


### Q8 — Which of round 6's non-blocking findings ride along in this round?

**Why it matters:** F2's fix (no step on the second directory may follow a link at its own path) is planned whatever you answer. `qc.md` round 6 F4 lists smaller items in the same files; each one taken adds a test and a little risk, each one left stays recorded for `/codeo:triage`.
**Options:**
- *The three small ones in files this round already touches, and one docs line* (recommended): (c) `review.sh` cleanup kills the child process group before `boundary_down`; (e) Limits says what profile `b` still leaves readable (sibling checkouts, world-readable files in the home); (f) a failed set-up makes the copies removable (`u+rwX`, no link followed) before emptying the scratch directory; (d) one sentence in Limits that the boundary runs agy with an empty environment, so proxy variables are not passed. Left recorded: (a) the private group and a gid ownership proof, (b) the process-reuse race.
- *All of F4*: the above, plus (a) `groupdel` in teardown and a `-group` walk beside the uid proof (a second whole-filesystem walk at set-up, up to 120 s more on a slow filesystem), and (b) a second survivor check just before `userdel`.
- *Only the blocking findings*: F1 and F2 alone; all of F4 stays recorded.

**Answer:**

Take the three small ones plus the one docs line (recommended). Keep the private-group gid walk and second survivor check recorded for triage rather than adding another whole-filesystem walk. When making failed-setup copies removable before emptying the scratch directory, ensure it also does not follow symlinks. Also check the leftover `chmod -R u+rwX -- "$scratch"` in `scripts/review.sh` `cleanup()` alongside the `$bscratch` symlink fix. (The engineer's answer, 2026-12-20.)


## Notes

Probed in this dev container on 2026-12-19 (agy 1.6.1, signed in):

- Passwordless `sudo` works (`(root) NOPASSWD: ALL`); `useradd`, `userdel`, `runuser` and `setpriv` are installed; `setfacl` is not.
- `sudo unshare -m true` fails: `unshare failed: Operation not permitted`. No mount namespace, so no private `/tmp`.
- `/workspaces/codeo-342` and `/workspaces` are `drwxr-xr-x dev`, `/home/dev` is `drwxr-x---`, the umask is `0022`. Another user can read the checkout as it stands (profile a needs no change) and cannot enter the home directory, where the agy binary lives (`~/.local/bin/agy`), so the binary is copied for the run as the canary did.

Decisions taken without a question (each is stated in the draft; object in an answer to change one):

- **One pull request.** The helper, its tests, the canary candidate and the documentation land together.
- **A unique user per run**, named `codeo-agy-<random>`, so two runs do not collide; the canary's fixed `agycanary` name is not reused. The user's comment field records the creating process id, and each setup first removes any such user whose process is gone, with its home: that is what covers a run ended by SIGKILL, which no process can handle. The documentation says a SIGKILL leaves the user and token copy until the next run.
- **Profile b on the live checkout** is made by removing the "other" permission bits from the checkout's top directory for the run and restoring the recorded mode on every handled exit. No file inside is touched. Profile a changes nothing.
- **The checks before agy starts** are: Linux; passwordless `sudo`; the user created; the token copied; a write into the checkout as that user refused; no entry in the checkout writable by others; `sudo` as that user refused; and, by profile, a read of the checkout allowed (a) or refused (b). The first failing check is named in the fallback line.
- **What profile a exposes is documented, not narrowed.** `.git` and `.codeo/` in the live checkout are readable to the second user, as is every world-readable file on the machine (other checkouts under `/workspaces` included). The release-notes role needs `.codeo/done`, so `.codeo` is not hidden. Secrets are protected only by restrictive modes.
- **The canary gains a candidate** that drives the built helper, with the #325 probes plus the world-writable directories (per Q1) and `sudo` as the second user; its result is recorded as a new file under `tests/fixtures/agy/`. Recording it sends short prompts to Google and needs a signed-in agy, as in #325.
- **The suite's own tests** use the stub agy. Tests that need a real second user run only where passwordless `sudo` works on Linux and say so when they skip; the fallback paths are tested everywhere with stubbed commands.
- **macOS and hosted web sessions** fail the first check and run copy-only; they stay listed as untested.

Other workflows in flight (`inflight.sh --except 342`): #362, #392 and #428, each at `init` with `changed: none`. None has a footprint yet, so there is nothing to compare; that is not the same as touching nothing.

- 2026-12-19 — engineer approved the draft; the plan is `docs/plans/2026-12-19-agy-throwaway-second-user-342.md` (unstaged).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-throwaway-second-user-342.md` (unstaged, approved by the engineer) |
| Shape | an executable plan under `$PLANS`; no separate reference doc, the user-facing reference is the new "The boundary" section of `docs/review-engine.md` (Task 5) |

**Decisions.** Q1: reword criterion 1 on #342 (the engineer does it; the plan never edits the issue) and sweep `/tmp`, `/var/tmp`, `/dev/shm` by uid on every ending, because a mount namespace is refused here (`unshare -m`). Q2: a library `lib/agy-boundary.sh` plus a thin CLI `scripts/agy-boundary.sh`, and an opt-in `--boundary a|b` on `review.sh run|manifest` that no skill passes yet. Engineer's details: kill, sweep, hand back, restore, then `userdel`; root-owned agy copy; profile b mode saved in the state file and restored by reap; stale-run detection by `flock`, not PID.

**Options rejected.** Hold criterion 1 as written (cannot be met here); reword without a sweep; the helper alone (fallback unproved in the engine); a `review.agy.boundary` key (would switch the existing reviews, ruled out at intake); a container mechanism (out of scope).

**Documentation the plan will change.** `docs/review-engine.md` (banner, Contents, new section, scratch-directory section, Limits, Deferred work), `docs/troubleshooting.md`, `tests/fixtures/agy/README.md`, `changelog.d/342.md`. No wiki pages (module not enabled).

**Intake questions resolved here.** None open at intake. No `/codeo:issue` filed. `engineering:system-design` and `engineering:architecture` were not invoked; their structure is folded into the plan's Architecture, Global Constraints and the decisions above.

**Overlap.** `overlap.sh 342` printed nothing; #362, #392 and #428 had no footprint yet. No exclusive resource, so no lock taken.

### Round 2 — 2026-12-19

(send-back from qc.md round 3)

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-throwaway-second-user-342.md`, Tasks 7-10 appended and two Global Constraints bullets, Review Focus 6-9, the diagram and the File Structure table amended (modified, unstaged, approved by the engineer) |
| Shape | the same executable plan under `$PLANS`; no separate reference doc |

**Decisions.** Q3: sweep by uid everywhere. Set-up gains the check `uid owns nothing` right after `useradd` (the new uid owns nothing outside its home, the useradd mail spool excepted; otherwise copy-only, naming the path); teardown deletes everything the uid owns on every mounted filesystem except the pseudo ones, depth first, never through a link, then removes its System V IPC objects, then `userdel -r`, all only when no live process remains. The walk starts at the mount points in `/proc/mounts` rather than `find /` with `-prune`, because `-delete` implies `-depth` and makes `-prune` inert. The scratch hand-back stays `find -execdir chown -h` (no symlink followed) and is pinned by a test. A sweep that times out or errors prints a line and still removes the user, its home and the token copy. The limit that a 0666 file owned by someone else stays changeable is documented. Q4: the canary adds `/run/lock` and `/dev/mqueue` probes and is recorded once, after Task 7's review; `python3` stays strictly optional in the queue probe and the real-user test (no committed file requires Python). `qc.md` round 3's F2 (the system-`PATH` literal at `tests/agy-boundary.test.sh:286`) is fixed in Task 7.

**Options rejected.** Find the world-writable directories at teardown (misses places writable another way, still needs the whole-filesystem search and separate IPC handling); a longer fixed list (wrong on the next host); no new canary run (the recording would not match the docs); special-casing remote filesystems (left to the time limits).

**Documentation the plan moves** (Task 9): `docs/review-engine.md` (the checks table, the `tools` row, the Teardown paragraph, the diagram, "What was recorded", Limits), `docs/troubleshooting.md` (one line in the existing `agy boundary not set up` entry), plus `tests/review-docs.test.sh` pins, `changelog.d/342.md` and the fixtures README row. Not planned, recorded in `qc.md`: round 3's minors F3(2)-(6) and the agy command line in `sudo`'s log.

### Round 3 — 2026-12-19

(send-back from qc.md round 5)

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-throwaway-second-user-342.md`, Tasks 11-15 appended; the scratch-directory bullet in Global Constraints replaced and two bullets added; Review Focus 10-13; the diagram and the File Structure table amended (modified, unstaged, approved by the engineer) |
| Shape | the same executable plan under `$PLANS`; no separate reference doc |

**Decisions.** Q5, option A: the scratch directory must be a real directory (not a symlink), empty, owned by the invoking user and outside the checkout; the caller names a separate stage directory, and the set-up copies its contents in without following symlinks (`cp -R -P`), makes the copies readable and gives them to the second user. Nothing that existed before is opened, given away or restored; a failed set-up empties the scratch directory again. `boundary_down` takes its values from the process that set the boundary up and reads the state file by path only on a later reap. The profile `b` checkout mode is restored on every return of `_b_teardown` (`qc.md` round 5 F3(a)). `review.sh --boundary` makes a second empty temporary directory and runs agy there. Q6: no new canary recording.

**Options rejected.** B, a fresh subdirectory inside the caller's directory (the top and the files agy reads still need their modes opened; criterion 2 and the canary probe paths move); C, a work directory in the throwaway user's home with a copy-back (a root-run copy of files the second user wrote; criterion 2 holds only after teardown); D, keep the contract and refuse more paths (the list has no end).

**Documentation the plan moves** (Task 14): `docs/review-engine.md` (the scratch-directory paragraph, Set-up, Teardown, the diagram, Limits), `tests/review-docs.test.sh` pins, `changelog.d/342.md` where untrue. Not planned, recorded in `qc.md`: round 5's F3(b)-(e).

### Round 4 — 2026-12-20

(send-back from qc.md round 6)

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-agy-throwaway-second-user-342.md`, Tasks 16-21 appended; four Global Constraints bullets added; Review Focus 14-16; the File Structure table amended; round 3's two "canary not touched" notes marked superseded (modified, unstaged, approved by the engineer) |
| Shape | the same executable plan under `$PLANS`; no separate reference doc |

**Decisions.** F2: one `remove_tree` helper in `scripts/review.sh` that removes a directory without following a link at its own path (a `[[ -d && ! -L ]]` guard, `find ! -type l -exec chmod u+rwX`, then `rm -rf`), used at all three `chmod -R u+rwX` sites, the staging directory's included (Q8). F4(c): the cleanup ends the child's process group before `boundary_down`. F4(f): a failed set-up makes the copies removable with a no-follow `find` before emptying the scratch directory. F4(e) and (d): two Limits sentences (profile `b`'s remaining exposure; the empty environment and proxy variables), plus the two docs wording slips. F1: `candidate_built` empties the scratch directory before each profile, guarded by a structural test, and Q7: the canary is recorded once more after Tasks 16-19 are reviewed (the engineer's yes, one run only; a result that is not complete stops `/codeo:implement`).

**Options rejected.** All of F4: the private group and a gid ownership walk (a second whole-filesystem walk, up to 120 s more at set-up) and a second survivor check before `userdel`, left recorded for `/codeo:triage` (Q8); only the blocking findings (Q8); fixing the canary without recording it (Q7: criterion 1 would rest on an earlier build).

**Documentation the plan moves** (Task 19, and the two values in Task 20): `docs/review-engine.md` (Set-up and Teardown wording, a cleanup sentence, a failed-set-up sentence, two Limits sentences, "What was recorded"), `tests/review-docs.test.sh` pins, `tests/fixtures/agy/README.md`.

### Footprint

```
files:      lib/agy-boundary.sh, scripts/agy-boundary.sh, scripts/review.sh, tests/agy-boundary.test.sh, tests/agy-boundary-real.test.sh, tests/review-boundary.test.sh, tests/fixtures/agy-boundary-shims.sh, tests/fixtures/agy/**, tests/agy-fixtures.test.sh, tests/review-docs.test.sh, tests/review-pr.test.sh, tests/review.test.sh, docs/review-engine.md, docs/troubleshooting.md, changelog.d/342.md, docs/plans/2026-12-19-agy-throwaway-second-user-342.md
wiki:       none
exclusive:  none
sequenced:  beside #362 — docs/review-engine.md, tests/fixtures/agy/README.md (qc Q1); beside #495 — docs/troubleshooting.md (qc Q2); beside #500 — docs/troubleshooting.md (qc Q3); beside #362 — tests/fixtures/agy/spike-* (qc Q4)
```

## Log

- 2026-12-19 — Q1-Q2 raised · cost: codeo 1.4.0 · 2m · fable-5-2 137k in + 1.1M cached / 12k out · time: model 2m10s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m24s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-agy-throwaway-second-user-342.md · cost: codeo 1.4.0 · 56m · fable-5-2 137k in + 1.2M cached / 13k out · sonnet-5-5 181k in + 1.8M cached / 34k out · time: model 6m20s · tools 0m16s · network 0m08s · engineer 49m03s · idle 0m00s · wall 55m47s · on linux-x86_64
- 2026-12-19 — Q3-Q4 raised (send-back from qc.md round 3) · cost: codeo 1.4.0 · 1m · fable-5-2 223k in + 740k cached / 5k out · time: model 0m51s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m56s · on linux-x86_64
- 2026-12-19 — planned round 2: docs/plans/2026-12-19-agy-throwaway-second-user-342.md (Tasks 7-10, send-back from qc.md round 3) · cost: codeo 1.4.0 · 9m · fable-5-2 225k in + 983k cached / 5k out · sonnet-5-5 261k in + 2.4M cached / 27k out · time: model 4m09s · tools 0m10s · network 0m14s · engineer 4m12s · idle 0m00s · wall 8m45s · on linux-x86_64
- 2026-12-19 — Q5-Q6 raised (send-back from qc.md round 5) · cost: codeo 1.4.0 · 2m · fable-5-2 333k in + 1.1M cached / 11k out · time: model 2m14s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m19s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-agy-throwaway-second-user-342.md (round 3, Tasks 11-15) · cost: codeo 1.4.0 · 18m · fable-5-2 336k in + 1.4M cached / 12k out · sonnet-5-5 202k in + 2.2M cached / 25k out · time: model 5m18s · tools 0m08s · network 0m19s · engineer 12m09s · idle 0m00s · wall 17m54s · on linux-x86_64
- 2026-12-20 — Q7-Q8 raised (send-back from qc.md round 6) · cost: codeo 1.4.0 · 1m · fable-5-2 309k in + 675k cached / 3k out · time: model 0m27s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m32s · on linux-x86_64
- 2026-12-20 — planned: docs/plans/2026-12-19-agy-throwaway-second-user-342.md (round 4, Tasks 16-21) · cost: codeo 1.4.0 · 6m · fable-5-2 311k in + 1M cached / 3k out · sonnet-5-5 332k in + 2.4M cached / 18k out · time: model 2m33s · tools 0m04s · network 0m19s · engineer 3m01s · idle 0m00s · wall 5m57s · on linux-x86_64

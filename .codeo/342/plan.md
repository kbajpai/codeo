# Issue #342 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Updated | 2026-12-19 |

## Where this stands

Exploration is done: the #325 findings note, `docs/review-engine.md`, `scripts/review.sh` and `tests/fixtures/agy/boundary-canary.sh` are read, and the dev container was probed (results under Notes). Two things would change what gets built and neither the issue nor the repository settles them: Q1 and Q2. Nothing is drafted until both are answered. The other design calls are listed under Notes as decisions; say so in an answer if one is wrong.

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

### Footprint

```
files:      lib/agy-boundary.sh, scripts/agy-boundary.sh, scripts/review.sh, tests/agy-boundary.test.sh, tests/agy-boundary-real.test.sh, tests/review-boundary.test.sh, tests/fixtures/agy-boundary-shims.sh, tests/fixtures/agy/**, tests/agy-fixtures.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, changelog.d/342.md, docs/plans/2026-12-19-agy-throwaway-second-user-342.md
wiki:       none
exclusive:  none
sequenced:  none
```



## Log

- 2026-12-19 — Q1-Q2 raised · cost: codeo 1.4.0 · 2m · fable-5-2 137k in + 1.1M cached / 12k out · time: model 2m10s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m24s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-agy-throwaway-second-user-342.md · cost: codeo 1.4.0 · 56m · fable-5-2 137k in + 1.2M cached / 13k out · sonnet-5-5 181k in + 1.8M cached / 34k out · time: model 6m20s · tools 0m16s · network 0m08s · engineer 49m03s · idle 0m00s · wall 55m47s · on linux-x86_64

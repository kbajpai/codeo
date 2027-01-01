# Issue #757 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/757 |
| Branch | `fix/757-fix-update-pool-update-can` |
| Updated | 2027-01-01 |

## Where this stands

Round 3 planned. Next: commit the plan file and `/codeo:implement`.

## Questions

### Q1 — How is a worker counted when its CLI update worked but its home checkout sync or a completion update failed?

**Why it matters:** it sets the worker's line, the summary and the exit status of the pool run. On a single host these failures are notes: the update still exits 0. The issue's title says such a worker "was not fully updated"; its acceptance criterion says the failure "is shown on the controller".

**Options:**
- *Updated, with its notes shown* (recommended): the worker's line stays `w1: codeo v1.14.1 → v1.15.0`, each note follows it on stderr as `  w1: codeo: note: …`, under `-q` too, and the run exits 0. This is what the same failure does on the controller itself.
- *Counted apart:* as above, and the summary names them: `2 workers: 1 updated, 1 updated with notes, 0 unchanged`. The run still exits 0.
- *Failed:* the worker is reported `w1: failed: …`, is named in the summary and the run exits 1, although the worker's own `codeo update` exited 0.

**Answer:**
Updated, with its notes shown (engineer, in the conversation, 2026-12-31).

### Q2 — What does the controller do about a worker that starts on v1.15.0 or older, whose own updater drops these notes under `-q`?

**Why it matters:** the update on a worker is run by the `codeo` installed there before the update, so the first update from an older release cannot report a failed home checkout sync or completion update, whatever the controller does afterwards. The issue asks that older workers keep working and that what they cannot report is documented.

**Options:**
- *Document it* (recommended, as the issue words it): the worker is sent the same command as today. `docs/updating.md` says a worker updated from v1.15.0 or older reports no such failure on that run, and that `codeo update --host <name>` run again shows it. No extra work on the worker.
- *Update such a worker twice:* after the first update succeeds, the controller runs the update once more on a worker that started on v1.15.0 or older; the second run is the new `codeo`, so it reports. It costs a second download on each such worker, once. It would also finish a v1.9.x or v1.10.x worker that keeps its old `codeo-worktree.sh` after one update (#745's F24).
- *Send no `-q` to such a worker:* its notes then reach stderr, and the controller shows only its `codeo: note:` lines. It depends on what each release from v1.1.0 on writes to stderr without `-q`, which was not tried on real workers.

**Answer:**
Document it (engineer, in the conversation, 2026-12-31).

### Q3 — Where does the controller look for `codeo` on a worker?

**Why it matters:** today the update command puts `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin` ahead of the worker's login `PATH`. The pool scripts (`codeo serve …`, `codeo issue`, `codeo shell`) use the login `PATH`, with the `path=` of `codeo serve env` in front. On a worker with two installs the two can find different files.

**Options:**
- *Login `PATH` first, the three directories after it* (recommended): the update finds the `codeo` the pool scripts find. A worker whose login `PATH` has no `codeo` is still updated from one of the three directories, as today.
- *Login `PATH` only:* exactly what the pool scripts do. A worker with `codeo` only in `~/.local/bin` and not on its login `PATH` then fails with `codeo not found on its PATH`; the pool scripts already fail on such a worker.

**Answer:**
Login `PATH` first, the three directories after it (engineer, in the conversation, 2026-12-31).

### Q4 — How should this work go with #758, which changes the same files?

**Why it matters:** #758 (`fix/758-fix-update-check-can-refresh`, kbajpai, step `plan`, waiting for `/codeo:implement`, live in its container) has a footprint that meets this one in six places: `glob:.devcontainer/codeo`, `glob:changelog.d/**`, `glob:docs/updating.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo` and `glob:tests/codeo-command-update-3.test.sh`. Its plan changes other behaviour (the `--check` git lock, cleanup errors after an interrupt), but both edit the comment above `upd_remote`, `upd_sync_homes` (different lines) and the same test file, and each bumps the revision in the manifest. Nothing exclusive is shared.

**Options:**
- *Proceed and coordinate* (recommended): build both now. Whichever merges second merges `main`, resolves the few textual conflicts and re-runs `containers.sh --stamp` and `--force`.
- *Sequence after #758:* no conflicts to resolve, but this workflow waits for #758 to merge.
- *Re-scope:* drop a part of this plan. None of the four tasks can go without leaving an acceptance criterion unmet.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-31).

### Q5 — Does the answer to Q4 cover one more file shared with #758?

**Why it matters:** the build had to change one assertion in `tests/codeo-command-update-2.test.sh`, which the plan did not list. #758 (`fix/758-fix-update-check-can-refresh`, kbajpai, step `qc`, sent back to `/codeo:plan`) adds two test cases to the same file, so the overlap check prints `glob:tests/codeo-command-update-2.test.sh` and `tests/codeo-command-update-2.test.sh`. The two edits are in different places of the file.

**Options:**
- *Proceed and coordinate* (recommended): as for Q4. Whichever merges second merges `main`; this file should merge without a conflict.
- *Sequence after #758:* this workflow waits for #758 to merge before QC.
- *Re-scope:* not possible: the assertion checks the command this change alters, so the test fails without the edit.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2027-01-01).

### Q6 — How should a worker's `codeo` run once it has been found, so that a Mac without Homebrew on its bash login `PATH` still updates?

**Why it matters:** QC round 1 (F1) found that the Q3 order breaks a worker that updated before. `codeo` starts with `#!/usr/bin/env bash` and needs bash 4.3 or later. Before this change the controller put `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin` first on the worker's `PATH`, so `env bash` found Homebrew's bash. With those directories after the login `PATH`, a Mac whose bash login profile does not add Homebrew runs `codeo` under `/bin/bash` 3.2 and reports `failed: codeo --version exited 2`.

**Options:**
- *Find it login-first, run it as before* (recommended): look `codeo` up in the Q3 order (with `serve.conf`'s `path=` directories ahead, as the pool scripts do), keep its full path, then run that path with the three directories first on `PATH`, as before this change. The update and the version read-back use the same file, so `hash -r` is no longer needed. The `codeo` the pool scripts use is still the one updated, and everything it starts sees the `PATH` it saw before this change.
- *Keep the Q3 order and document it:* `docs/updating.md` says a worker needs bash 4.3 or later first on its login `PATH`, as `docs/quickstart.md` already asks. The Mac above keeps failing until its profile is fixed.
- *Go back to the old order:* the three directories first for the lookup too. That undoes acceptance criterion 3.

**Answer:**
Find it login-first, run it as before (engineer, in the conversation, 2027-01-01: "Go with your picks").

### Q7 — What should the controller report after an update to a release older than v1.0.12, which has no `--version`?

**Why it matters:** QC round 1 (F3, non-blocking). `codeo update --version v1.0.11` installs correctly, but the read-back gets usage text, so the worker is reported `failed: could not read its version after the update` and the run exits 1. Before this change it counted as updated. Only a deliberate downgrade to a very old release hits this.

**Options:**
- *Document it* (recommended): `docs/updating.md` says a worker updated to a release older than v1.0.12 is reported as failed because its version cannot be read. No code change.
- *Skip the read-back for those tags:* the worker counts as before, unverified. A few lines of code and one test.

**Answer:**
Document it (engineer, in the conversation, 2027-01-01).

## Notes

My calls, made without a question because the issue or the code settles them. Say so if one is wrong.

- The version is read back in the same `ssh` call as the update (`… update … && codeo --version`), so there is no third connection and the 300 s limit covers both. A worker whose version afterwards is not the requested tag is `failed`, on stderr under `-q` too, with exit 1: `w1: failed: its codeo is v1.14.1 after the update, not v1.15.0`, or `could not read its version after the update`. `--check` is unchanged (out of scope).
- A worker under a controller's run (`CODEO_UPDATE_REMOTE`) prints the notes for a failed home checkout sync, completion update and man page update under `-q`, as it already does for a failed host plugin update. The man page is included because #745's F26 names it with the other two. The two "downloads were not verified" notes stay silent under `-q`: they are not failed steps.
- Under the controller's `-q`, a successful worker's stderr is shown only for its `codeo:` lines, so a login script's noise stays out of a quiet run.
- One pull request. Pages that change: `docs/updating.md` (text and the sequence diagram), `.devcontainer/README.md`, `codeo.1` and `codeo help update`, with `changelog.d/757.md`.
- #758 (`fix/758-fix-update-check-can-refresh`, kbajpai) is at `init` and has no footprint yet. It is about `codeo update --check`, so it will probably change `.devcontainer/codeo` too; the footprint check at the hand-off decides whether that is a question.

The engineer accepted the calls above and added: the version read-back in the same `ssh` call must invoke the resolved binary path or run `hash -r`, so it reads the newly installed binary (2026-12-31).

## Outcome

Plan: `docs/plans/2026-12-31-update-pool-report-757.md`, a scoped plan of four tasks, approved 2026-12-31. No reference doc.

**Decisions.**

- A failed step leaves a worker counted as it was; its note is shown on the controller, under `-q` too (Q1).
- A worker on v1.15.0 or older gets no second update; the documentation says to run `codeo update --host <name>` again (Q2).
- A worker’s `codeo` is found on its login `PATH` first, then `~/.local/bin` and the Homebrew paths (Q3).
- The version is read back in the same `ssh` call, after `hash -r`; a worker not on the requested tag is failed.
- `home: not synced:` and `plugins.sh did not finish` lines count as failed steps, because `home-sync.sh` exits 0 for them.
- Proceed beside #758, which changes the same files (Q4).

**Rejected.** A separate count or a failure for a worker with notes; a second update on older workers; sending older workers no `-q`; the login `PATH` alone.

**Documentation to change.** `docs/updating.md` (text and sequence diagram), `.devcontainer/README.md`, `codeo.1`, `codeo help update`, `changelog.d/757.md`.

### Round 2

2027-01-01
(send-back from qc.md round 1)

Plan: the `Round 2 — after QC round 1` section of `docs/plans/2026-12-31-update-pool-report-757.md` (Tasks 5-7), approved 2027-01-01.

**Decisions.**

- A worker's `codeo` is looked up in the `path=` directories, then the login `PATH`, then the three fallback directories, and run with those three ahead, as before #757 (Q6; supersedes the `PATH` order and `hash -r`).
- An update to a release older than v1.0.12 is documented as reported failed (Q7).

**Rejected.** Keeping the Q3 run order and documenting a bash requirement; the old lookup order; skipping the read-back for old tags.

**Documentation to change.** `docs/updating.md`, `.devcontainer/README.md`, `codeo.1`, `codeo help update`, `changelog.d/757.md`.

### Round 3

2027-01-01
(send-back from qc.md round 2)

Plan: the `Round 3 — after QC round 2` section of `docs/plans/2026-12-31-update-pool-report-757.md` (Tasks 8-10), approved 2027-01-01.

**Decisions.**

- A worker's `codeo` is looked up with `type -P`, so a function or alias of that name is passed over (F11).
- `tests/update-live.sh` sends the same lookup as `upd_remote` (F10).
- The behind hint keeps reading no `path=`; the documentation says so (F12).

**Rejected.** Reading each worker's `serve.conf` for the behind hint: one more `ssh` call per worker, outside the acceptance criteria.

**Documentation to change.** `docs/updating.md`, `.devcontainer/README.md` where it repeats, `codeo.1`, `codeo help update`.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, tests/codeo-command-update-3.test.sh, tests/codeo-command-update-2.test.sh, docs/updating.md, changelog.d/757.md, docs/plans/2026-12-31-update-pool-report-757.md, tests/update-live.sh, tests/update-live.test.sh
wiki:       none
exclusive:  none
sequenced:  beside #758 — .devcontainer/codeo, changelog.d/**, docs/updating.md, templates/containers.manifest, templates/containers/.devcontainer/codeo, tests/codeo-command-update-3.test.sh (Q4); beside #758 — tests/codeo-command-update-2.test.sh (Q5)
```

## Log

- 2026-12-31 — Q1-Q3 raised · cost: codeo 1.15.0 · 2m · fable-5-2 109k in + 751k cached / 7k out · time: model 1m41s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m48s · on linux-aarch64
- 2026-12-31 — Q1-Q3 answered, draft presented for approval · cost: codeo 1.15.0 · 17m · fable-5-2 119k in + 1.2M cached / 13k out · sonnet-5-6 144k in + 1.1M cached / 22k out · time: model 4m30s · tools 2m45s · network 0m02s · engineer 10m03s · idle 0m00s · wall 17m20s · on linux-aarch64
- 2026-12-31 — plan approved, Q4 raised (overlap with #758) · cost: codeo 1.15.0 · 27m · fable-5-2 119k in + 1.2M cached / 13k out · sonnet-5-6 167k in + 1.8M cached / 26k out · time: model 4m55s · tools 2m45s · network 0m16s · engineer 19m23s · idle 0m00s · wall 27m19s · on linux-aarch64
- 2026-12-31 — planned: docs/plans/2026-12-31-update-pool-report-757.md · cost: codeo 1.15.0 · 29m · fable-5-2 119k in + 1.2M cached / 13k out · sonnet-5-6 171k in + 2.4M cached / 29k out · time: model 5m11s · tools 2m45s · network 0m26s · engineer 20m15s · idle 0m00s · wall 28m37s · on linux-aarch64
- 2027-01-01 — footprint amended after the build, Q5 raised (overlap with #758) · cost: codeo 1.15.0 · 1m · fable-5-2 290k in + 633k cached / 3k out · time: model 0m28s · tools 0m00s · network 0m14s · engineer 0m00s · idle 0m00s · wall 0m42s · on linux-aarch64
- 2027-01-01 — planned: docs/plans/2026-12-31-update-pool-report-757.md · cost: codeo 1.15.0 · 830m · fable-5-2 291k in + 943k cached / 3k out · sonnet-5-6 304k in + 20k cached / 1k out · time: model 0m40s · tools 0m00s · network 0m22s · engineer 829m25s · idle 0m00s · wall 830m27s · on linux-aarch64
- 2027-01-01 — Q6-Q7 raised (send-back from qc.md round 1) · cost: codeo 1.15.0 · 1m · fable-5-2 188k in + 422k cached / 5k out · time: model 0m58s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m02s · on linux-aarch64
- 2027-01-01 — Q6-Q7 answered, round 2 draft presented · cost: codeo 1.15.0 · 14m · fable-5-2 189k in + 629k cached / 6k out · sonnet-5-6 200k in + 447k cached / 6k out · time: model 1m47s · tools 0m06s · network 0m04s · engineer 12m33s · idle 0m00s · wall 14m30s · on linux-aarch64
- 2027-01-01 — planned: docs/plans/2026-12-31-update-pool-report-757.md · cost: codeo 1.15.0 · 17m · fable-5-2 189k in + 629k cached / 6k out · sonnet-5-6 202k in + 1.1M cached / 9k out · time: model 2m05s · tools 0m06s · network 0m16s · engineer 15m06s · idle 0m00s · wall 17m33s · on linux-aarch64
- 2027-01-01 — round 3 draft presented (send-back from qc.md round 2) · cost: codeo 1.15.0 · 1m · fable-5-2 322k in + 360k cached / 4k out · time: model 0m37s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m42s · on linux-aarch64
- 2027-01-01 — planned: docs/plans/2026-12-31-update-pool-report-757.md · cost: codeo 1.15.0 · 8m · fable-5-2 325k in + 701k cached / 4k out · sonnet-5-6 23k in + 685k cached / 2k out · time: model 0m57s · tools 0m04s · network 0m13s · engineer 7m20s · idle 0m00s · wall 8m34s · on linux-aarch64

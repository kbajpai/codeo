# Issue #293 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

Round 1, stopped at step 2. `sync-main.sh` merged `origin/main` (1 commit, #299's `423f6ba`), and `overlap.sh 293` reported two overlaps no dossier of #293 has raised yet: Q1 (#289) and Q2 (#292). No build, suite or review has run. The pass resumes from step 2 once both are answered.

## Questions

### Q1 — #289 changes `templates/containers.manifest` and `docs/updating.md`, which this branch also changes. How should the two merge?

**Why it matters:** `overlap.sh 293` printed `289\tdocs/updating.md`, `289\tglob:templates/containers.manifest` and `289\ttemplates/containers.manifest`. #289 is on `fix/289-harden-codeo-update-refuse-any`, assigned to kbajpai, at step `plan (working)`. Its own plan already sequences it beside #293 for the manifest (its Q7). This branch changes the manifest row of `.devcontainer/scripts/devcontainer-start.sh` (stamp 3 to 4) and one sentence of `docs/updating.md` (`plugin.sha` set to the commit the tag points at). #289 changes other manifest rows and other passages of `docs/updating.md`. Whichever merges second re-runs `bash scripts/containers.sh --stamp` and keeps both page edits.

**Options:** proceed and coordinate (my pick: different rows and passages; the second to merge re-stamps) · sequence after #289 · re-scope.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): proceed and coordinate.

### Q2 — #292 changes the start script, the manifest, two test files and three pages that this branch also changes. How should the two merge?

**Why it matters:** `overlap.sh 293` printed, for #292: `.devcontainer/scripts/devcontainer-start.sh`, `docs/container-templates.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `docs/updating.md`, `templates/containers.manifest`, `tests/devcontainer.test.sh` and `tests/doctor.test.sh` (each also as a `glob:` line). #292 is on `fix/292-fix-open-findings-local-build`, assigned to kbajpai, at step `qc (working)`, so it will probably merge first. Its plan already says it sits beside #293 on different passages and that the second to merge rebases and re-runs `containers.sh --stamp` (its Q4). Both branches move the start script's `codeo-template` revision, so the second to merge has a certain conflict on that line and the manifest row, and must take the next revision number.

**Options:** proceed and coordinate (my pick: #292 merges first; this branch then merges main, takes the next stamp and re-runs QC on the merged tree) · sequence after #292 · re-scope.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): proceed and coordinate.

## Notes

- 2026-12-07 — `bash scripts/sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`; `also changed on main: docs/setting-up.md`, `also changed on main: templates/containers.manifest` (both to re-check against this branch). Merge base after the sync: 423f6ba6c3942284e9006cfc59501e3a89adb4a5. `bash scripts/containers.sh --check` exits 0 on the merged tree.

## Outcome

_Pending — written at the verdict._

## Log

- 2026-12-07 — round 1 stopped at step 2: Q1-Q2 raised (overlaps with #289 and #292) · cost: codeo 1.1.0 · 1m · opus-5-5 143k in + 675k cached / 3k out

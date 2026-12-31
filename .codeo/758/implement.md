# Issue #758 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/758 |
| Branch | `fix/758-fix-update-check-can-refresh` |
| Owner | kbajpai |
| Updated | 2026-12-31 |

## Where this stands

The branch already contains `origin/main`. Q1 (overlap with #757) is answered: proceed and coordinate. Building the plan.

## Questions

### Q1 — How should #758 go ahead, given that #757 now claims the same files?

**Why it matters:** it decides whether the two tasks are built now or wait for #757 to merge. #757 (`fix/757-fix-update-pool-update-can`, kbajpai, `init (working)`, waiting on `/codeo:plan`'s hand-off) pushed its footprint after this plan's check. It has changed no code yet. The overlaps with #757, as `overlap.sh` prints them:

- `glob:.devcontainer/codeo`
- `glob:templates/containers/.devcontainer/codeo`
- `glob:templates/containers.manifest`
- `glob:tests/codeo-command-update-3.test.sh`
- `glob:docs/updating.md`
- `glob:changelog.d/757.md` (only because this plan's footprint says `changelog.d/**`; this issue writes `changelog.d/758.md` alone)

From #757's dossier: it reports workers' failed steps and changes the command `upd_remote` sends. This issue changes two `git status` calls, `upd_cleanup` and the two places that trap it. The same files, but by plan not the same lines, apart from the generated stamps and `templates/containers.manifest`.

**Options:**
- *Proceed and coordinate* (recommended): build now; whichever merges second merges `main`, re-stamps the templates and resolves what conflicts.
- *Sequence after #757*: build once #757 has merged.
- *Re-scope*: drop part of this issue.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-31).

## Log

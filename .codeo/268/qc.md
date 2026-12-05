# Issue #268 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 1, stopped at step 2. `sync-main` found the branch already contains origin/main (merge base 6d076a5). `overlap.sh 268` reported an overlap with #194 that this issue's dossiers have not raised (Q1). The pass resumes from step 2 once Q1 is answered.

## Questions

### Q1 — #194 changes the same container scripts, templates and tests: go ahead, wait for it, or re-scope?

**Why it matters:** `bash overlap.sh 268` printed these paths for #194 (branch `feat/194-make-codeo-safe-several-engineers`, assignee kbajpai, step plan, working; waits on `/codeo:implement`):

`.devcontainer/README.md`, `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-pool.sh`, `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo.1`, `.devcontainer/scripts/home-launch.sh`, `docs/release-checklist.md`, `docs/troubleshooting.md`, `glob:.devcontainer/**`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/**`, `glob:tests/**`, `templates/containers.manifest`, `templates/containers/.codeo/overlays/init.md`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo.1`, and the test files `tests/codeo-command.test.sh`, `tests/codeo-pool.test.sh`, `tests/completion.test.sh`, `tests/containers.test.sh`, `tests/home-launch.test.sh`, `tests/host-launch.test.sh`, `tests/init-overlay.test.sh`, `tests/release.test.sh`, `tests/script-help.test.sh`, `tests/serve-live.sh`, `tests/serve-portable.test.sh`, `tests/serve.test.sh`, `tests/track-holder.test.sh`, `tests/track.test.sh`.

Most of these come from #194's footprint globs (`.devcontainer/**`, `templates/containers/**`, `tests/**`). Its branch has not changed any of these files yet. #194's footprint already says `sequenced: after #268 — tasks 9-11 (the container scripts) wait for it to merge; it changes the same scripts and restamps the same templates (Q9, Q10)`. When this plan was written, #194 had no footprint, so plan.md recorded no overlap.

**Options:**
- *Proceed and coordinate* (recommended): #194 has already put its container-script tasks after this issue's merge, so this branch goes on to `/codeo:close` unchanged, and #194 rebases onto it.
- *Sequence after #194:* hold this pull request until #194 merges. #194 is still at plan and itself waits for this issue, so the two would wait on each other.
- *Re-scope:* move some of the shared files out of one of the two issues.

**Answer:**
Proceed and coordinate: #268 goes on to `/codeo:close` unchanged, and #194 rebases onto it, as its own plan already sequences (engineer, 2026-12-05: "Go with your picks & proceed").

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`; `git merge-base HEAD origin/main` = 6d076a5337c58ec081d5de521a6c09af917e3496.

## Outcome

_Pending_

## Log

- 2026-12-05 — Q1 raised (overlap with #194) · cost: codeo 1.0.14 · 0m · opus-5-5 145k in + 512k cached / 3k out

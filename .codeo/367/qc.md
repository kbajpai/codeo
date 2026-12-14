# Issue #367 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 |
| Branch | `feat/367-use-gtimeout-fallback-across-all` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

The QC pass is stopped at step 2. `overlap.sh 367` reports four other workflows that now touch files this branch changes, and none of the four has been raised in #367's own dossiers. Q1 to Q4 are answered (proceed and coordinate). No build, suite, criterion or review has run yet. Re-invoke `/codeo:qc` once they are answered.

## Questions

### Q1 — #366 (`feat/366-run-shellcheck-ci-add-macos`, kbajpai, at `plan`, waits for `/codeo:implement`) changes the same files: proceed beside it, sequence after #366, or re-scope?

The overlap check printed these lines against #366: `.devcontainer/codeo`, `.devcontainer/codeo-serve.sh`, `scripts/doctor.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, and the same six as `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo-serve.sh`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo-serve.sh`.

**Why it matters:** #366 fixes shellcheck findings in the same two templates, their rendered copies and `scripts/doctor.sh`, and re-stamps the same manifest lines. Its own dossier already chose `beside #367` (its Q8). *Proceed and coordinate* sends this branch on to `/codeo:close` now, and whichever merges second re-runs `containers.sh --stamp` and `--force` on the merged templates. *Sequence after #366* holds this branch until #366 merges, then needs a new `/codeo:implement` round to merge and re-stamp. *Re-scope* would drop the `codeo`, `codeo-serve.sh` or `doctor.sh` changes from this issue, which leaves acceptance criteria unmet.

**Options:** *proceed and coordinate* (recommended: #366 already agreed to go beside this issue, and no file is an exclusive resource) · *sequence after #366* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

### Q2 — #379 (`feat/379-make-codeo-open-attach-vs`, kbajpai, at `plan`, waits for `/codeo:implement`) changes the same files: proceed beside it, sequence after #379, or re-scope?

The overlap check printed these lines against #379: `.devcontainer/codeo`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, and `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`.

**Why it matters:** #379 changes `codeo open` in the same `codeo` template, in different functions from `upd_git`, and re-stamps the same `codeo` manifest line. Its own dossier already chose `beside #367` (its Q6). The options cost the same as in Q1.

**Options:** *proceed and coordinate* (recommended: different hunks, and the manifest line has a mechanical resolution) · *sequence after #379* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

### Q3 — #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `plan`, waits for `/codeo:implement`) changes the same files: proceed beside it, sequence after #381, or re-scope?

The overlap check printed these lines against #381: `.devcontainer/codeo-serve.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-serve.sh`, `tests/serve.test.sh`, and `glob:.devcontainer/codeo-serve.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo-serve.sh`, `glob:tests/serve.test.sh`.

**Why it matters:** #381 adds a `docker info` check to the same `codeo-serve.sh` template, bounded with its own copy of the inline `timeout`, then `gtimeout`, then no bound lookup this branch puts into `git_t`. It adds cases to `tests/serve.test.sh` and re-stamps the same manifest line. Its own dossier already chose `beside #367` (its Q6 and Q7). The options cost the same as in Q1.

**Options:** *proceed and coordinate* (recommended: #381 wrote its lookup to need nothing from this branch) · *sequence after #381* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

### Q4 — #387 (`fix/387-close-remaining-gaps-codeo-track`, kbajpai, at `implement`, waits for `/codeo:qc`) changes the same file: proceed beside it, sequence after #387, or re-scope?

The overlap check printed these lines against #387: `templates/containers.manifest` and `glob:templates/containers.manifest`.

**Why it matters:** #387 re-stamps the `codeo-track.sh` line of the manifest. This branch changes the `codeo` and `codeo-serve.sh` lines, so the two edits touch different lines of one file. Its own dossier already chose `beside #367` (its Q4 and Q8). *Sequence after #387* would hold this branch for a file that git merges line by line.

**Options:** *proceed and coordinate* (recommended: different lines) · *sequence after #387* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

## Notes

- 2026-12-14 — no engine cue: step 7's review will be Claude's alone, on the reviewer model (`opus`).
- 2026-12-14 — `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). The merge base is `508162f19444ad90cccc09caeb9152d8c69843bd`.
- 2026-12-14 — `overlap.sh 367` exit 0 printed 28 lines against #366, #379, #381 and #387. Q1 to Q4 quote each one. All four workflows' footprints already record `beside #367`, but no `### Q` block in #367's own dossiers names them.
- 2026-12-14 — `scope.sh origin/main HEAD` printed `suite.shell=true`, with these unclassified paths: `.codeo/367/implement.md`, `.codeo/367/init.md`, `.codeo/367/plan.md`, `changelog.d/367.md`, `install.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`. There is no `deploy=` line, because no environment is configured.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-14 — Q1-Q4 raised · cost: codeo 1.1.1 · 1m · opus-5-5 264k in + 857k cached / 2k out · time: model 0m16s · tools 0m29s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m45s · on linux-x86_64

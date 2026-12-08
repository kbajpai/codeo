# Issue #291 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 |
| Branch | `fix/291-fix-open-findings-host-launch` |
| Updated | 2026-12-08 |

## Where this stands

Round 1: Q1 and Q2 (overlap with #309 and #314) are answered, proceed and coordinate. Earlier it stopped at step 2a, before any task: the plan is committed (`90a06bc`), the branch already contains `origin/main`, and `overlap.sh 291` printed overlaps with #309 and #314, which have both written their footprints since this plan was made. Q1 and Q2 are open; no task has been dispatched.

## Questions

### Q1 — #309 (`docs/309-tighten-wording-notes-left-over`, kbajpai, step init, waiting on its plan.md Q2) shares nine files with this plan. How do we proceed?

**Why it matters:** the shared paths, as `overlap.sh` printed them: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/setting-up.md`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/manpage.test.sh`. #309 tightens wording in docs and the man page; this plan edits the README's pool and setup sections (Task 14), `codeo`'s `serve` help and `codeo.1` (Tasks 8, 14), two docs pages and `tests/manpage.test.sh`. The shared files are prose and the generated pair (`codeo.1` embedded in `codeo`, the manifest), so conflicts are likely in the same paragraphs only where both rewrite a sentence; the second to merge re-runs `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp --force`.

**Options:**
- *Proceed and coordinate* (my recommendation): this branch goes on; whoever merges second rebases onto the first and regenerates the man page embed and the manifest.
- *Sequence after #309:* hold this work until #309 merges; #309 is still at init and waits on its own question, so this could wait a long while.
- *Re-scope:* drop Task 14's man page and `troubleshooting.md` / `setting-up.md` edits from this issue.

**Answer:**
Proceed and coordinate: this branch goes on; whoever merges second rebases and regenerates the man page embed and the manifest (engineer, 2026-12-08: "Go with your picks").

### Q2 — #314 (`fix/314-remove-empty-pp-codeo-man`, kbajpai, step init, waiting on /codeo:plan) shares six files with this plan. How do we proceed?

**Why it matters:** the shared paths: `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/manpage.test.sh`. #314 removes an empty `.PP` from `codeo.1`; this plan adds text to the same page (the `CODEO_POOL_TIMEOUT` entry and the `codeo serve` wording). The two edits are in different lines of the page; the embedded copy in `codeo` and the manifest need regenerating by whichever merges second.

**Options:**
- *Proceed and coordinate* (my recommendation): as in Q1.
- *Sequence after #314:* it is a one-line fix and is the smaller change, so waiting for it costs little if it is planned soon.
- *Re-scope:* leave the `codeo.1` edits out of this issue.

**Answer:**
Proceed and coordinate: this branch goes on; whoever merges second rebases and regenerates the man page embed and the manifest (engineer, 2026-12-08: "Go with your picks").

## Notes

- Role check `bash .devcontainer/scripts/role.sh --check implement` exited 0; `overlay.sh implement wiki-rules` exited 3 (no overlay text); no environment is configured, so no lease is taken.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-08 — Q1-Q2 raised (overlap with #309 and #314) · cost: codeo 1.1.0 · 1m · sonnet-5-5 13k in + 690k cached / 1k out

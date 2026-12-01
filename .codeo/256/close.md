# Issue #256 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/256 |
| Branch | `fix/256-close-239-243-code-test` |
| Updated | 2026-12-01 |

## Where this stands

Round 1 not started: `/codeo:qc` is clear (round 2), the tree is clean and pushed, and the branch merges cleanly into `origin/main`. One overlap question is open (Q1). Nothing is archived and no pull request is open. Next: answer Q1, then run `/codeo:close` again.

## Questions

### Q1 — #196 also changes `tests/live-signal.test.sh`; proceed?

**What:** `overlap.sh 256` printed `196	tests/live-signal.test.sh`. #196 (`feat/196-own-expire-shared-environment-leases`, assignee kbajpai, step `implement`, working) lists `tests/live-signal.test.sh` among its changed files. This is new since planning: `plan.md` recorded #196 at `init` with no footprint, and its footprint now has the file. Its change there renames the signal ref and the web branch to carry a login (`refs/codeo/live/104/alice/testbox`, `codeo-live/104/alice/testbox`, plus a `web_ref_carol` helper). This branch changes the same file in `run_settings` and its four call sites (adds an `rc` file and `rc=$(cat …)` lines). A trial merge, `git merge-tree --write-tree --name-only` of this branch into #196's branch tip, printed only a tree id: no conflict.
**Why it matters:** whichever pull request merges second can still conflict or break a test the first one changed, for instance if #196 later adds a call site in the cases this branch touches. #196's footprint lists `skill:plan`, `skill:implement`, `skill:qc` and `skill:close` as exclusive; this branch takes none of those.
**Options:** proceed and coordinate (recommended: the trial merge is clean, the edits are in different lines, and each pull request's own `bash tests/run.sh` covers the file) · sequence after #196 (this branch waits; its footprint's `sequenced:` is updated by a plan round) · re-scope (drop the `tests/live-signal.test.sh` edit from this issue).

**Answer:**

## Notes

- Checks done before this stop, from this invocation's output: the role check and `lock.sh verify` passed; no pull request exists for the branch; the dossier is live at `.codeo/256/`; the latest `qc.md` round is Round 2 and its last span is ``**Verdict: clear — forward to `/codeo:close`.**``; `git status --porcelain` printed nothing; the branch is 15 commits ahead of `origin/main` (at f8d43bc, unchanged since QC's `Graded base:`) and level with its upstream; `git merge-tree --write-tree --name-only origin/main HEAD` exited 0; there is no pull request template in the repository.

## Outcome

_Pending_

## Log

- 2026-12-01 — Q1 raised (overlap with #196 on `tests/live-signal.test.sh`); nothing archived, no pull request opened · cost: codeo 1.0.14 · 0m · sonnet-5-5 197k in + 682k cached / 2k out

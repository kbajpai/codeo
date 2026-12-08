# Issue #302 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 |
| Branch | `docs/302-make-codeo-issue-add-how` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. Q1 answered (proceed and coordinate); the dossier is archived and pushed and the pull request is open. Phase 2: waiting on the engineer to review and merge it. Next: merge pull request #327, then run `/codeo:close` again. QC's latest round (round 1) is clear, the tree is clean, nothing is ahead of or behind `origin/docs/302-make-codeo-issue-add-how`, and `git merge-tree` against `origin/main` is clean. `overlap.sh 302` printed one overlap with #290, not yet raised in this issue's dossiers: Q1 is open. 
## Questions

### Q1 — Overlap with #290 on `docs/skills.md`: proceed, sequence or re-scope?

**Why it matters:** #290 (`fix/290-close-authorization-audit-gaps-left`, assignee kbajpai, step plan) has a footprint that shares `docs/skills.md` and `glob:docs/skills.md` with this change. This change adds a paragraph, a bullet and a non-goal to the `issue` section of `docs/skills.md` and one bullet to its `### Extension points`; #290's plan also edits the page (for its `implement`, `plan`, `qc` and `close` skills, holding `skill:implement`, `skill:plan`, `skill:qc`, `skill:close` and `skill:cleanup`), and its own `sequenced:` line already records `beside #302 — docs/skills.md, glob:docs/skills.md (Q9)`. No `exclusive` resource is shared: this change holds `skill:issue`. #290 has only a plan so far (`changed:` is its plan file), so the pull request opened now is the first to touch the page; the hunks are in different skills' sections, so a clean merge is expected either way, and whichever merges second resolves any textual conflict in `docs/skills.md`. If the answer is to sequence, the pull request waits for #290 to merge.
**Options:** proceed and coordinate (recommended: #290 already agreed to run beside this change, and the hunks are in different sections of the page) · sequence after #290 · re-scope.

**Answer:**
Proceed and coordinate (engineer, in the conversation, 2026-12-08: "proceed and coordinate").

## Notes

- 2026-12-08 — phase detection: `github.sh pr list-for-branch` printed no pull request (`number` null), and the dossier is live at `.codeo/302/` at `HEAD`: Phase 1, archive then open. The lookup sees only the newest pull request for a branch; none exists.
- 2026-12-08 — step 2: `qc.md` round 1's last bold span is `**Verdict: clear — forward to `/codeo:close`.**`; no send-back round in `close.md`, so any clear round passes.
- 2026-12-08 — step 3: `git status --porcelain` printed nothing; `git log origin/main..HEAD` has 15 commits; no pull request template in the repository.

## Outcome

### Round 1 — pull request opened

2026-12-08

#327 https://github.com/kbajpai/codeo/pull/327

Went out on `qc.md` round 1, verdict clear (`**Verdict: clear — forward to `/codeo:close`.**`). No override. Overlap with #290 on `docs/skills.md` answered in Q1: proceed and coordinate.

## Log

- 2026-12-08 — close: Q1 raised (overlap with #290 on docs/skills.md), nothing archived, no pull request · board: unchanged · cost: codeo 1.1.0 · 1m · sonnet-5-5 33k in + 1.3M cached / 3k out
- 2026-12-08 — close: opened #327, archived the dossier first · board: board.sh: #302 In progress → In review on #3 Codeo · cost: codeo 1.1.0 · 5m · sonnet-5-5 38k in + 3.3M cached / 7k out

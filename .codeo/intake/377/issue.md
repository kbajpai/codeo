# Issue #377 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Source | Engineer's brief `token-optimization-issue-brief.md` |
| Updated | 2026-12-12 |

## Where this stands

Brief read and checked against `main`. No duplicate among the open or closed issues (searched: token, triage dossiers, rgignore, prune done, list-all). The code references hold: `github.sh issue list-all` (line 144) returns `{number,title,state,body}` for `state=all`; `review.sh` `export_copy` (starts near line 427, the brief says 416) drops `.codeo` only; `.rgignore` and `.ignore` do not exist; the triage dossier scan is at `skills/triage/SKILL.md:144-149`. Counts on `main` today: 137 directories under `.codeo/done/` and 169 files under `docs/plans/` (brief measured 134 and 166). Q1-Q5 answered; draft body written for the review gate.

## Questions

### Q1 — One umbrella issue or several?

**Why it matters:** the five leaks are independent. One issue is one PR and one QC round across triage, `github.sh`, `review.sh`, a new ignore file and a pruning workflow; several issues each ship and revert on their own. This decides what gets filed now.
**Options:** one umbrella issue (as briefed) · four issues: (a) `.rgignore` + `review.sh` plans exclusion, (b) compact `github.sh` listing + two-step triage lookup, (c) triage `.codeo/done/` watermark, (d) pruning · no preference, you pick.

**Answer:**
One umbrella issue (engineer's answer).

### Q2 — What retention rule decides when a done dossier may be pruned?

**Why it matters:** sets the pruning requirement and its acceptance criterion. Unanswered, it goes into the issue as an open question for `/codeo:plan`.
**Options:** at release time (everything shipped in the previous release, once triaged and cleanup-recorded) · by age or count (keep the last N issues or 30 days) · a manual command only · leave it open for `/codeo:plan`.

**Answer:**
By age or count (engineer's answer). The exact threshold and the mechanism are left to `/codeo:plan`.

### Q3 — Prune `docs/plans/` from `main` too, or only exclude it from search and exports?

**Why it matters:** pruning plans changes what a reader finds on `main` and whether links from docs and PRs break; excluding only changes what agents search and what `review.sh` ships.
**Options:** exclude only, never prune plans · prune plans with dossiers · leave it open for `/codeo:plan`.

**Answer:**
Left open for `/codeo:plan` (engineer's answer). Goes into the issue as an open question.

### Q4 — Should `/codeo:setup` also add the search-ignore file in adopting projects?

**Why it matters:** adds a requirement to `/codeo:setup` and its tests, or keeps the issue to this repository.
**Options:** this repository only · also from `/codeo:setup`, using the project's `plansDir`.

**Answer:**
Engineer: go with Claude's pick. Pick: this repository only; `/codeo:setup` propagation is a follow-up, listed under Out of Scope.

### Q5 — Priority

**Why it matters:** `issue.priority` is on, so a priority label is required. Proposed: `priority: medium`, because triage and reviews work today and cost grows with repository age (rubric: a workaround exists and the effect is limited). `priority: high` fits if the token cost is already hurting daily work.
**Options:** `priority: medium` · `priority: high` · `priority: low`

**Answer:**
`priority: low` (engineer's answer).

## Notes

Brief's labels: `enhancement`. Issue type and label names are checked at the review gate.

## Outcome

Filed as #377 with labels `enhancement` and `priority: low`; no Issue Type (the repository defines none). Open at filing: whether `docs/plans/` is pruned from `main`, and the age or count threshold, both left for `/codeo:plan`.

## Log

- 2026-12-12 — Q1-Q5 raised
- 2026-12-12 — Q1-Q5 answered, draft presented

## Draft for the review gate

Title: Reduce token consumption from accumulated `.codeo/done/` dossiers, `docs/plans/` and full-body issue listings
Type: none (the repository has no Issue Types)
Labels: enhancement, priority: low (reason: polish with no one waiting on it, per the engineer)
Body: as presented in the conversation.
- 2026-12-12 — filed as #377

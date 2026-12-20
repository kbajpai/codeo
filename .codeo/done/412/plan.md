# Issue #412 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/412 |
| Branch | `fix/412-close-triage-scan-prune-plansdir` |
| Updated | 2026-12-20 |

## Where this stands

Planned and approved: Q1-Q6 are answered, agy reviewed the draft (no blocking finding) and the engineer approved it. The plan is `docs/plans/2026-12-20-close-377-leftovers-412.md` (unstaged, awaiting commit); the `skill:triage` lease is held. Next is `/codeo:implement`.

## Questions

### Q1 — F1: is a dossier with a deferred or fix-named item still read again every run, with the docs saying so, or does triage stop re-reading it?

**Why it matters:** the criterion accepts either. Stating it is two documentation tasks (`docs/dossier.md`, `docs/skills.md`) and no code. Not re-reading means `/codeo:triage` step 2 shows a deferred item from its ledger row, which needs a new `triage-scan.sh` output, a rewrite of steps 1.1 and 2 of `skills/triage/SKILL.md` and their tests, and it loses the dossier's own text for the item when it is asked again. Measured today: `triage-scan.sh open` prints 0 issues and `list` prints 0, so the cost being saved is currently nothing (it was 8 dossiers at #377's QC).
**Options:** keep the re-read and state it plainly in the docs as the design (my pick) · show deferred items from the ledger row without re-reading the dossier.

**Answer:**
Keep the re-read for deferred dossiers and state it in the docs (engineer: "take your picks on all six" — Claude's pick).

### Q2 — F3: how is a `|` inside a ledger Decision cell handled?

**Why it matters:** a row has four cells and both the Item and the Decision are free text, so a row with a `|` in each cannot be split for certain. The choice sets what `open_numbers` does and whether `scripts/intake.sh` enters the footprint: `merge_ledger` (`scripts/intake.sh:539`) has the same last-fragment reading, so a `deferred — until a|b` row can replace a firm row there too.
**Options:** (a) read conservatively: a `qc:`/`implement:` row is weak when any cell fragment after the fingerprint starts with `deferred` or `fix named`, in both `triage-scan.sh` and `intake.sh merge_ledger`, with a test in each, and the skill says to write a Decision without `|` (my pick: an Item fragment that happens to start with `deferred` then holds a dossier back, which is the safe direction) · (b) the same reading in `triage-scan.sh` only, `intake.sh` left as it is and named as a known limit · (c) no parser change: the skill forbids `|` in a Decision, `triage-scan.sh` treats a row with more than four cells as weak, and the limit is documented.

**Answer:**
The conservative `|` check in both `scripts/triage-scan.sh` and `scripts/intake.sh` (`merge_ledger` has the same `f[n - 2]` parser and stays in sync) (engineer, 2026-12-20, adding `intake.sh` to Claude's pick (a)).

### Q3 — F7 and the shared plan: does `prune.sh` remove every plan a dossier names, and what happens to a plan a kept dossier also names?

**Why it matters:** decides `plan_of`, the third column of the listing and the `docs/dossier.md` text. Handling multi-round plans makes the column a list (I would separate paths with one space; a plan path cannot hold one) and changes what a caller parsing the column sees. Documenting single-plan scope changes no output but leaves later-round plans in `docs/plans/` for good.
**Options:** (a) every plan in the `## Outcome` that exists on `origin/<baseBranch>` is removed, except a plan that any dossier not pruned in this run also names, which stays while the dossier is still pruned (my pick) · (b) as (a), but a dossier sharing a plan with a kept one is held back whole, with the reason `plan shared with #<M>` · (c) keep the first-plan rule, add only the shared-plan guard, and state the single-plan scope in `docs/dossier.md`.

**Answer:**
Remove every plan a pruned dossier names, leaving any plan that a kept dossier also names (engineer: Claude's pick (a)).

### Q4 — F6: when a path to remove has local changes, does `prune.sh --apply` check first and print its own line, or do the docs just describe git's error?

**Why it matters:** the criterion is met by wording alone, but then "prints one `prune:` line and removes nothing" stays untrue for this case. A check before `git rm` (`prune: <path> has local changes; nothing removed`, exit 1) is about five lines and one test, and makes the all-or-nothing sentence true as written.
**Options:** add the check and a test, and name the new line in `docs/troubleshooting.md` and `docs/dossier.md` (my pick) · documentation only: say that git's own error is printed and nothing is removed.

**Answer:**
Add the pre-check before `git rm` that prints a `prune:` line when a target path has local changes (engineer: Claude's pick).

### Q5 — The `plansDir` check: does the literal exclude also go into `prune.sh`?

**Why it matters:** `scripts/review.sh` gets `:(exclude,literal)` at both sites (the export at line 691 and the diff at line 636) either way. `scripts/prune.sh:83` builds `":!$plans"` the same glob-interpreted way to keep plan files out of its link search; the issue does not name it. Including it is one line and one test in files already in the footprint; leaving it out means a `plansDir` with a glob character can hide a page from the link check until someone files it.
**Options:** fix `prune.sh`'s pathspec too, with a test (my pick) · leave it and record it under `## Notes` for `/codeo:triage` to file.

**Answer:**
Fix `:(exclude,literal)` in `scripts/prune.sh` alongside `scripts/review.sh` (engineer: Claude's pick).

### Q6 — Does the plan also close the one deferred item of #377 that the issue text left out?

**Why it matters:** `.codeo/done/377/implement.md` also defers "triage step 6 does not say what a run abandoned before step 6 leaves (safe: the dossiers are read again)". The issue lists every other deferred item but not this one. It is one sentence in `skills/triage/SKILL.md` and one wording test, in files this plan already changes for F5; left out, it stays a loose end with no issue.
**Options:** include it (my pick) · leave it out and record it under `## Notes` for `/codeo:triage`.

**Answer:**
Include the triage step 6 abandoned-run note, one sentence and one test (engineer: Claude's pick).

## Notes

Calls made without a question, because the issue or the code settles them. Say so beside any answer if one is wrong.

- One pull request, one plan under `docs/plans/`, no reference doc: every item is a small fix to an existing script or page.
- #377 is released (its text is in `CHANGELOG.md`, and `changelog.d/377.md` no longer exists), so the first-run scan cost goes into `changelog.d/412.md` and `docs/dossier.md`. No seeding command is added: this repository's 186 archived dossiers all have a `scan:` row already, so only an adopter upgrading from before 1.2 meets the first run.
- F4: both `… | grep -q` lines become a here-string or a captured variable; a test greps both scripts for `| grep -q`.
- F5: `skills/triage/SKILL.md` step 6 says to skip `settle` when `Dossiers read:` names no dossier; the script keeps the usage error.
- Detached `HEAD`: refused only with `--apply` (`prune: detached HEAD; switch to a chore branch first`); the listing is read-only and stays allowed.
- `plansDir` in `review.sh`: a leading `./` and a trailing `/` are stripped, then the value falls back to `docs/plans` when it is empty, has a `.` or `..` component, a glob character (`*`, `?`, `[`), a backslash or a leading `:`. So `./` and `*` fall back, `../x/..` already does (a test pins it), and `./myplans` keeps meaning `myplans`. Tried here with git 2.53: `:(exclude,literal)docs/plans` leaves 0 plan files in the archive; `:(exclude)./` and `:(exclude)*` fail with `pathspec … did not match any files`, which is today's loud failure.
- F8: `docs/dossier.md` says outright that Glob's handling of `.rgignore` is not tested and is to be assumed absent.
- Other workflows in flight: #441 and #491, both at `init` with no footprint and no changed files, so there is nothing to compare yet. `exclusive:` will name `skill:triage`.

### agy review — 2026-12-20

Advisory; sent `draft.md` and the issue's acceptance criteria only (31564 bytes, `repoContext` off). Verdict: all seven criteria covered, no blocking finding. Four non-blocking findings, all taken into the draft:

- Review Focus promised a three-plan case Task 4 did not test: the line now says two plans, one missing, and Task 4 has a test for it (plan code `o`).
- Task 5 did not say to register `run_the_plans_pathspecs_are_literal` in the `for c in` list: it does now.
- Task 6 named step 5 and step 6 for the no-`|` sentence: it is step 6 only.
- Tasks 7 and 8 counted lines with `grep -c`: both now loop over each required phrase and expect no output.


## Outcome

**Plan:** `docs/plans/2026-12-20-close-377-leftovers-412.md`, a scoped, executable plan under `docs/plans/` (13 tasks, test-first). No reference doc: the reference pages the plan edits are `docs/dossier.md`, `docs/review-engine.md` and `docs/troubleshooting.md`.

**Decisions** (Q1-Q6, each the engineer's, Q2 widened to `intake.sh`):
- F1: a dossier with a deferred or fix-named item stays re-read every run; the docs say so. Rejected: showing deferred items from the ledger row.
- F3: a ledger row is weak when any fragment from the second Item fragment through the last-but-one begins `deferred` or `fix named`, in `triage-scan.sh` and `intake.sh` alike. Rejected: `triage-scan.sh` only; forbidding `|` with no parser change.
- F7 and the shared plan: a pruned dossier removes every plan its Outcome names that exists on `origin/<base>`, except one a dossier that is not pruned also names. Rejected: holding a dossier back whole; the first-plan rule.
- F6: `--apply` checks for local changes and prints `prune: <path> has local changes; nothing removed`. Rejected: documenting git's error.
- `prune.sh` also gets `:(exclude,literal)`; `review.sh`'s `plans_dir_at` normalises `./`, `//` and a trailing `/` and refuses glob characters, `.`/`..` components and a leading `:`.
- Triage step 6 skips `settle` on an empty `Dossiers read:`, says to write no `|` in a cell, and says what an abandoned run leaves.
- First-run scan cost goes in `changelog.d/412.md` and the docs; no seeding command (this repository's 186 archived dossiers already have `scan:` rows).

**Documentation pages the plan changes:** `docs/dossier.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/review-engine.md`, `docs/configuration.md`, plus `skills/triage/SKILL.md` and the fragment `changelog.d/412.md`. No wiki page.

**Intake questions resolved here:** none; intake left none open. `/codeo:issue` was not called.
**Optional skills:** `engineering:system-design` and `engineering:architecture` were not run: no new component, data flow or technology choice is decided.
**Reviews:** agy reviewed the draft (advisory, nothing blocking, four non-blocking points taken into the plan; see `## Notes`).

### Footprint

```
files:      scripts/triage-scan.sh, scripts/intake.sh, scripts/prune.sh, scripts/review.sh, skills/triage/SKILL.md, tests/triage-scan.test.sh, tests/intake.test.sh, tests/prune.test.sh, tests/review.test.sh, tests/triage-skill.test.sh, docs/dossier.md, docs/troubleshooting.md, docs/skills.md, docs/review-engine.md, docs/configuration.md, changelog.d/412.md, docs/plans/2026-12-20-close-377-leftovers-412.md
wiki:       none
exclusive:  skill:triage
sequenced:  none
```

## Log

- 2026-12-20 — Q1-Q6 raised · cost: codeo 1.4.0 · 2m · fable-5-2 96k in + 1.1M cached / 11k out · time: model 2m01s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m08s · on linux-x86_64
- 2026-12-20 — planned: docs/plans/2026-12-20-close-377-leftovers-412.md · cost: codeo 1.4.0 · 31m · fable-5-2 100k in + 1.3M cached / 12k out · sonnet-5-5 174k in + 4M cached / 41k out · agy 22k in + 12k cached / 32k out (32k thinking, 3m30s, 1 run) · time: model 10m31s · tools 2m15s · network 0m07s · engineer 18m11s · idle 0m00s · wall 31m04s · on linux-x86_64

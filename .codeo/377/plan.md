# Issue #377 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` |
| Updated | 2026-12-13 |

## Where this stands

Round 2 is planned: Q9-Q11 are answered, the engineer approved the draft, and Tasks 10-14 are in `docs/plans/2026-12-13-reduce-token-consumption-377.md` (unstaged, awaiting commit). Next is `/codeo:implement`. The `skill:triage` lease is still held.

## Questions

### Q1 — Are an issue's plan files pruned from `main` together with its dossier, or only hidden from search and exports?

**Why it matters:** decides whether the pruning script touches `docs/plans/` at all. One fact intake did not have: the installed plugin ships both directories to every adopter (the 1.1.1 install holds 162 plan files and 130 done dossiers), so hiding them here does nothing for an adopter's checkout of the plugin, and pruning does. Against it: 27 of the 174 plans carry no issue number in their name, so "the plan of issue N" has to be read from `done/<N>/plan.md`'s outcome, and a plan no dossier names would stay.
**Options:** prune a plan with the dossier that names it, same rule, one command (my pick) · exclude only, never prune plans · prune plans by their own age rule, independent of dossiers.

**Answer:**
Prune a plan with the dossier that names it, same rule, one command (engineer: "go with your picks" — Claude's pick).

### Q2 — What is the retention rule?

**Why it matters:** sets the script's eligibility test, its config key and its tests. Measured today: 142 done dossiers in about five weeks (88 added in November, 54 so far in December), so a 30-day age rule would keep roughly 100 of them, and a count rule keeps exactly what you name. A count is also testable without a clock; an age needs a date read from each dossier.
**Options:** keep the newest 25 archived dossiers, by the date of their `close.md`, configurable as `prune.keep` (my pick) · keep everything archived in the last 30 days, configurable · keep whichever of the two keeps more · another number.

**Answer:**
Keep the newest 25 archived dossiers by the date of their `close.md`, configurable as `prune.keep` (engineer: "go with your picks" — Claude's pick).

### Q3 — How is a prune run, and how does it reach `main`?

**Why it matters:** decides whether this issue adds a script and a documented procedure, or also a skill (with its inventory entry, tests and `skill:` lease). Either way the deletion reaches `main` through a pull request: `qc-verdict.sh` already reports "no archived dossier in this PR" and exits 0 for a diff that only deletes under `done/`, so a prune-only pull request passes the required check as it stands.
**Options:** `scripts/prune.sh` lists what is eligible and why each kept one is kept, `prune.sh --apply` does the `git rm` in the working tree, and you commit it on a `chore/prune-…` branch and open the pull request yourself; documented in `docs/` and added as a step of `docs/release-checklist.md` (my pick) · the same script, offered by `/codeo:cleanup` at the end of its run · a new `/codeo:prune` skill that runs it and opens the pull request.

**Answer:**
`scripts/prune.sh` lists, `--apply` removes in the working tree; the engineer commits on a `chore/prune-…` branch and opens the PR; documented in `docs/` and added to `docs/release-checklist.md` (engineer: "go with your picks" — Claude's pick).

### Q4 — The ignore file only reaches ripgrep. Is that enough for this issue?

**Why it matters:** acceptance criterion 3 asks that "broad ripgrep and glob searches" skip the two directories. A `.rgignore` (or `.ignore`) does that for `rg`, and for Claude Code's Grep tool where it exists. But per Claude Code's tools reference, on Linux and macOS sessions the Grep and Glob tools are absent by default and searches go through `find` and `grep` in Bash, which read no ignore file; and the Glob tool, where present, ignores even `.gitignore` unless `CLAUDE_CODE_GLOB_NO_IGNORE=false` is set. A `permissions.deny` rule would cover both tools but blocks direct reads too, which the criterion forbids. So the file is cheap and correct for `rg`, and pruning (Q1-Q3) is what actually shrinks what `find` and `grep` walk. `rg` is also not installed in this container, so the test would assert the file's lines always and `rg`'s behaviour only where `rg` exists.
**Options:** ship `.rgignore` as asked, test it as above, and say in the docs that it covers ripgrep only (my pick) · the same, plus `CLAUDE_CODE_GLOB_NO_IGNORE=false` and the two paths in `.gitignore`-style form are not possible for tracked files, so nothing more for Glob · drop the ignore file and rely on pruning alone (changes criterion 3).

**Answer:**
Ship `.rgignore` as asked, test it as described, document that it covers ripgrep only (engineer: "go with your picks" — Claude's pick).

### Q5 — What counts as "cleanup-recorded" for the 110 dossiers that have no removal record?

**Why it matters:** the criterion says pruning must not lose an issue that is not cleanup-recorded, because `/codeo:cleanup` finds its issues by listing `done/<N>/` on `main` and proves the merge from `done/<N>/close.md`: a pruned issue can never be listed again. Today 32 of the 142 have a record under `codeo/intake`'s `cleanup/removed/`. With the strict reading the first prune removes at most those 32 until you run `cleanup.sh record` for the rest; the loose reading prunes more but can orphan a container nobody removed.
**Options:** strict: a removal record on `codeo/intake` is required, and `prune.sh` prints the unrecorded ones with the `cleanup.sh record` command that would release them (my pick) · loose: a record, or `cleanup.sh prove <N>` passes and the project has no removal-command overlay · no cleanup condition at all for issues older than a number you name.

**Answer:**
Strict: a removal record on `codeo/intake` is required; `prune.sh` prints the unrecorded ones with the `cleanup.sh record` command (engineer: "go with your picks" — Claude's pick).

### Q6 — Overlap with #364 on two documentation pages: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` found `glob:docs/release-checklist.md` and `glob:docs/troubleshooting.md` in both footprints. #364 (`fix/364-fix-github-workflows-qc-verdict`, assignee kbajpai, step plan, waiting on `/codeo:implement`) rewrites the qc-verdict workflow and its docs; this plan adds one numbered step to the release checklist (Task 8, which renumbers the steps after it) and one entry to the troubleshooting page. Edits to different sections merge cleanly, but a renumbered checklist can conflict with any step #364 adds or edits there. Sequencing means one of the two waits for the other's merge; re-scoping would drop the checklist step or the troubleshooting entry from this plan.
**Options:** proceed and coordinate: add the checklist step at the end of the list so nothing is renumbered, and rebase on whichever merges first (my pick) · sequence after #364 · re-scope: drop the `release-checklist.md` step and describe the prune only in `dossier.md`.

**Answer:**
Proceed and coordinate: add the checklist step at the end of the list so nothing is renumbered, and rebase on whichever merges first (engineer: "go with your picks" — Claude's pick).
### Q7 — Overlap with #372 on `review.sh` and its documentation: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` found `glob:scripts/review.sh`, `glob:tests/review.test.sh`, `glob:docs/review-engine.md` and `glob:docs/troubleshooting.md` in both footprints. #372 (`fix/372-review-sh-tell-agy-staged`, assignee kbajpai, step plan, waiting on `/codeo:implement`) changes what `review.sh` tells agy about staged paths, with its prompts and fixtures. This plan only touches `export_copy` (one pathspec and its comment), a block of new cases in `tests/review.test.sh`, one sentence in `docs/review-engine.md` and one troubleshooting entry. Different functions, so most likely a clean merge, but the test file's case list at the bottom and the troubleshooting page are both appended to by each branch, which is where a textual conflict would appear.
**Options:** proceed and coordinate: keep the `review.sh` edit inside `export_copy` and add the new test cases as one block, then rebase on whichever merges first (my pick) · sequence after #372 · re-scope: drop the `review.sh` change from this issue and file it separately.

**Answer:**
Proceed and coordinate: keep the `review.sh` edit inside `export_copy` and add the new test cases as one block, then rebase on whichever merges first (engineer: "go with your picks" — Claude's pick).
### Q8 — Overlap with #382 on `docs/troubleshooting.md`: proceed, sequence or re-scope?

**Why it matters:** `overlap.sh` found `glob:docs/troubleshooting.md` in #382's footprint (`feat/382-enforce-single-controller-worker-only`, assignee kbajpai, step plan, waiting on `/codeo:implement`) and in this one. Its own `sequenced:` line already says `beside #377 — docs/troubleshooting.md (Q8)`, so it has chosen to proceed alongside; this plan adds one entry to the page (Task 8). The same page is also in #364's and #372's footprints (Q6, Q7), so three other branches may append to it; the only risk is a textual conflict at the end of the file.
**Options:** proceed and coordinate: add the `prune:` entry as one block at the end of the page and rebase on whichever merges first (my pick) · sequence after #382 · re-scope: drop the troubleshooting entry and describe the `prune:` messages only in `dossier.md`'s Pruning section.

**Answer:**
Proceed and coordinate: add the `prune:` entry as one block at the end of the page and rebase on whichever merges first (engineer: "go with your picks" — Claude's pick).

### Q9 — When may `/codeo:triage` mark an archived dossier as scanned?

**Why it matters:** QC round 2 (F1, F2) found the first plan's rule wrong: a `scan:<N>` row was written for every dossier read, at step 6 only. So a finding the engineer defers never comes back (the dossier is not read again), and a run that finds nothing new records no rows, so the next run reads the same dossiers again. The rule decides how many dossiers a steady-state run reads and whether a finding can be lost.

**Options:**
- **A (my pick): scanned means settled.** A dossier gets its `scan:<N>` row only when every item collected from it has a firm decision in the ledger (filed, already #N, dismissed) or it had no item. A dossier with a deferred, fix-named or unrecorded item gets no row and is read again next run, which is how those items come back. The rows are written by every run, a nothing-new run included (it commits the ledger with the rows and its log line). The run file lists the dossier numbers it read under `## Notes`, and step 6 uses that list, never a second `list` call. Cost: dossiers with open items are re-read each run, a handful, not the archive.
- **B: mark every dossier read, and re-show weak ledger rows.** Keep one row per dossier read; step 2 re-shows `deferred` and `fix named` rows of scanned dossiers from the ledger alone. Fewer reads, but the ledger row does not carry the finding's text, and an item left unrecorded (a board failure) has no row to re-show, so it is still lost.
- **C: a separate `open:<N>` row** for dossiers with undecided items, read again until cleared. Same effect as A with one more row kind to merge and explain.

**Answer:**
A: scanned means settled, with a nothing-new run still writing its rows and the run file listing the dossiers it read (engineer: "go with your picks" — Claude's pick).

### Q10 — Should `prune.sh` also check the ledger for undecided items, beyond the scan row?

**Why it matters:** With Q9's option A a scan row already means every item is settled. A second check costs a few lines and guards against a row written by an older run or by hand; without it, prune trusts the row alone.

**Options:**
- **Yes (my pick):** `prune.sh` holds back an issue that has any `deferred` or `fix named` ledger row whose fingerprint names it (`qc:<N>:…`, `implement:<N>:…`), with the reason `undecided triage item (run /codeo:triage)`, through a new `triage-scan.sh open` verb that prints those issue numbers. It also reads the scan rows from the pushed ledger only (`origin/codeo/intake`), never a local copy, which answers QC's F6.
- **No:** trust the scan row alone; only the F6 change is made.

**Answer:**
Yes: `prune.sh` also holds back an issue with an undecided triage item, and reads scan rows from the pushed ledger only (engineer: "go with your picks" — Claude's pick).

### Q11 — QC's non-blocking findings F3, F5 and F4: fix them in this round?

**Why it matters:** They do not block the merge, but each is a small trap for whoever prunes, and a later round costs a whole pass.

**Options:**
- **Fix F3 and F5, leave F4 (my pick).** F3: the hint for a missing removal record becomes `no removal record (run /codeo:cleanup, or cleanup.sh record <N> then intake.sh commit cleanup)`, and the release checklist says the same. F5: `prune.sh` no longer guesses a plan from a file name ending `-<N>.md`; a dossier whose `## Outcome` names no existing plan is pruned without a plan (`-`), and the plan file stays. F4 stays as it is: `Config schema: unchanged` must agree with every other pending fragment or `tools/changelog.sh` refuses the release, and the bullet already says the key is added.
- **Fix all three:** as above, and change every pending fragment's schema line to one agreed wording. That edits other issues' changelog fragments, outside this issue.
- **Fix none now:** leave them for `/codeo:triage`.

**Answer:**
Fix F3 and F5, leave F4 (engineer: "go with your picks" — Claude's pick).

## Notes

Calls made without a question, each open to correction in an answer above:

- **Triage watermark.** The set of dossier numbers a finished triage run scanned is kept on `codeo/intake` beside the ledger and merged by union, as the ledger is merged by fingerprint; a helper prints only the `done/<N>/` not yet in it, and the run adds them when it records its outcome. No watermark means a full scan, once.
- **Issue listing.** `github.sh issue list-all` is replaced by a listing of `{number,title,state}` with an optional state filter; triage's duplicate check then reads titles, uses `issue search` for candidates and `issue view <N>` for the ones it inspects. `list-all` has no other caller.
- **`review.sh`.** `export_copy` also excludes the exported repository's own `plansDir` (`docs/plans` when it has no config); files passed as input are copied separately and are unaffected.
- **Linked dossiers stay.** `docs/first-workflow.md` links into `.codeo/done/143/`; any dossier or plan a tracked page links to is kept whatever the rule says.
- **`docs/dossier.md`** says "Nothing is ever deleted"; that sentence and the pages naming `done/` as a complete record get a documentation task.
- `engineering:system-design` and `engineering:architecture` are not installed here; their structure is applied directly.
- Other workflows in flight, all at `init` with no footprint yet: #364 (`qc-verdict` workflow), #372 (`review.sh`), #382. #372 is the likely overlap on `scripts/review.sh`; it is raised at the footprint check.

## Outcome

Plan: `docs/plans/2026-12-13-reduce-token-consumption-377.md` (nine tasks, approved by the engineer, left unstaged).

**Shape.** A scoped, executable plan under `docs/plans/`; no separate reference doc. The standing decision (retention and pruning) becomes `docs/dossier.md`'s new `## Pruning` section in the plan's documentation task. The `engineering:*` skills were not installed, so their structure was applied directly.

**Decisions.**
- Triage watermark: a `scan:<N>` row per dossier read, kept in the existing triage ledger (merged by `intake.sh` row by row, so `intake.sh` does not change), read through a new `scripts/triage-scan.sh` (`list`, `scanned`, `rows`). Rejected: a separate watermark file (needs `intake.sh` changes and its own merge) and a single "highest N" row (dossiers merge out of numeric order).
- Issue lookup: `github.sh issue list [open|closed|all]` replaces `list-all` and prints `{number,title,state}`; triage fetches it once and reads a body with `issue view` only for a candidate.
- `.rgignore` at the root (ripgrep only); `review.sh`'s `export_copy` excludes the exported repository's own `plansDir`, with an unsafe value falling back to `docs/plans`.
- Pruning (Q1-Q5): a plan is pruned with the dossier that names it; keep the newest `prune.keep` (default 25) by the date of `close.md`; `scripts/prune.sh` lists and, with `--apply`, stages the deletions on a non-base branch, and the engineer commits and opens the pull request, with a step in `docs/release-checklist.md`; strict cleanup condition (a removal record on `codeo/intake`) plus a triage `scan:` row plus no tracked page linking the dossier or plan. Rejected: excluding plans only, an age rule, a `/codeo:prune` skill, a loose cleanup condition, dropping the ignore file.
- Overlaps (Q6-Q8): proceed alongside #364, #372 and #382, appending to shared pages at the end and keeping the `review.sh` edit inside `export_copy`.
- `qc-verdict.sh` needs no change: a deletion-only diff passes; a test proves it.

**Documentation the plan changes.** `docs/dossier.md`, `docs/release-checklist.md`, `docs/skills.md` (triage and cleanup), `docs/configuration.md`, `docs/review-engine.md`, `docs/clock.md`, `docs/troubleshooting.md`, and a `changelog.d/377.md` fragment. No wiki pages (the module is not configured).

**Intake questions resolved here.** Both open at intake: `docs/plans/` is pruned from `main` with its dossier (Q1), and the threshold is a count of 25, run as a script before a release (Q2, Q3).

**Lease.** `skill:triage` held for #377.

### Round 2 — 2026-12-13
(send-back from qc.md round 2)

Plan: `docs/plans/2026-12-13-reduce-token-consumption-377.md`, the same file; its new `## Round 2` section holds Tasks 10-14 (approved by the engineer, left unstaged), and a banner under the title tells `/codeo:implement` that Tasks 1-9 are built and are not run again.

**What went wrong in round 1.** The plan wrote a `scan:<N>` row for every dossier read, at step 6 only. A deferred finding was never shown again and `prune.sh` still counted the row as triaged (F1); a run that found nothing new wrote no rows, so the next run read the same dossiers again (F2).

**Decisions (Q9-Q11, all the engineer's "go with your picks").**
- A `scan:<N>` row means every item from that dossier has a firm decision. A dossier with a `deferred` or `fix named` item gets no row and is read again, which is how its items come back. Every run, a nothing-new one included, writes its rows, from a `Dossiers read:` line in the run file's `## Notes`. Rejected: marking every dossier read and re-showing weak ledger rows (an item left unrecorded after a board failure has no row to show), and a separate `open:<N>` row (one more row kind for the same effect).
- `triage-scan.sh` gets `settle <N>…` (replacing `rows`) and `open`; `scanned` and `open` read the pushed ledger only (F6). `prune.sh` holds back an issue `open` lists, with the reason `undecided triage item (run /codeo:triage)`.
- F3 and F5 ride along: the removal-record hint names `/codeo:cleanup` and `intake.sh commit cleanup`, and `prune.sh` no longer guesses a plan from a file name ending `-<N>.md`. F4 stays: `Config schema: unchanged` must agree with every other pending fragment.

**Documentation the round changes.** `docs/dossier.md` (Pruning and its flowchart), `docs/skills.md` (triage), `docs/release-checklist.md` (step 9), `docs/troubleshooting.md` (the `prune:` block), `changelog.d/377.md`.

**Lease.** `skill:triage` is still held for #377.

### Footprint

```
files:      scripts/github.sh, tests/github.test.sh, .rgignore, tests/rgignore.test.sh, scripts/review.sh, tests/review.test.sh, scripts/triage-scan.sh, tests/triage-scan.test.sh, skills/triage/SKILL.md, tests/triage-skill.test.sh, lib/env.sh, lib/config-keys.tsv, scripts/prune.sh, tests/prune.test.sh, docs/dossier.md, docs/release-checklist.md, docs/skills.md, docs/configuration.md, docs/review-engine.md, docs/clock.md, docs/troubleshooting.md, changelog.d/377.md, tests/doctor.test.sh, tests/readme.test.sh
wiki:       none
exclusive:  skill:triage
sequenced:  beside #364 — docs/release-checklist.md, docs/troubleshooting.md (Q6); beside #372 — scripts/review.sh, tests/review.test.sh, docs/review-engine.md, docs/troubleshooting.md (Q7); beside #382 — docs/troubleshooting.md (Q8)
```

## Log

- 2026-12-13 — Q1-Q5 raised; engineering:system-design and engineering:architecture unavailable · cost: codeo 1.1.1 · 4m · fable-5-2 101k in + 1.1M cached / 15k out · sonnet-5-5 68k in + 305k cached / 3k out · time: model 2m05s · tools 1m49s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m54s · on linux-x86_64
- 2026-12-13 — Q1-Q5 answered; draft written to plan-draft.md for the review gate · cost: codeo 1.1.1 · 3m · sonnet-5-5 35k in + 933k cached / 25k out · time: model 3m08s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m12s · on linux-x86_64
- 2026-12-13 — plan approved and written; Q6-Q7 raised (overlaps with #364, #372) · cost: codeo 1.1.1 · 6m · sonnet-5-5 55k in + 1.8M cached / 31k out · time: model 3m49s · tools 0m16s · network 0m00s · engineer 1m42s · idle 0m00s · wall 5m47s · on linux-x86_64
- 2026-12-13 — Q6-Q7 answered, footprint amended, lease skill:triage taken; Q8 raised (overlap with #382), answered with the picks · cost: codeo 1.1.1 · 11m · sonnet-5-5 61k in + 2.5M cached / 36k out · time: model 4m21s · tools 0m33s · network 0m00s · engineer 6m35s · idle 0m00s · wall 11m29s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-reduce-token-consumption-377.md · cost: codeo 1.1.1 · 12m · sonnet-5-5 68k in + 3.2M cached / 42k out · time: model 4m50s · tools 0m41s · network 0m00s · engineer 6m35s · idle 0m00s · wall 12m06s · on linux-x86_64
- 2026-12-13 — send-back from qc.md round 2; Q9-Q11 raised · cost: codeo 1.1.1 · 1m · fable-5-2 248k in + 547k cached / 5k out · time: model 0m48s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m51s · on linux-x86_64
- 2026-12-13 — Q9-Q11 answered with the picks; round 2 draft written, waiting for approval · cost: codeo 1.1.1 · 2m · sonnet-5-5 52k in + 2.2M cached / 15k out · time: model 1m46s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m50s · on linux-x86_64
- 2026-12-13 — planned round 2: docs/plans/2026-12-13-reduce-token-consumption-377.md (Tasks 10-14) · cost: codeo 1.1.1 · 4m · sonnet-5-5 58k in + 4M cached / 20k out · time: model 2m25s · tools 0m10s · network 0m00s · engineer 1m40s · idle 0m00s · wall 4m15s · on linux-x86_64

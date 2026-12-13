# Issue #377 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/377 |
| Branch | `feat/377-reduce-token-consumption-accumulated-codeo` |
| Updated | 2026-12-13 |

## Where this stands

Round 3 graded the merged tree: build and the whole suite pass, all six criteria are met, no blocking finding. Clear, forward to `/codeo:close`. No shared environment is configured, so there is no lease to release here; the `skill:triage` lease is still held.

## Questions

None.

## Notes

- No engine cue: the review would be Claude's alone. It was not reached.
- No shared environment, no invariants file, no `qc/invariants-extra` or `qc/wiki-rules` overlay (exit 3).

## Outcome

### Round 1 — 2026-12-13

`bash scripts/sync-main.sh --abort-on-conflict` exited 2:

```
sync-main: conflict: docs/review-engine.md
sync-main: conflict: tests/review.test.sh
```

`origin/main` gained `e472b6a fix: tell agy the staged file paths and forbid shell commands in review prompts (#372) (#395)`, which changes both files (`docs/review-engine.md` +8/-5 lines in all, `tests/review.test.sh` +155). These are the overlap Q7 of `plan.md` answered *proceed and coordinate … rebase on whichever merges first*.

Ran before the stop, for the record:
- `overlap.sh 377`: nothing printed, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/377/*.md`, `.rgignore`, `changelog.d/377.md`).
- `overlap.sh --outside 377`: `tests/doctor.test.sh`, `tests/readme.test.sh`.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Repeat triage reads no dossier scanned before; one new merge scans only the new one | not yet checkable — pass stopped at step 2 | — |
| 2 | Triage's lookups no longer load all closed issue bodies | not yet checkable — pass stopped at step 2 | — |
| 3 | Broad ripgrep and glob searches skip `.codeo/done/` and `docs/plans/`; reads and scripts unchanged | not yet checkable — pass stopped at step 2 | — |
| 4 | `review.sh manifest` and `run` leave `plansDir` out; an input plan is still sent | not yet checkable — pass stopped at step 2 | — |
| 5 | Documented, tested pruning without a `qc-verdict.sh` failure or a lost issue | not yet checkable — pass stopped at step 2 | — |
| 6 | `bash tests/run.sh` passes and `shellcheck` is clean | not yet checkable — pass stopped at step 2 | — |

Findings:
- **F1 — blocking — `/codeo:implement`'s.** The branch conflicts with `origin/main` in `docs/review-engine.md` and `tests/review.test.sh` (#372 merged first). Merge `origin/main`, keep both changes in each file (this branch's `plansDir` sentence and test block, #372's staged-paths text and tests), commit the merge, and re-run `review.test`.
- **F2 — non-blocking — `/codeo:implement`'s.** The branch changes `tests/doctor.test.sh` and `tests/readme.test.sh`, which the footprint does not list (`overlap.sh --outside`). Both are recorded deviations in `implement.md`. The plan has one round, so this does not block, but the next footprint written for this branch must list them.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-13

Graded base: e472b6aae97d889b7550a3b80356b5fb8f551e04

`sync-main.sh --abort-on-conflict` exited 0 (`the branch already contains origin/main`), so round 1's conflict is resolved (merge `c1d74f7`). No `Behind:` line.

Commands and output:
- `overlap.sh 377`: nothing printed, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/377/*.md`, `.rgignore`, `changelog.d/377.md`).
- Build: the `shell` suite's build command `true`, exit 0.
- Suite: `bash tests/run.sh` (whole, the diff alters code every criterion depends on): `all cases passed`, `exit=0`.
- `shellcheck -S warning` on the 13 changed shell files: three warnings, all in `tests/doctor.test.sh` lines 115, 1068, 1098, and the base commit `e472b6a` has the same three. `shellcheck -x` on the new scripts reports only info-level SC1091/SC2016, the same kinds the untouched files carry.
- `overlap.sh --outside 377`: `tests/doctor.test.sh`, `tests/readme.test.sh`.
- Diff: 30 files changed, 1608 insertions, 31 deletions against `origin/main`.
- No `qc/invariants-extra` or `qc/wiki-rules` overlay (exit 3), no invariants file, no shared environment; nothing here about an environment applies.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Repeat triage with nothing new reads no scanned dossier; one new merge reads only it | not met — a run that finds nothing new writes no `scan:` rows, so every later run reads the same dossiers again (F2); a deferred finding is never re-shown once its dossier is scanned (F1) | `skills/triage/SKILL.md` step 4 (`writes only its ## Log line`) against step 6 (rows are written only there); `tests/triage-scan.test.sh` proves `list` and `rows` work, not that a run records them |
| 2 | Open-issue lookup and duplicate check no longer load all closed bodies | met | `scripts/github.sh` `issue list` (no `body`), `tests/github.test.sh`, `tests/triage-skill.test.sh` (the `list-all` must-lack) |
| 3 | Ripgrep and glob searches skip `.codeo/done/` and `docs/plans/`; reads and scripts unchanged | met — the ripgrep part of the test did not run here (`rg` is not installed); the file's two patterns and its tracking are tested | `.rgignore`, `tests/rgignore.test.sh`; the docs say which tools read it |
| 4 | `review.sh` copies for `map` and `repoContext` leave `plansDir` out; an input plan is still sent | met | `scripts/review.sh` `export_copy`; the five `plansDir` cases in `tests/review.test.sh`, passing after the merge |
| 5 | Documented, tested pruning, no `qc-verdict` failure, no lost untriaged or unrecorded issue | not met — `prune.sh` treats a `scan:<N>` row as proof of triage, and F1 shows the row can exist while a finding is still undecided, so a prune can delete a dossier whose finding was never settled | `scripts/prune.sh`, `tests/prune.test.sh` (including a prune-only diff passing `qc-verdict.sh`); F1 |
| 6 | `bash tests/run.sh` passes and `shellcheck` is clean | met | whole suite `all cases passed`, `exit=0`; shellcheck as above, no new warning |

Documentation check: `docs/dossier.md` (Pruning and its diagram), `docs/skills.md`, `docs/configuration.md`, `docs/release-checklist.md`, `docs/review-engine.md`, `docs/clock.md` and `docs/troubleshooting.md` describe the code as written, in the present tense and without issue numbers; `links`, `readme`, `changelog` and `review-docs` pass. They describe the scan row as "dossier read, nothing left to ask", which is the F1 defect, not a documentation error.

#### Review

Independent review by an opus reviewer given the acceptance criteria and the diff only. Its verdict: not ready to merge. Findings, each checked against the text and the plan before classification:

- **F1 — blocking — `/codeo:plan`'s.** `skills/triage/SKILL.md` step 6 writes a `scan:<N>` row (`dossier read, nothing left to ask`) for every dossier step 1.1 read, whatever the engineer decided about its items, and a scanned dossier is never read again. A finding the engineer *defers*, or leaves unrecorded after a board failure (steps 5 and 6 promise "it comes back next run"), is therefore never shown again, and `prune.sh` then counts the row as triaged and can delete the dossier. Example: `qc.md` of #120 has finding P1, the engineer defers it, step 6 writes `qc:120:P1 | deferred` and `scan:120`, the next `triage-scan.sh list` omits 120. Root cause: the code does what the plan says (plan Task 5 and Task 4: one row per dossier read, text "nothing left to ask"), and that design does not hold for weak decisions. A new plan round has to decide when a dossier counts as scanned: for instance only when every item from it has a firm decision, or re-showing weak ledger rows of scanned dossiers, and what `prune.sh` checks beyond the scan row.
- **F2 — blocking — `/codeo:plan`'s.** Step 4 says a run that finds nothing new "writes only its `## Log` line", and scan rows are appended only at step 6, so such a run records nothing. The first run after the change reads every archived dossier; if all its findings are already decided there is nothing to ask, no row is written, and every later run reads them all again, defeating criterion 1 in the common steady state. The run file also does not record which dossiers were read, so a run resumed in a later turn that re-runs `list` at step 6 could mark dossiers merged in between as read without reading them. Same root cause as F1: the plan ties the row to a step that a quiet run never reaches.
- **F3 — non-blocking — `/codeo:implement`'s.** `scripts/prune.sh:132` and `docs/release-checklist.md:239` tell the engineer to run `cleanup.sh record <N>` when a removal record is missing. That verb writes a working-tree file and never commits (`scripts/cleanup.sh:41`), while `prune.sh` reads the records only from `origin/codeo/intake`, so following the hint leaves the issue held back until `intake.sh commit cleanup` runs. The hint should name that step (or `/codeo:cleanup`).
- **F4 — non-blocking — `/codeo:implement`'s.** `changelog.d/377.md` says `Config schema: unchanged` although the optional key `prune.keep` is added; earlier releases wrote `1 (adds the optional … key; a config without it is unchanged)`. The value must agree with every other fragment (`tools/changelog.sh` refuses a disagreement, as the round 1 suite run showed), so this is a wording matter for the release; the bullet already says the key is added.
- **F5 — non-blocking — `/codeo:implement`'s.** `prune.sh` `plan_of` falls back to the single plan file ending `-<N>.md` when a dossier has no usable plan path in its `## Outcome`; a file such as `2026-11-14-release-v1-0-6.md` would match issue 6 and `--apply` would stage it for removal. Not triggered by this repository's dossiers, all of which have a plan path that exists.
- **F6 — non-blocking — `/codeo:implement`'s.** `triage-scan.sh scanned` unions the local ledger with the intake tip, so `prune.sh` can accept a `scan:<N>` row that was never pushed, while the documentation calls the check "the triage ledger".
- **F7 — non-blocking — `/codeo:plan`'s.** `tests/doctor.test.sh` and `tests/readme.test.sh` are outside the footprint (round 1 deviations). Once `plan.md` has a `### Round 2` this becomes blocking by rule, so the new round's footprint must list both.

Deferred minors already recorded in `implement.md` (the unsafe-`plansDir` values `./`, `*` and `../x/..`, the glob-interpreted exclude pathspec, a detached HEAD at `--apply`, a plan shared by two issues) were not raised again. No issue was filed for this pass.

Routing: F1 and F2 are one design gap in how a dossier is marked as scanned, so the plan needs a new round; F3 to F6 ride along into `/codeo:implement` after it.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2026-12-13

Graded base: 25240bf53fecada62a56d5bf218809947c7c6fb1

`sync-main.sh --abort-on-conflict` exited 0 (`the branch already contains origin/main`). No `Behind:` line. Graded head `b0a962f`.

Commands and output:
- `overlap.sh 377`: nothing printed, exit 0.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/377/*.md`, `.rgignore`, `changelog.d/377.md`).
- Build: the `shell` suite's build command `true`, exit 0.
- Suite: `bash tests/run.sh` (whole: the diff alters code every criterion depends on): `all cases passed`, `exit=0`.
- `shellcheck -S warning` on the 13 changed shell files: three warnings, all in `tests/doctor.test.sh` lines 115, 1068 and 1098; the same three are in that file at the base commit `25240bf`.
- `overlap.sh --outside 377`: nothing printed, exit 0 (plan round 2's footprint covers `tests/doctor.test.sh` and `tests/readme.test.sh`).
- Diff: 25 files changed, 1622 insertions, 33 deletions against `origin/main` (`.codeo/` excluded).
- Spot checks, read-only: `triage-scan.sh open` lists 8 issues (190 259 261 265 301 303 336 340), `triage-scan.sh list` prints 144 dossiers (no scan row has been written yet on this repository's ledger).
- No `qc/invariants-extra` or `qc/wiki-rules` overlay (exit 3), no invariants file, no shared environment; nothing here about an environment applies.

| # | Acceptance criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Repeat triage with nothing new reads no scanned dossier; one new merge reads only it | met — for every dossier whose items all have a firm decision. A dossier with a deferred or fix-named item is read again by design (plan round 2, Q9); see F1 | `scripts/triage-scan.sh` `list`/`settle`/`open`, `tests/triage-scan.test.sh`, `skills/triage/SKILL.md` steps 1.1, 4 and 6 (a nothing-new run goes to step 6), `tests/triage-skill.test.sh` |
| 2 | Open-issue lookup and duplicate check no longer load all closed bodies | met | `scripts/github.sh` `issue list` (no `body`), `tests/github.test.sh`; `skills/triage/SKILL.md` line 250 and 304 use the one compact `issue list`; no `list-all` left outside `docs/plans/` |
| 3 | Ripgrep and glob searches skip `.codeo/done/` and `docs/plans/`; reads and scripts unchanged | met — the ripgrep part of `tests/rgignore.test.sh` did not run here (`rg` is not installed); its pattern checks ran and passed | `.rgignore`, `tests/rgignore.test.sh`; the glob tool is not verified (F8) |
| 4 | `review.sh` copies for `map` and `repoContext` leave `plansDir` out; an input plan is still sent | met | `scripts/review.sh` `export_copy`; the five `plansDir` cases in `tests/review.test.sh` |
| 5 | Documented, tested pruning, no `qc-verdict` failure, no lost untriaged or unrecorded issue | met | `scripts/prune.sh` (holds back an issue with no scan row, an undecided item, no removal record or a link; `--apply` stages only, refuses on the base branch), `tests/prune.test.sh`, `docs/dossier.md` Pruning, `docs/release-checklist.md` step 9; a deletion-only diff gives `no archived dossier in this PR` from `qc-verdict.sh` |
| 6 | `bash tests/run.sh` passes and `shellcheck` is clean | met | whole suite `all cases passed`, `exit=0`; shellcheck at warning level shows only the three warnings the base already has |

Documentation check: `docs/dossier.md` (Pruning and its flowchart), `docs/skills.md`, `docs/configuration.md`, `docs/release-checklist.md` (step 9), `docs/review-engine.md`, `docs/clock.md` and `docs/troubleshooting.md` describe what the code does after this change; the changed pages carry no issue numbers, "now" or history. Round 1's findings F3-F6 are fixed in plan round 2; F1 and F2 of round 2 are fixed (below). Two statements are slightly off: see F6 and F7.

#### Review

Independent review by an opus reviewer given the acceptance criteria and the diff only. Its verdict: ready to merge with fixes; nothing it found is a correctness or safety failure. Each finding was checked against the text and the plan before classification. F1 and F2 of round 2 are recapped, not raised again: F1 (blocking in round 2) and F2 (blocking in round 2) — fixed by `5671990`, `09b4e65` and the later commits of implement round 3; the reviewer traced a deferred item through two runs and `prune.sh` (no scan row while deferred; `scan:<N>` once filed) and a nothing-new run, and both behave as plan round 2 specifies.

- **F1 — non-blocking — `/codeo:plan`'s.** Criterion 1's "reads none of the dossiers it scanned before" does not hold for a dossier with a deferred or fix-named item: it gets no `scan:<N>` row, so every later run, including one with no new merges, reads it again. On the real ledger that is 8 dossiers. This is the design the engineer chose at plan round 2, Q9 ("a dossier with a deferred or fix-named item gets no row and is read again"), so the code does what the plan says; it is recorded so the engineer sees the cost. Step 2 could show a deferred item from its ledger row without re-reading its dossier, a possible later optimisation.
- **F2 — non-blocking — `/codeo:plan`'s.** The first run after this change lists all 144 archived dossiers, because no `scan:` row exists yet; neither the changelog fragment nor the docs say so. A one-time seeding of rows for dossiers whose fingerprints are all firm would remove the spike.
- **F3 — non-blocking — `/codeo:implement`'s.** A `|` inside a ledger row's Decision cell (a deferral reason such as `deferred — until a|b`) makes `scripts/triage-scan.sh` `open_numbers` read the last fragment as the decision, which looks firm: `settle` then writes `scan:<N>` and `prune.sh` could pass a dossier with an open item (it still needs a removal record). The parser is the one `intake.sh merge_ledger` already has; this diff adds a consumer. The test covers a pipe in the Item cell only. Deferred in `implement.md`; a rule against `|` in a decision, or a test, would close it.
- **F4 — non-blocking — `/codeo:implement`'s.** `scripts/triage-scan.sh:95` (`printf … | grep -qx`) and `scripts/prune.sh:57` (`git config … | grep -Eqx`) put `grep -q` on the right of a pipe under `pipefail`, the hazard class the project bans for `git … | head`; a here-string avoids it. Practically unreachable at present sizes.
- **F5 — non-blocking — `/codeo:implement`'s.** `settle` with no numbers is a usage error (`scripts/triage-scan.sh:37`) and the skill's nothing-new path does not say to skip the call when the `Dossiers read:` line is empty. Checked: the script behaves as stated.
- **F6 — non-blocking — `/codeo:implement`'s.** `docs/troubleshooting.md` says the script prints one `prune:` line when it cannot remove safely; when `git rm` refuses a locally modified file, git's own error is printed. `docs/dossier.md` says a pull request that only deletes under `.codeo/done/` passes `qc-verdict`; a prune pull request also deletes plan files (it still passes, since `qc-verdict` looks only under `done/`).
- **F7 — non-blocking — `/codeo:implement`'s.** `plan_of` removes only the first plan a dossier names, so later-round plans stay; the docs say "the plan each one names". A kept dossier that cites an older plan can be left with a dangling name (git keeps the file). Unused SC2016 `info` finding at `tests/prune.test.sh:289`.
- **F8 — non-blocking — unverified.** Whether Claude Code's Glob tool honours `.rgignore` is not tested; `docs/dossier.md` states the limit.

Routing: no blocking finding. F1 and F2 are the engineer's to accept or schedule; F3-F7 are polish for a later issue.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-13 — round 1: stopped at step 2 (conflict with #372 on main), back to /codeo:implement · cost: codeo 1.1.1 · 1m · opus-5-5 341k in + 739k cached / 3k out · time: model 0m27s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m34s · on linux-x86_64
- 2026-12-13 — round 2: whole suite passes, review found two design gaps in the scan watermark (F1, F2), back to /codeo:plan · cost: codeo 1.1.1 · 17m · opus-5-5 313k in + 4.4M cached / 20k out · sonnet-5-5 219k in + 1.4M cached / 7k out · time: model 6m02s · tools 11m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 17m18s · on linux-x86_64
- 2026-12-13 — round 3: whole suite passes, all six criteria met, no blocking finding, clear · cost: codeo 1.1.1 · 19m · opus-5-5 336k in + 6.1M cached / 36k out · sonnet-5-5 205k in + 919k cached / 6k out · time: time: model 18m28s · tools 0m48s · network 0m00s · engineer 0m00s · idle 0m00s · wall 19m16s · on linux-x86_64

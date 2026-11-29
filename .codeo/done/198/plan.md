# Issue #198 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 |
| Branch | `feat/198-stop-run-files-intake-drafts` |
| Updated | 2026-11-29 |

## Where this stands

Round 2, done: Q8-Q12 are answered, the plan is extended in place (Tasks 10-13, unstaged for your review) and the footprint covers the branch. #198 still holds `skill:triage`, `skill:cleanup`, `skill:issue` and `skill:close`. Next step: commit the plan, then `/codeo:implement`.

## Questions

### Q1 — How is the owner written into a run file's and a draft's name?

**Why it matters:** it fixes every path the skills, the scripts, `docs/dossier.md` and the tests name, and whether a script can tell whose a file is by its name alone. Today a triage or cleanup run is `<date>.md` (`-2`, `-3` from the local listing) and a draft is `new-<slug>/`. A GitHub login holds letters, digits and single hyphens, and so does a slug, so a hyphen cannot separate the two: `new-fix-jim-bob` would read as `bob`'s as well as `jim-bob`'s.

- A dot before the login, which no login or slug contains: `triage/2026-11-29.kbajpai.md`, a second run that day `2026-11-29.kbajpai-2.md`, `cleanup/2026-11-29.kbajpai.md`, and `new-<slug>.kbajpai/`. The owner is everything between the first dot and `.md` (less a `-<k>` counter), read by exact string comparison.
- A directory per login: `triage/kbajpai/2026-11-29.md`, `new/kbajpai/<slug>/`. Cleaner to parse, but it moves the ledger's neighbours a level down and changes every `restore triage` and `commit triage` reader, and `intake:<dir>` fingerprints change shape.
- A unique id instead of the login (the issue allows it): `2026-11-29.a41f.md`. No login needed, but step 0 then cannot tell which open run is the caller's without reading the file, and a second machine cannot find its own run.

I recommend the dot form. The login comes from `lib/identity.sh`'s `codeo_whoami`, the same call `lock.sh verify` uses; with no login the script refuses and names the reason, since triage and `/codeo:issue` both need `gh` anyway.

**Options:** dot before the login (recommended) · a directory per login · a unique id · something else, described in the answer.

**Answer:**
Dot before the login, as recommended. Given in the conversation: "go with your picks".

### Q2 — Does a script choose and check these names, or do the skills' words?

**Why it matters:** it decides whether "Tests cover each case" can mean a test that runs two logins against a scratch origin, or only a test that greps `SKILL.md` for a sentence. It also decides how much of `scripts/intake.sh` changes.

- A script. New `intake.sh` verbs: `run-file <triage|cleanup>` prints the caller's open run file when one exists and otherwise the next free name for today, counting from origin's intake branch as well as the local folder; `draft-dir <slug>` prints `new-<slug>.<login>`. `commit triage` and `commit cleanup` then add only the ledger, the removal records and the caller's own run files, so a stale local copy of another engineer's run file is never pushed over theirs (today `git add -f` on the whole folder does exactly that, the `intake.sh build` point in B6). `--drop` refuses a `new-*` directory owned by another login. The skills call the verbs and stop choosing names.
- The skills only. `SKILL.md` says to put the login in the name and to resume only one's own; `intake.sh` changes only for the ledger merge. Smaller, but nothing stops a session from getting it wrong, the stale-copy overwrite stays, and the tests can only check wording.

I recommend the script. It makes `commit`, which today reads no login, call `gh` for `triage`, `cleanup` and a `--drop` of a `new-*` directory; a commit of `<N>/` still needs none.

**Options:** a script, with the skills calling it (recommended) · the skills' words only.

**Answer:**
A script, with the skills calling it, as recommended. Given in the conversation: "go with your picks".

### Q3 — What happens to the run files and drafts already on the intake branch, which name no owner?

**Why it matters:** origin's `codeo/intake` holds about a hundred `triage/<date>.md` and `cleanup/<date>.md` files and may hold a `new-<slug>/` draft on another project. Step 0 must decide whether an old run file with an open question is anyone's to resume, and `--drop` whether an old draft may be removed.

- Leave them where they are and treat them as nobody's: never resumed at step 0, never rewritten by `commit` (it adds only owned files, so an old one is simply left on the branch), and an old `new-<slug>/` draft may still be dropped by whoever files it, with the script saying it had no owner. Triage's own collection (`intake:<dir>`) goes on reporting an unfiled old draft, so nothing is lost silently.
- Treat an unowned file as the caller's. Step 0 keeps resuming old open runs, which is the B6 behaviour for exactly the files that cannot be told apart.
- Rename them on the branch to carry a login taken from the commit that added them. One rewrite commit on `codeo/intake`; the commit author is a git name, not a GitHub login, so the mapping is a guess.

I recommend the first. Nothing is removed or renamed on the intake branch, which `docs/dossier.md` promises.

**Options:** leave them, nobody's (recommended) · the caller's · rename them once.

**Answer:**
Leave them, nobody's, as recommended. Given in the conversation: "go with your picks".

### Q4 — Which ledger decisions are "weaker", and what wins between two firm ones?

**Why it matters:** it is the whole rule `merge_ledger` gets. Today the later date wins and a tie keeps the local row (`scripts/intake.sh:261`), so engineer B's `deferred` on the 15th replaces engineer A's `filed #15` of the 14th and the item is shown again and filed twice. The Decision cell is free text: origin's ledger has `filed #N` (111 rows), `ready` (69), `dismissed` (20), `leave in the backlog`/`backlog` (29), `already #N` (11), `folded into #N`, `engineer will edit`, `resume`, and only `deferred` (2) and `fix named` (1) for the two decisions `SKILL.md` says come back next run.

- Two tiers, by the first word. Weak: a cell that starts `deferred` or `fix named`. Firm: everything else. A weak row never replaces a firm row for the same fingerprint, whatever the dates; a firm row always replaces a weak one; within a tier the later date wins and a tie keeps the local row, as now. So `deferred` cannot replace `filed #15` or `dismissed`, `backlog` can still become `ready` later, and a deliberate change of mind (`dismissed`, later `filed #20`) still lands.
- A full ranking (`filed` over `already` over `dismissed` over `backlog`/`ready` over the weak two), the higher rank winning regardless of date. Then a `dismissed` can never follow a `filed`, and `ready` can never return to `backlog`, both of which triage does on purpose today.
- Firm rows are final: once firm, never replaced at all. Simplest, but a `backlog` row could never become `ready`.

I recommend two tiers. One consequence to check: two engineers who file the same item on the same day both keep a firm row and the later push's local row wins the tie, so the ledger shows one issue number and the duplicate issue exists on the tracker; the ledger cannot prevent that, only the weaker-state case the issue names.

**Options:** two tiers, weak never replaces firm (recommended) · a full ranking · firm rows are final.

**Answer:**
Two tiers, weak never replaces firm, as recommended. Given in the conversation: "go with your picks".

### Q5 — Where does the refusal to archive into an existing `done/<N>` live, and does it cover the move back?

**Why it matters:** `/codeo:close` step 4 runs `git mv .codeo/<N> .codeo/done/<N>` itself; when `done/<N>` already exists (an issue that went through the flow before, or a base merge that brought an archive in) git nests it as `done/<N>/<N>/` and reports success. The same nesting happens the other way at the four places close runs `git mv .codeo/done/<N> .codeo/<N>` (a send-back, a conflict, a stash, an abandon) when a live `.codeo/<N>/` exists.

- A script, `scripts/archive.sh <N>` and `scripts/archive.sh --undo <N>`: it refuses with one line naming the directory that is in the way and exits non-zero, and otherwise does the `mkdir -p` and the `git mv`. Close's five `git mv` lines become calls to it. Testable against a scratch repository, both directions.
- The same script, archive direction only, as the acceptance criterion words it. The four un-archive lines keep their bare `git mv` and their nesting.
- Words in `skills/close/SKILL.md` only: "check `done/<N>` does not exist first". No script, and the test can only grep for the sentence.

I recommend the script in both directions. A refusal stops close and leaves the engineer to look: nothing merges or overwrites the two directories for them.

**Options:** a script, both directions (recommended) · a script, archive only · the skill's words only.

**Answer:**
A script, both directions, as recommended. Given in the conversation: "go with your picks".

### Q6 — This plan changes `skills/close/SKILL.md`, and #220 holds `exclusive:skill:close`. Wait for it, or leave close out?

**Why it matters:** #220 (branch `fix/220-make-shell-tests-deterministic-under`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) holds the lease `exclusive:skill:close` since 2026-11-28T23:37:51Z, for `tests/close-skill.test.sh`. Whichever way Q5 goes, the archive fix edits `skills/close/SKILL.md` and adds a case to `tests/close-skill.test.sh`, so this plan needs the same lock. #220 also lists `CONTRIBUTING.md`; this plan does not touch it. The other skills this plan changes (`skill:triage`, `skill:cleanup`, `skill:issue`) are free.

- Lock: this plan queues behind #220 for `skill:close` (`intake.sh lease wait`) and its hand-off to `/codeo:implement` waits until #220 closes and the lease is free. Everything is planned once and ships in one pull request.
- Re-scope: this plan ships the script from Q5 and its tests but leaves `skills/close/SKILL.md` calling bare `git mv`; a follow-up issue, filed now through `/codeo:issue`, switches close over once #220 has merged. No wait, but the fourth acceptance criterion is then met by the script alone and not by what close actually runs.
- Proceed and coordinate: take nothing, edit `skills/close/SKILL.md` alongside #220. The lease exists to refuse exactly this.

I recommend the lock. #220's changes to close are to its test file's determinism, so the wait is for one merge, and the criterion "archiving into an existing `done/<N>` fails clearly" is only true once close calls the guard.

**Options:** lock, wait behind #220 (recommended) · re-scope, close switched over in a follow-up issue · proceed and coordinate.

**Answer:**
Lock, wait behind #220, as recommended. Given in the conversation: "go with your picks".

### Q7 — Overlap with #220 on `glob:tests/close-skill.test.sh`: how do the two plans coexist?

**Why it matters:** `overlap.sh` found #220 (branch `fix/220-make-shell-tests-deterministic-under`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) and this plan both changing `glob:tests/close-skill.test.sh`; #220 makes the shell tests deterministic there, Task 6 adds guards. Q6 settled the lease on `skill:close`; this asks about the shared file itself, and whether the hand-off waits for #220 to merge or only for its lease.

- *Sequence after #220*: `/codeo:implement` starts once #220 has released `skill:close` and merged, so Task 6 builds on its version of the file. No merge conflict in the test. Recommended, as it follows from Q6.
- *Proceed and coordinate*: implement beside #220 and resolve the conflict in `tests/close-skill.test.sh` at merge.
- *Re-scope*: drop the `tests/close-skill.test.sh` guards from Task 6 and file them as a follow-up through `/codeo:issue`; close's criterion is then proved by `tests/archive.test.sh` alone.

**Options:** sequence after #220 (recommended) · proceed and coordinate · re-scope.

**Answer:**
Sequence after #220, as recommended. Given in the conversation: "go with your picks".

### Q8 — What makes a triage run "open", so `run-file` resumes it? (send-back from qc.md round 1, F1)

**Why it matters:** `run-file triage` prints `resume` only while some `### Q` block has an empty `**Answer:**` (`run_is_open`, `scripts/intake.sh`). The normal flow is that step 4 raises the questions and ends the turn, the engineer fills in every answer, and triage is run again to act on them at step 5. Every answer is then filled, so `run-file` prints `new …<login>.2.md`, step 0 starts a second run, and the answers are ignored. Nothing has reached the ledger yet (step 6 writes it), so the same items are raised again. A run is finished when step 6 has written its `## Outcome`; a run that "finds nothing new" writes only its `## Log` line and has no `### Q` block.

- *Open means a `### Q` block and no written `## Outcome`*: a run file is open while it holds at least one `### Q` heading and its `## Outcome` is still the `_Pending_` placeholder (or absent). An answered but unprocessed run resumes at step 5; a finished run (outcome written) and a question-free run never do. Recommended: it is the dossier's own definition of unfinished, and it needs no new marker.
- *Unanswered question only (as built)*: keep the rule and make step 0 say the engineer must name the run to resume it once answered. A script then cannot find the caller's own run unaided, which is what step 0 asked it to do.
- *A marker line*: step 6 appends `Done: <date>` and `run-file` treats a file without it as open. A second convention for what `## Outcome` already says.

Under the recommendation `run-file cleanup` prints `new` every time, since a cleanup run file holds no questions; the `resume` branch in `skills/cleanup/SKILL.md` step 0 and the words "which resumes the caller's own open run" for cleanup in `docs/skills.md` then go.

**Options:** open = a `### Q` and no written `## Outcome` (recommended) · unanswered question only · a marker line.

**Answer:**
Open means a `### Q` block and no written `## Outcome`, as recommended. Given in the conversation: "go with your picks".

### Q9 — Does `run-file` resume only today's run, or the caller's newest open run of any day? (send-back from qc.md round 1, F2)

**Why it matters:** `run_file` considers only files dated today (`is_run_file_of "$name" "$who" "$today"`), so a run asked on the 28th and answered on the 29th is orphaned and a new `2026-11-29.<login>.md` starts. The old step 0 resumed any run with an open question, whatever its date, and answering overnight is the usual case for questions asked in a file. The counter rule (`.2`, `.3`) is per day and is not in question.

- *Any day*: resume the caller's newest open run (by date, then counter); the next free name for a new run is still counted over today's files. The resumed file keeps its date. Recommended: it is the old behaviour, now limited to the caller's own files.
- *Today only (as built)*: a run left open overnight is abandoned and the next day starts again; the skill and `docs/dossier.md` say so.

**Options:** any day (recommended) · today only.

**Answer:**
Any day, as recommended. Given in the conversation: "go with your picks".

### Q10 — What does `intake.sh` do with a login it cannot name a file after? (send-back from qc.md round 1, F4)

**Why it matters:** file names assume a login holds only letters, digits and hyphens, so the first dot ends the date and the next ends the login. `codeo_whoami` returns what `gh api user` gives, which satisfies that, but in a hosted web session it may return the unverified `$CODEO_GITHUB_LOGIN`, any string. With `Bob.Smith` `run-file` names `2026-11-29.Bob.Smith.md`, which `is_run_file_of` never recognises as his: it is never committed or resumed. A login with `/` would put a path separator in the name.

- *Refuse*: `me()` dies with one `codeo:` line when the login is not `^[A-Za-z0-9-]+$`, before any name is built. Recommended: a login that is not a GitHub login is a misconfigured web session, and the line says which variable to fix.
- *Normalise*: replace other characters with `-`. Two logins could then map to one name, which is the collision this issue removes.
- *Leave*: document that the unverified login must be a valid GitHub login.

**Options:** refuse (recommended) · normalise · leave.

**Answer:**
Refuse, as recommended. Given in the conversation: "go with your picks".

### Q11 — Which of the review's small findings are fixed in this round? (send-back from qc.md round 1, F3, F5, F6)

**Why it matters:** these are non-blocking and `/codeo:triage` could collect them instead, but they touch the files this round already edits, and each is a few lines with a test.

- *F3*: a hand-made counter `2026-11-29.alice.08.md` is read by bash as octal and `run-file` aborts; read the counter in base 10.
- *F5*: `new-v1.2-fix` (an old draft whose slug has a dot) reads as owned by `2-fix` and is refused. The slug was never validated before, so a dot is rare; the fix would be to document it as a limit, since no rule can tell `2-fix` the login from `2-fix` the slug tail.
- *F6*: `skills/triage/SKILL.md` lines 84 and 199 still call a draft `new-<slug>/`; `docs/dossier.md:129` says "still accepted"; `docs/dossier.md:73-74` says the refusal names "the directory in the way", but for an untracked source it names the source.

**Options:** fix F3 and F6 in this round, document F5 as a limit (recommended) · fix all three, F5 by refusing a dotted slug at `draft-dir` and leaving old dotted drafts to the engineer · leave all three to `/codeo:triage`.

**Answer:**
Fix F3 and F6 in this round, document F5 as a limit, as recommended. Given in the conversation: "go with your picks".

### Q12 — Overlap with #233 on `README.md` and `glob:README.md`: how do the two coexist?

**Why it matters:** `overlap.sh 198` printed `233	README.md` and `233	glob:README.md` once `README.md` joined this plan's footprint (QC finding F7). #233 (branch `docs/233-make-codeo-command-s-help`, assignee kbajpai, step `qc (working)`, last verdict back to `/codeo:implement`) changes `README.md` in nine hunks; this branch changes one line, 333 (the `/codeo:issue` draft path). The hunks are about 20 lines apart. The same overlap was raised at `/codeo:qc`'s step 2 as `qc.md` Q1 and answered there; the answer is carried here because that question no longer sits in an open block `overlap.sh` can read.

- *Proceed and coordinate*: leave both edits; whichever branch merges second picks up the other's `README.md` through its sync with `main`. Recommended: one line, 20 lines apart.
- *Sequence after #233*: hold this plan's hand-off until #233 merges.
- *Re-scope*: drop the `README.md` line from this branch.

**Options:** proceed and coordinate (recommended) · sequence after #233 · re-scope.

**Answer:**
Proceed and coordinate. Carried over from the engineer's answer to the same overlap at `/codeo:qc` (`qc.md` Q1, 2026-11-29): "Proceed and coordinate".

## Notes

Calls made without a question; say so in any answer if one is wrong.

- One pull request for the whole issue. The four fixes share `scripts/intake.sh` and its test file, so splitting them would make each wait on the last.
- Cleanup's run records get the same owner-in-the-name treatment as triage's. Cleanup has no resume, so only the name and the commit's "own files only" rule apply to it.
- The removal records `cleanup/removed/<N>.md` and the leases are keyed by issue or resource and do not collide between engineers; they are untouched.
- The dossier format itself does not change (the issue's out-of-scope line): only file and directory names under `.codeo/intake/`, and the ledger's merge rule.
- Output shape: an implementation plan under `docs/plans/`, with documentation tasks for `docs/dossier.md` (Intake), `docs/skills.md`, `docs/skills-inventory.md` where a rule's text changes, and `changelog.d/198.md` with a `Shared state:` line, since the names on `codeo/intake` change.

- The run-file counter is a dot, not a hyphen (my call, refining Q1): `<date>.<login>.md`, then `<date>.<login>.2.md`. A login may end in digits, so `bob-2` and `bob`'s second run would otherwise share a name.

## Outcome

**Plan:** `docs/plans/2026-11-29-intake-collisions-198.md`, an implementation plan (nine test-first tasks, each ending in a `bash tests/run.sh <pattern>` proof; Task 9 runs the whole suite). No separate reference doc: the behaviour is described by the pages below.

**Decisions (Q1-Q7), all the recommended option:**
- Owner in the name after a dot: `<date>.<login>.md`, `<date>.<login>.2.md`, `new-<slug>.<login>/`. The counter is a dot, my refinement of Q1, so a login ending in digits cannot collide. Rejected: a directory per login (moves the ledger's neighbours, changes `intake:<dir>` fingerprints), a unique id (step 0 could not find the caller's own run).
- A script chooses and checks the names: `intake.sh run-file` and `draft-dir`, `commit triage|cleanup` pushes only the caller's run files and the ledger, `--drop` refuses another login's draft. Rejected: the skills' words only (nothing stops a wrong name; the stale-copy overwrite stays).
- Old unowned run files and drafts stay on `codeo/intake` and are nobody's. Rejected: treating them as the caller's (keeps B6), renaming them (the commit author is not a GitHub login).
- Ledger: `deferred` and `fix named` are weak and never replace a firm decision; otherwise the later date wins. Rejected: a full ranking (blocks `dismissed` after `filed` and `ready` back to `backlog`, both done on purpose), firm rows final (`backlog` could never become `ready`).
- `scripts/archive.sh <N>` and `--undo <N>` are the only way close moves a dossier into or out of `done/`, and refuse an existing destination. Rejected: archive direction only, the skill's words only.
- #220 holds `skill:close` and both plans change `tests/close-skill.test.sh`: this plan waited for the lease (Q6) and implements after #220 (Q7). Rejected: re-scoping close out, proceeding alongside.

**Documentation the plan changes:** `docs/dossier.md` (Intake, and the `done/<N>` paragraph under Where), `docs/skills.md` (the triage, cleanup, issue and close entries), `docs/skills-inventory.md` with its pin where a rule's text changes, `changelog.d/198.md` (`Shared state:` names the changed intake names). `docs/handoff.md` moves no page.

**Intake questions resolved:** none.


### Round 2 — 2026-11-29
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-11-29-intake-collisions-198.md`, extended in place with a `Round 2` section: Tasks 10-13, test-first, each proved by `bash tests/run.sh <pattern>`; Task 13 runs the whole suite. The earlier tasks stand as written.

**Decisions (Q8-Q12), all the recommended option:**
- A triage run is open while it has a `### Q` block and no written `## Outcome`; answers filled in do not close it. Rejected: the unanswered-question rule as built (an answered run starts a second run), a marker line (a second convention for what `## Outcome` says).
- `run-file` resumes the caller's newest open run from any day; only the counter for a new name is counted over today's files. Rejected: today only (a run answered overnight is orphaned).
- `me()` refuses a login outside `[A-Za-z0-9-]`. Rejected: normalising (two logins could map to one name), leaving it.
- F3 (base-10 counter) and F6 (stale wording) are fixed; F5 (an old draft slug with a dot) is documented as a limit. Rejected: refusing dotted slugs at `draft-dir`, leaving all three to `/codeo:triage`.
- The overlap with #233 on `README.md` is *proceed and coordinate* (Q12, carried from the answer at `/codeo:qc`).

**Documentation the round changes:** `docs/dossier.md` (Intake), `docs/skills.md` (triage and cleanup entries), `skills/triage/SKILL.md`, `skills/cleanup/SKILL.md`, `changelog.d/198.md`. `docs/handoff.md` moves no page.

**Intake questions resolved:** none.

The footprint now covers the branch: `README.md` and `tests/cleanup.test.sh` are added to `files:` (QC F7).

### Footprint

```
files:      scripts/intake.sh, scripts/archive.sh, skills/triage/SKILL.md, skills/cleanup/SKILL.md, skills/issue/SKILL.md, skills/close/SKILL.md, tests/intake.test.sh, tests/archive.test.sh, tests/triage-skill.test.sh, tests/cleanup-skill.test.sh, tests/issue-skill.test.sh, tests/close-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, docs/dossier.md, docs/skills.md, docs/skills-inventory.md, changelog.d/198.md, docs/plans/2026-11-29-intake-collisions-198.md, README.md, tests/cleanup.test.sh
wiki:       none
exclusive:  skill:triage, skill:cleanup, skill:issue, skill:close
sequenced:  locked — skill:close behind #220 (Q6); after #220 — both change tests/close-skill.test.sh (Q7); beside #233 — README.md (Q12)
```

## Log

- 2026-11-29 — Q1-Q6 raised · cost: 1m · fable-5-2 90k in + 510k cached / 6k out
- 2026-11-29 — Q1-Q6 answered, plan drafted (plan-draft.md) · cost: unavailable until the hand-off
- 2026-11-29 — plan approved, footprint committed, overlap with #220 raised as Q7 · cost: unavailable until the hand-off
- 2026-11-29 — Q7 answered; took skill:triage, skill:cleanup, skill:issue; waiting for skill:close behind #220 · cost: unavailable until the hand-off
- 2026-11-29 — planned: docs/plans/2026-11-29-intake-collisions-198.md; took skill:close after #220 released it · cost: 250m · fable-5-2 108k in + 881k cached / 12k out · sonnet-5-5 276k in + 3.5M cached / 25k out
- 2026-11-29 — round 2 (send-back from qc.md round 1): Q8-Q11 raised · cost: 1m · sonnet-5-5 22k in + 436k cached / 1k out
- 2026-11-29 — round 2 planned (send-back from qc.md round 1): Tasks 10-13 added to docs/plans/2026-11-29-intake-collisions-198.md; Q8-Q12 answered; leases still held · cost: 32m · sonnet-5-5 44k in + 2.2M cached / 16k out

# Issue #198 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 |
| Branch | `feat/198-stop-run-files-intake-drafts` |
| Updated | 2026-11-29 |

## Where this stands

Round 2 is written: clear, forward to `/codeo:close`. The build exits 0 and the full `shell` suite passes on the merged tree; all five criteria are met on this pass's own output. The opus review found no Critical item; six non-blocking findings (F8-F13) are recorded as later work. Next step: `/codeo:close`.

## Questions

None. (Q1, the overlap with #233, is answered: proceed and coordinate.)

## Notes

- Later work, for `/codeo:triage` (no issue number): one login on two machines reads a stale local run file before origin's and can write it back; two criterion tests hard-code their names instead of taking them from `run-file` and `draft-dir`; `docs/dossier.md` and `docs/skills.md` omit that `archive.sh` also refuses a missing source; two `archive.sh --undo` sites in `skills/close/SKILL.md` (resume after the archive push, stash) do not say a refusal is a stop; the `scripts/intake.sh` header comment names the rename `new-<slug>`; the login is compared case-sensitively against a hand-typed web login, and an abandoned open run cannot be given up.

## Outcome

### Round 1 — 2026-11-29

Graded base: 04fc6f0a7d75dd1fe1e40e14d32925c63eaeab4b

**Sync and overlap.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 198` raised #233 on `README.md` as Q1; the engineer answered *proceed and coordinate*, and a re-run printed nothing. #233's `README.md` hunks end about 20 lines above this branch's one changed line (333).

**Scope.** `git diff origin/main...HEAD --stat`: 22 files, 1284 insertions, 64 deletions. `scope.sh origin/main HEAD`, quoted:

```
scope: suite shell needed for unclassified paths:
  .codeo/198/implement.md
  .codeo/198/init.md
  .codeo/198/issue.md
  .codeo/198/plan.md
  README.md
  changelog.d/198.md
suite.shell=true
```

No `deploy=` line: no shared environment is configured, so there is no `#### Environment` block.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the suite's `test`): `all cases passed`, exit 0, 72 s, no `FAIL` line. Every statement here is from this pass's own run.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| Two logins running triage the same day produce two run files | met for the file names, with F1 and F2 against how a run is resumed | `two_logins_the_same_day_make_two_run_files` (`tests/intake.test.sh`); `run_file` / `is_run_file_of` in `scripts/intake.sh` |
| A `deferred` row cannot replace `filed #N` | met | `deferred_cannot_replace_filed`, `fix_named_cannot_replace_filed` (`tests/intake.test.sh`); the reviewer found the tiers in `merge_ledger` correct |
| Two drafts with one slug do not overwrite each other | met | `two_drafts_with_one_slug_do_not_overwrite`, `drop_refuses_another_logins_draft` (`tests/intake.test.sh`) |
| Archiving into an existing `done/<N>` fails clearly | met | `archive_refuses_when_done_n_exists` (`tests/archive.test.sh`); `scripts/archive.sh` prints one `archive:` line and moves nothing; every `git mv` in `skills/close/SKILL.md` goes through it |
| Tests cover each case | met | the four tests above, each in a file the full suite ran |

**Documentation check.** `docs/dossier.md`, `docs/skills.md`, `README.md:333` and `changelog.d/198.md` describe the owned names, the ledger rule and `archive.sh`. `changelog.d/198.md` carries both required header lines. The added lines use no "now" or "no longer"; the `(#198)` tags follow the other fragments. Two pages overstate what the code does (F1, F2, F5), and F6 is wording.

**Independent review** (opus, given the criteria and the diff only): no Critical finding; two Important (F1, F2), which I confirmed by reading `run_is_open` and `run_file` in `scripts/intake.sh`; the rest Minor. Quoted in plain text: "Ready to merge: With fixes."

**Footprint.** `overlap.sh --outside 198` printed `README.md` and `tests/cleanup.test.sh`, which `implement.md` had flagged. On a first-round plan this is not blocking; it is `/codeo:plan`'s, because the work needs both files and only a plan round can add them to `### Footprint`.

**Findings**

- **F1 — blocking, `/codeo:plan`'s.** `run-file` returns `resume` only when some `**Answer:**` is empty (`run_is_open`, `scripts/intake.sh:380`). The normal flow is that step 4 raises the questions and ends the turn, the engineer answers every one in the file, and triage is invoked again. Every answer is then filled, so `run-file` prints `new …<login>.2.md` and step 0 starts a second run. Nothing has reached the ledger yet (that happens at step 6), so the same items are raised again and the answers are ignored. The code does what the plan wrote ("an open question … an `**Answer:**` line followed only by blank lines"); the plan's definition of an open run was wrong. The run's own state (for example `## Outcome` still `_Pending_`) has to count as open.
- **F2 — blocking, `/codeo:plan`'s.** `run_file` filters on `is_run_file_of "$name" "$who" "$today"`, so only today's run is ever resumed; a run left open past midnight UTC is orphaned and the next day starts a new one. The plan's counter rule is "for today", but resuming is not tied to a day. `skills/triage/SKILL.md` step 0 and `docs/dossier.md` (~line 132) leave the same-day limit out.
- **F3 — non-blocking, `/codeo:implement`'s.** A hand-made zero-padded counter (`2026-11-29.alice.08.md`) is read by bash as octal and `run-file` exits 1.
- **F4 — non-blocking, `/codeo:plan`'s.** `me()` never checks that the login has no dot or `/`. An unverified web-session `$CODEO_GITHUB_LOGIN` such as `Bob.Smith` yields a run file `is_run_file_of` never recognises, so it is never committed or resumed. Rejecting anything outside `[A-Za-z0-9-]` in `me()` closes it.
- **F5 — non-blocking, `/codeo:implement`'s.** Old drafts with a dot in the slug (`new-v1.2-fix`) read as owned by `2-fix` and are refused. `docs/skills.md:269` and `skills/cleanup/SKILL.md` step 0 imply cleanup can resume, but a cleanup run file holds no questions, so `run-file cleanup` always prints `new`.
- **F6 — non-blocking, `/codeo:implement`'s.** `skills/triage/SKILL.md:84` and `:199` still call a draft `new-<slug>/`. `docs/dossier.md:129` says "still accepted". `docs/dossier.md:73-74` says the refusal names "the directory in the way", but for an untracked source it names the source.
- **F7 — non-blocking, `/codeo:plan`'s.** The footprint omits `README.md` and `tests/cleanup.test.sh` (above).

Set aside, as outside the criteria: two machines under one login racing on one name; a stale fetch missing origin's newer counter; two engineers writing the same `cleanup/removed/<N>.md` (older than this change); the new impossibility of moving a firm decision back to `deferred` (the plan chose it); and the string-presence style of the skill guards (the repo's convention).

No issue was filed for this pass.

**Routing.** F1 and F2 are blocking and the plan was wrong, so the change goes back to the plan, which also adds the two files to the footprint. F3 to F6 ride along in the corrected plan's round, or go to `/codeo:triage` if the engineer would rather.

**Verdict: back to `/codeo:plan`.**


### Round 2 — 2026-11-29

Graded base: 1f6053d4ce730768b0a417149215c9c57add1b4e

Behind: merged 1 commit(s) from origin/main before grading

**Sync and overlap.** `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))` and `sync-main: also changed on main: README.md` (the merged #233). Re-checked against this branch's one `README.md` change: line 337 still reads `.codeo/intake/new-<slug>.<login>/issue.md` after the merge. `overlap.sh 198` and `overlap.sh --outside 198` printed nothing: the footprint now covers every changed path (round 1's F7 is closed).

**Scope.** `git diff origin/main...HEAD --shortstat`: 23 files changed, 1671 insertions, 80 deletions. `scope.sh origin/main HEAD`, quoted:

```
scope: suite shell needed for unclassified paths:
  .codeo/198/implement.md
  .codeo/198/init.md
  .codeo/198/issue.md
  .codeo/198/plan.md
  .codeo/198/qc.md
  README.md
  changelog.d/198.md
suite.shell=true
```

No `deploy=` line: no shared environment is configured, so there is no `#### Environment` block.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the suite's `test`) on the merged tree: `all cases passed`, exit 0, 71 s, no `FAIL` line. Every statement here is from this pass's own run.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| Two logins running triage the same day produce two run files | met | `run_file_triage_names_today_and_login`, `run_file_resumes_only_the_callers_open_run`, `two_logins_the_same_day_make_two_run_files` (`tests/intake.test.sh`); the reviewer's scratch run with two clones and a stub `gh` gave `<date>.alice.md` and `<date>.bob.md` (F2 below on how strongly the last test proves it) |
| A `deferred` row cannot replace `filed #N` | met | `deferred_cannot_replace_filed`, `fix_named_cannot_replace_filed`, `filed_replaces_deferred_whatever_the_date` (`tests/intake.test.sh`); `merge_ledger` tiers |
| Two drafts with one slug do not overwrite each other | met | `two_drafts_with_one_slug_do_not_overwrite`, `drop_refuses_another_logins_draft`, `draft_dir_prints_new_slug_dot_login` (`tests/intake.test.sh`) |
| Archiving into an existing `done/<N>` fails clearly | met | `archive_refuses_when_done_n_exists` (`tests/archive.test.sh`); every `git mv` in `skills/close/SKILL.md` goes through `scripts/archive.sh` (guards in `tests/close-skill.test.sh`) |
| Tests cover each case | met | the tests above, each in a file the full suite ran; F2 notes two of them prove their criterion in pieces |

**Documentation check.** `docs/dossier.md`, `docs/skills.md`, `README.md:337`, `changelog.d/198.md` and the four skills describe the owned names, the open-run rule, the tiered ledger and `archive.sh`. `changelog.d/198.md` keeps both required header lines. The triage skill and `run-file` agree at every stopping point: step 4 writes `## Outcome` as `_Pending — written at the hand-off._` with the `### Q` entries, notes go under `## Notes`, step 6 replaces the placeholder, and a question-free run is never open. Two omissions are F5 and F6.

**Independent review** (opus, given the criteria and the diff only; it ran the intake, archive, triage-skill, cleanup-skill, close-skill, issue-skill, inventory and changelog tests from a separate worktree and a scratch two-clone run): no Critical finding; two Important and five Minor, classified below. Quoted in plain text: "With fixes."

**Findings**

- F1 (blocking in round 1) — fixed by `e5ef14d` and `ebae777`: a fully answered run is resumed; the triage skill keeps `## Outcome` pending until step 6.
- F2 (blocking in round 1) — fixed by `e5ef14d`: `run-file` resumes the caller's newest open run from any day.
- F3-F7 of round 1 — fixed by `e5ef14d`, `d24e5cc`, `690b17a` and the plan's footprint round, or documented as the plan decided.
- F8 — non-blocking, `/codeo:plan`'s. `run_file` reads the local copy of a run file before origin's (`scripts/intake.sh:419-421`), and `run_paths` re-adds every own run file. One login on two machines can therefore finish a run on machine B, then on machine A be sent to step 5 of the finished run, and A's next `commit triage` writes the stale `_Pending` copy back over origin's. The plan chose "local first" (answers not yet committed) and never covered the second machine; the criteria concern two logins, and the old whole-directory commit already overwrote a stale own file. Left non-blocking on that ground; the engineer may send it back.
- F9 — non-blocking, `/codeo:implement`'s. `two_logins_the_same_day_make_two_run_files` and `two_drafts_with_one_slug_do_not_overwrite` hard-code the two names and only commit them, so they would pass on the base commit's whole-directory commit; the criteria are covered by these plus the `run-file` and `draft-dir` naming tests. Each should take its name from `run-file triage` / `draft-dir fix-it` under each login.
- F10 — non-blocking, `/codeo:implement`'s. `docs/dossier.md` (the `archive.sh` paragraph) and `docs/skills.md` say `archive.sh` refuses when the destination exists or the source is untracked; it also refuses a missing source.
- F11 — non-blocking, `/codeo:implement`'s. `skills/close/SKILL.md:219` (resume after the archive push) and `:687` (stash) run `archive.sh --undo <N>` with no "a refusal is a stop"; step 4 and the review-feedback path (`:256`, `:461`) have it. I confirmed both lines.
- F12 — non-blocking, `/codeo:implement`'s. The header comment of `scripts/intake.sh` (lines 18-20) still names the rename `new-<slug>` to `<N>`; it is `new-<slug>.<login>`.
- F13 — non-blocking, `/codeo:plan`'s. The login is compared as an exact string, so a web session's hand-typed `CODEO_GITHUB_LOGIN` in another case than `gh`'s canonical one will not resume the engineer's own run or draft; and an abandoned open run is resumed on every later triage with no way to give up on it.

Set aside, as outside the criteria: a web session without `CODEO_GITHUB_LOGIN` cannot run triage or cleanup (documented); a legacy `new-<slug>/` draft is accepted from anyone with a note; a legacy slug with a dot reads as owned by the text after the dot (documented); a firm decision can never be downgraded to `deferred` (the plan's choice); a counter race between two machines of one login; old unowned `<date>.md` run files are never resumed.

No issue was filed for this pass; the role check allows it, so F8-F13 are recorded as later work under `## Notes` for `/codeo:triage`.

**Routing.** No blocking finding: the build passes, the full suite passes, all five criteria are met on this pass's own output, and the only Important items are one multi-machine edge the plan set aside and a test-strength point.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-29 — Q1 raised (overlap with #233 on README.md) · cost: 0m · opus-5-5 85k in + 430k cached / 2k out
- 2026-11-29 — Q1 answered (proceed and coordinate); round 1: build exit 0, suite passed, back to /codeo:plan · cost: 20m · opus-5-5 202k in + 2.6M cached / 21k out · sonnet-5-5 107k in + 1.3M cached / 4k out
- 2026-11-29 — round 2: build exit 0, suite passed, all criteria met, clear · cost: 6m · opus-5-5 383k in + 3M cached / 22k out · sonnet-5-5 24k in + 1.1M cached / 2k out

# Issue #198 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 |
| Branch | `feat/198-stop-run-files-intake-drafts` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 is written: back to `/codeo:plan`. The build exits 0 and the full suite passes, and all five criteria are met as the plan wrote them. Two blocking findings: `run-file` starts a second run when every question in the open run is answered (F1), and it never resumes a run from an earlier day (F2); both are the plan's. The plan's footprint also needs `README.md` and `tests/cleanup.test.sh` (F7). Next step: `/codeo:plan`.

## Questions

None. (Q1, the overlap with #233, is answered: proceed and coordinate.)

## Notes

None.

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


## Log

- 2026-11-29 — Q1 raised (overlap with #233 on README.md) · cost: 0m · opus-5-5 85k in + 430k cached / 2k out
- 2026-11-29 — Q1 answered (proceed and coordinate); round 1: build exit 0, suite passed, back to /codeo:plan · cost: 20m · opus-5-5 202k in + 2.6M cached / 21k out · sonnet-5-5 107k in + 1.3M cached / 4k out

# Issue #198 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/198 |
| Branch | `feat/198-stop-run-files-intake-drafts` |
| Updated | 2026-11-29 |

## Where this stands

Round 2 done: tasks 10-13 of the plan's Round 2 section are complete, reviewed and pushed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- No shared environment is configured: no lease was taken for one and nothing was deployed. The `skill:triage`, `skill:cleanup`, `skill:issue` and `skill:close` leases stay held until `/codeo:qc`'s clear verdict.
- Step 2a merged `origin/main` (one commit, the merged #220) cleanly; it touched `tests/close-skill.test.sh`, which Task 6 also edits, with no conflict.
- Plan gaps, for `/codeo:qc` and the engineer: the plan's footprint omits two files the change had to edit — `tests/cleanup.test.sh` (its two cases broke under the login requirement) and `README.md` (line 333 still named the old draft path). `qc-verdict` checks the archived footprint against the branch's changed paths, so both need adding to `### Footprint` in `plan.md` (`/codeo:plan`'s file) before `/codeo:close`.
- Later work, for `/codeo:triage` (no issue number): `skills/triage/SKILL.md` lines 84 and 199 still describe a draft as `new-<slug>/` and say nothing of another engineer's draft that `/codeo:issue` cannot resume under the caller's login; the same login on two machines racing on one run-file name is not documented as a known limit; `restore triage` writes other engineers' run files into the local clone (never committed); `cleanup`'s `resume` branch is dead because a cleanup run file has no `### Q` blocks; tests are missing for a bad slug's stderr line, a same-tier weak-versus-weak ledger date, a `filed — deferred` anchoring case and `archive.sh`'s not-in-a-repo guard.

- Later work, for `/codeo:triage` (no issue number), added by round 2: the triage `must_lack` guards cover four of the ten sites that moved from `## Outcome` to `## Notes`; the awk in `run_is_open` ignores code fences, CRLF and a second `## Outcome`; `me()` accepts a leading hyphen (`-`); a run resumed from many days ago may hold stale questions and the skill says nothing about them; `skills/triage/SKILL.md` line 58 does not mention `## Notes`.

## Outcome

**Built** (the commits on the branch since the plan, `21d5f46`..`f521e87`):
- Task 1 — `scripts/intake.sh` learns who is acting (`me()` from `codeo_whoami`), `draft-dir <slug>` prints `new-<slug>.<login>`, and `commit` / `--drop` refuse another login's draft; a legacy unowned `new-<slug>` is allowed with a note.
- Task 2 — `run-file <triage|cleanup>` prints `resume` or `new` plus the path (`<date>.<login>.md`, then `.2`, `.3`, counted on origin and locally), and `commit triage|cleanup` pushes only the ledger, `removed/` and the caller's own run files. Task 2b fixed `tests/cleanup.test.sh`, pinned the `bob` / `bob-2` boundary, pinned `CODEO_TODAY` and stopped an empty root commit.
- Task 3 — `merge_ledger` tiers: a decision starting `deferred` or `fix named` never replaces a firm one.
- Task 4 — `scripts/archive.sh <N>` and `--undo <N>` refuse an existing destination and an untracked source, touching nothing; fix round 1 added the tracked check and the repository guard.
- Tasks 5-6 — the triage, cleanup, issue and close skills call `run-file`, `draft-dir` and `archive.sh`; their guard tests use single-line needles proven to hit the old text. Fix rounds: two vacuous guards (Task 5) and the un-archive-before-round order plus re-deriving `DRAFT` on resume (Task 6).
- Task 7 — `docs/dossier.md` (Where, Intake), `docs/skills.md` and `README.md` describe the owned names, the ledger rule and `archive.sh`; the fix round corrected a stale README path and a wrong "only triage resumes".
- Task 8 — `changelog.d/198.md`. The inventory pin is unchanged: `tests/inventory.test.sh` hashes only the bullets of `docs/skills-inventory.md`, and none of them states the changed behaviour.
- Task 9 — the whole suite.

**Documentation pages changed:** `docs/dossier.md`, `docs/skills.md`, `README.md` (not in the plan), `changelog.d/198.md`.

**Build result:** the shell suite's build command is `true`; it exited 0. The full suites are `/codeo:qc`'s. For reference, `bash tests/run.sh` also exited 0, ending `all cases passed`.

**Review:** every task passed its spec and quality review on the subagent model (sonnet); Tasks 4, 5 and 7 needed a fix round, Tasks 2, 6 one follow-up commit. The whole-branch review ran a scratch two-engineer flow end to end and found all five acceptance criteria met, with no Critical or Important finding and the five Minor items listed under Notes.

**Deviations from the plan:**
- `tests/cleanup.test.sh` and `README.md` were edited though the plan's File Structure and footprint omit them (Notes above).
- Task 2b and the fix rounds above are additional commits; no plan task was dropped or reordered.
- Nothing else; no other skills' dossiers and no plan text were touched.

### Round 2 — 2026-11-29
(after plan.md round 2)

Step 2a: `sync-main.sh` printed `sync-main: the branch already contains origin/main`; `overlap.sh 198` printed nothing (the overlap with #233 on `README.md` is Q12 in `plan.md`, *proceed and coordinate*).

**Built** (commits `e5ef14d`..`ebae777`, Tasks 10-13 of the plan's Round 2 section):
- Task 10 — `run-file` resumes an unfinished run: a run file is open while it has a `### Q` and its `## Outcome` is absent, empty or starts `_Pending`; it resumes the caller's newest open run from any day (date, then counter); a new name's counter is counted over today's files only and read in base 10. `done_run` in `tests/intake.test.sh` gained an outcome; seven new cases.
- Task 11 — `me()` refuses a login outside `[A-Za-z0-9-]` with one `intake:` line naming the login and `CODEO_GITHUB_LOGIN`; three new cases.
- Task 12 — `skills/triage/SKILL.md`, `skills/cleanup/SKILL.md`, `docs/dossier.md`, `docs/skills.md` and `changelog.d/198.md` say what `run-file` does (any day, open means a question and no written outcome, cleanup is always `new`), the two stale `new-<slug>/` lines read `new-<slug>.<login>/`, the dotted-slug limit is documented, and the `archive.sh` refusal "names the path in the way". Guards in `tests/triage-skill.test.sh` and `tests/cleanup-skill.test.sh`, proven to fail on the old text.
- Fix wave (`ebae777`, from the final review) — the triage skill wrote interim notes into `## Outcome`, so a stopped run read as closed. Step 4 now creates the run file with `## Outcome` = `_Pending — written at the hand-off._`, every interim note goes under `## Notes`, and step 6 replaces the placeholder. Nine new guards; the comment above `me()` corrected.
- Task 13 — the whole suite.

**Documentation pages changed:** `docs/dossier.md`, `docs/skills.md`, `changelog.d/198.md` (and the two skills above).

**Build result:** the shell suite's build command is `true`; it exited 0. For reference, `bash tests/run.sh` exited 0, ending `all cases passed`. The inventory pin is unchanged.

**Review:** every task passed its task review on the subagent model (sonnet), none needed a fix round; the final review found one Important issue (the Outcome timing above), fixed in one wave and re-reviewed as approved.

**Deviations from the plan:** the Outcome-timing fix (`skills/triage/SKILL.md` steps 1, 4, 5, 6 and its guards) is beyond Task 12's text; the plan did not foresee that the skill itself wrote into `## Outcome`. Nothing else; `README.md` and `tests/cleanup.test.sh` are now in the footprint.

## Log

- 2026-11-29 — implemented: tasks 1-9, build exit 0 · cost: 34m · sonnet-5-5 802k in + 24.9M cached / 154k out
- 2026-11-29 — implemented round 2 (after plan.md round 2): tasks 10-13, build exit 0 · cost: 14m · sonnet-5-5 445k in + 12.5M cached / 76k out

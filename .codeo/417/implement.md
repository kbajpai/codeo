# Issue #417 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-14 |

## Where this stands

Round 1 done. All 12 tasks of the plan are built, reviewed and committed; the build command ran clean. Nothing is open. Next: `/codeo:qc`.

## Questions

### Q1 — #405 also plans to change `glob:docs/troubleshooting.md`: proceed and coordinate, sequence after #405, or re-scope?

**Why it matters:** #405 (`feat/405-make-codeo-home-single-home`, assignee kbajpai, step `init`) lists `docs/troubleshooting.md` in its footprint. This plan's Task 11 edits the *Checks from /codeo:doctor* group of that page: the group's intro and summary count, the `superpowers.`, `agy.` and `suites.` entries, and two new entries (`git-identity.`, `host-service.`). #405's pages are about the home container (`home-checkout.md`, `quickstart.md`, `setting-up.md`), so I expect it to touch other sections, but its text is not written yet, and its `host-service`-adjacent wording about the home container could land near mine. The two are edits to different parts of one long file, which git merges cleanly unless the same lines move.
**Options:**
- **proceed and coordinate (recommended).** Implement now; whichever of the two merges second merges the base branch in (step 2a does this) and re-reads the page. Costs a possible small conflict in `docs/troubleshooting.md`, and a note on #405 that Task 11 adds a `host-service.` entry which may need to agree with how #405 words the home container's host service.
- **sequence after #405.** Wait for #405 to merge. No conflict risk, but this branch waits through #405's unanswered questions, its plan and its implementation.
- **re-scope.** Drop Task 11 from this plan and file the troubleshooting entries as a follow-up. Leaves `tests/readme.test.sh` (Q2) and the `doctor_checks` list out of step, so not advised.

**Answer:**
proceed and coordinate. Implement now; whichever of #417 and #405 merges second merges the base branch in and re-reads the page; a note for #405 that Task 11 adds a `host-service.` entry.

### Q2 — #405 also plans to change `glob:tests/readme.test.sh`: proceed and coordinate, sequence after #405, or re-scope?

**Why it matters:** #405 lists `tests/readme.test.sh` in its footprint. This plan changes it in Task 11 only: the `doctor_checks` list gains `git-identity` and `host-service`, and "twenty-six" becomes "twenty-eight" in the header comment and one failure message. Those are three lines in the doctor checks section of the file; #405 most likely edits other checks (quick start, home checkout). The risk is a textual conflict if #405 touches the same checks block, and a count that would disagree if another workflow adds a doctor row first.
**Options:**
- **proceed and coordinate (recommended).** Implement now; the second to merge resolves any conflict, and a failing `tests/readme.test.sh` after a merge names the exact entry that is missing.
- **sequence after #405.** Wait for it, as for Q1.
- **re-scope.** Leave the `doctor_checks` list and the count to a follow-up; `bash tests/readme.test.sh` would then fail for the two new rows, so the new rows would have to go too.

**Answer:**
proceed and coordinate. Implement now; the second to merge resolves any conflict.

## Notes

- 2026-12-14 — `sync-main.sh`: the branch already contains `origin/main`; nothing merged, no `also changed on` lines.
- 2026-12-14 — the plan file `docs/plans/2026-12-14-fix-doctor-bugs-417.md` is committed (`be4a8c3`) and named by `plan.md`'s `## Outcome`; its dossier checks pass.
- 2026-12-14 — lease `skill:doctor` is held by #417 (taken at plan). No shared environment is configured, so there is no environment lease.
- 2026-12-14 — no agy cue in this invocation.

## Outcome

2026-12-14 — round 1.

**Built** (16 code and docs commits after the dossier commits, through `0877eb5`; every task had a task review, and the branch had one whole-branch review and one fix wave):

1. `superpowers` reads `$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json` (default `~/.claude`).
2. `doctor.sh --help` / `-h`.
3. `suites` skips leading `KEY=VAL` words (`exec_word`).
4. `agy` fails for an invalid `review.agy.*` setting, with `review.sh settings`'s diagnostic.
5. `unverified` status: ⚠️ in the table, `ok` in plain text, never a non-zero exit.
6. `git-identity` row (always printed; 21 always-printed rows).
7. `host-service` row (conditional; bounded 40 s).
8. Parallel fetch phase; row order unchanged; an EXIT trap that kills unconsumed reads; serial fallback on bash older than 4 (`CODEO_DOCTOR_SERIAL_READS=1` forces it); `TMPDIR` fallback to `/tmp`.
9. `skills/doctor/SKILL.md` on `model: haiku`, closing block written out, no row counts.
10-11. Documentation: `docs/skills.md` (`## doctor`) and `docs/troubleshooting.md` (the *Checks from /codeo:doctor* group, 28 entries).
12. `changelog.d/417.md`, the stale header comment of `scripts/doctor.sh`.

**Documentation pages changed:** `docs/skills.md`, `docs/troubleshooting.md`. Tests: `tests/doctor.test.sh`, `tests/closing-block.test.sh`, `tests/readme.test.sh`.

**Build:** suite `shell`, `build: true` — exit 0. No tests were graded here (`/codeo:qc`'s job). The implementers ran the covering tests per task, and Task 12 ran `bash tests/run.sh` once: three files failed; two were caused by this branch and fixed (`close-skill`, `pipefail-safe`), and `wiki-fingerprint` failed a speed check under load, passes alone, and is untouched by the branch. The full suite has not been re-run since the fixes: `/codeo:qc` should.

**Deviations from the plan and rulings:**
- R1: `review.sh settings` stays inline in the fetch phase (local, fast).
- R2: Task 6 also updated the markdown row-count assertions.
- R3: overlaps with #405 (`docs/troubleshooting.md`, `tests/readme.test.sh`) proceed and coordinate (Q1-Q2). A note for #405 is still owed: Task 11 adds a `host-service.` entry.
- R4: the stale header comment in `scripts/doctor.sh` was corrected in Task 12 (comment only).
- R5: the skill's long `description:` was restored because `tests/close-skill.test.sh` pins `ruleset-*` and `plugin-allow` there; `model: haiku` and the body without counts stand (about 60 tokens more in the skill list).
- Task 5's implementer skipped its RED run; the reviewer judged the new tests discriminating.
- The whole-branch review's Important finding (the fetch phase ran before the `deps` bash-version row) was fixed in the single fix wave, with five smaller findings.

**Parked (not fixed, for `/codeo:qc` to see or `/codeo:issue` to file):** pre-existing bash 3.2 hazards in `scripts/doctor.sh` (`${x,,}` near the ruleset-tags row, `mapfile` near the ruleset-branches row) can still skip the `deps` row on stock bash 3.2 when `plugin.repo` is set; a handful of missing test assertions (markdown ⚠️ for several rows; the host-service 124/137 mapping and sandbox exclusion; a repeated-prefix `suites` case); the skill omits the handoff rule "names only a command that can run"; every CODEOWNERS path and ruleset id is always fetched (a few extra API calls).

## Log

- 2026-12-14 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 646k cached / 1k out · time: model 0m24s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m38s · on linux-x86_64
- 2026-12-14 — built: 12 tasks, build clean · cost: codeo 1.1.1 · 164m · sonnet-5-5 1.9M in + 41.9M cached / 241k out · time: model 163m06s · tools 0m22s · network 0m00s · engineer 0m00s · idle 0m00s · wall 163m28s · on linux-x86_64

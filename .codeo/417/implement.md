# Issue #417 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-14 |

## Where this stands

Round 2 done (send-back from `qc.md` round 1). The two blocking findings and the non-blocking ones are fixed and reviewed; the build command ran clean. Nothing is open. Next: `/codeo:qc`.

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

### Round 2

2026-12-15
(send-back from qc.md round 1)

Each finding was checked against the code first; all held, none was pushed back. One implementer fixed them (three commits, `5a40cb1`..`feedb87`) and a task review approved the range.

- **F1** — `doctor_serial_reads_give_the_same_output` and `doctor_falls_back_to_tmp_when_tmpdir_is_unusable` are in the final run list of `tests/doctor.test.sh`.
- **F2** — `CODEO_DOCTOR_SERIAL_READS` is allowlisted in `tests/env-allow.tsv` as a test seam (sorted, with a reason); `tests/env-docs.test.sh` passes.
- **F3** — the comment in `scripts/doctor.sh` now says the fetch phase needs no bash 4 and that other bash 4 constructs ahead of `deps` (`mapfile`, `${x,,}`) are not covered. Those constructs are not rewritten: they stay out of this plan's scope.
- **F4** — a pool whose every answered line is `serve: refused…` fails `host-service` with the first refusal; a mixed pool stays `ok`. A pool answering `docker unavailable` stays `ok` (the finding covered refusals only).
- **F5** — exit 3 with `home-launch: no host service configured` or `home-launch: ssh is not installed` as the first stderr line names that cause in the ⚠️ detail; any other exit 3 keeps the old text. The host-service entry of `docs/troubleshooting.md` and `docs/skills.md` say so.
- **F6** — usage reads `usage: doctor.sh [--markdown] [-h|--help]`.
- **F7** — the `CODEO_PLUGINS_FILE` baseline in the superpowers test is exported and asserted.
- **F8** — the `plugin-pin`/`plugin-allow` entries of `docs/troubleshooting.md` and the plugin-pin sentence of `docs/skills.md` say the table shows ⚠️.
- **F9** — `skills/doctor/SKILL.md` groups failing rows when more than four fail, keeping the steps within five.

**Documentation pages changed:** `docs/skills.md`, `docs/troubleshooting.md`. Tests: `tests/doctor.test.sh`, `tests/env-allow.tsv`.

**Build:** suite `shell`, `build: true` — exit 0. The implementer ran `doctor.test.sh`, `env-docs`, `readme`, `skills-doc`, `meta-skill`, `closing-block`, `close-skill`, `pipefail-safe`, `skills`, `skills-lint` and both shellcheck runs: all clean. `bash tests/run.sh` was not run (qc's job).

**Not done, on purpose:**
- `docs/configuration.md:32` (F8) says `cannot verify` without the ⚠️ mark: the page is outside this plan's footprint, so it is a plan gap to take up in a later plan round or its own issue.
- The pre-existing bash 3.2 constructs (`mapfile`, `${x,,}`) before the `deps` row (F3) need their own issue (`/codeo:issue`).
- Two review minors, not fixed: the `docs/skills.md` host-service sentence does not say a pool where every host refuses fails; the refusal pattern misses a host name that contains a colon.

### Round 3

2026-12-15
(send-back from close.md round 2)

The finding was checked against the code first and held: `scripts/doctor.sh`'s `git-identity` row reads `git config user.name` and `user.email` in the project clone, `tests/init.test.sh` exports an isolated `HOME`, and its scratch clone had no identity, so on a CI runner with none the row failed and the case `an_unattended_run_adopts_another_project` saw an eighth fail row. It passed in QC only because this machine supplies an identity from outside `HOME`. Reproduced red under `env -i PATH="$PATH" HOME=/nonexistent GIT_CONFIG_NOSYSTEM=1`.

- **Fix** — `0f2dfdf`: `new_clone` in `tests/init.test.sh` sets `user.name` and `user.email` in the scratch clone (+3 lines, test only). The seven-fail-rows assertion is unchanged. The same stripped-environment run is green.
- **Sibling tests** — the eight other tests that run `scripts/doctor.sh` (doctor, containers, example, issue-skill, meta-skill, devcontainer, rulesets, readme) were run under the same stripped environment and all pass; none changed.
- **Base** — step 2a merged one commit from `origin/main` (`639bd57`, the macOS CI job, #435) cleanly as `1da5182`.
- **Build** — `true`, exit 0.

## Log

- 2026-12-14 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 646k cached / 1k out · time: model 0m24s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m38s · on linux-x86_64
- 2026-12-14 — built: 12 tasks, build clean · cost: codeo 1.1.1 · 164m · sonnet-5-5 1.9M in + 41.9M cached / 241k out · time: model 163m06s · tools 0m22s · network 0m00s · engineer 0m00s · idle 0m00s · wall 163m28s · on linux-x86_64
- 2026-12-15 — built round 2 (qc round 1 fixes), build clean · cost: codeo 1.1.1 · 8m · sonnet-5-5 151k in + 4M cached / 26k out · time: model 7m17s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m29s · on linux-x86_64
- 2026-12-15 — built round 3 (close.md round 2: CI fix), build clean · cost: codeo 1.1.1 · 7m · sonnet-5-5 63k in + 2.4M cached / 8k out · time: model 7m06s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m13s · on linux-x86_64

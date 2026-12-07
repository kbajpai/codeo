# Issue #293 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

Tasks 1-7, 9 and 10 of the plan are committed (`b68f4a4` through `2ad9b0c`), each through its own review, and a whole-branch review plus one fix wave came back clean. The configured build (`true`) and `bash scripts/containers.sh --check` pass, and the whole suite (`bash tests/run.sh`) ends `all cases passed`.

Round 3, after `/codeo:qc` round 2 (a sync conflict with #292): the conflict on `templates/containers.manifest` is resolved and committed (the start script takes revision 5 over main's 4, the manifest is re-stamped, `containers.sh --check` exits 0, the `devcontainer` and `changelog` test patterns pass). Q2 (overlap with #312) and Q3 (overlap with #307) are answered "proceed and coordinate"; nothing is open. Ready for `/codeo:qc`.

## Questions

### Q1 — Task 8: the standalone `qc-verdict` workflow file is valid, so what is making it fail at startup, and what should this pull request do about it?

**Why it matters:** the first acceptance criterion (a PR that edits `scripts/qc-verdict.sh` cannot satisfy the required check through its own run) needs a working `.github/workflows/qc-verdict.yml`, and then the later removal of the head-run `qc-verdict` job from `ci.yml`. Task 8's plan says to find the startup failure with a probe branch and fix the file. The probe started: the same file, triggered by `push`, parses and runs, so there is no syntax or schema fault in it to fix. All 26 `pull_request_target` runs since #282 ended `startup_failure` with no reason in the API (the run page is https://github.com/kbajpai/codeo/actions/runs/47828310743). A `pull_request_target` run uses the base branch's copy, so a change made here cannot be tried before it merges. The probable causes are repository-side (Actions settings, a policy on `pull_request_target`, or the workflow's permissions), which no commit here changes. Nothing in `ci.yml` or `qc-verdict.yml` was touched.

**Options:**
- **A — merge without Task 8, state the gap (my pick).** This pull request ships everything else. You read the error at the top of that run page (or the Actions settings) and tell me the cause; the `edited` trigger and the event-SHA fetch then go in a follow-up issue together with the `ci.yml` job removal that `plan.md`'s Notes already promise. The first acceptance criterion is met by that follow-up, and `/codeo:close` says so in the pull request.
- **B — stay here until the cause is known.** You paste the error from the run page; I add the `edited` trigger and the event-SHA fetch to `qc-verdict.yml` with tests, and fix whatever the error names, in this pull request. Cost: the pull request waits on you.
- **C — add the `edited` trigger and the event-SHA fetch now, blind.** Not provable before merge (the base branch's copy runs), and a wrong guess changes nothing the run can show. Not recommended.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A. Merge without Task 8 and state the gap; the workflow fix and the `ci.yml` job removal go to a follow-up.

### Q2 — #312 changes files this branch also changes, and takes the `skill:doctor` lease this issue holds. How should the two proceed?

**Why it matters:** `overlap.sh 293` printed, for #312: `scripts/doctor.sh`, `skills/doctor/SKILL.md`, `.devcontainer/scripts/devcontainer-start.sh`, `templates/containers.manifest`, `tests/doctor.test.sh`, `tests/devcontainer.test.sh`, `docs/configuration.md`, `docs/skills.md`, `docs/setting-up.md`, `docs/container-templates.md` and `docs/troubleshooting.md`, and `exclusive:skill:doctor`. #312 is on `feat/312-add-agy-antigravity-cli-opt`, assigned to kbajpai, at step `init (working)`; its plan has not been written, so its footprint is only the intake's. This issue is at QC, so it will probably merge first. #312 would then rebase on this branch's `doctor.sh` rewrite (the shared ref matcher, new rows' wording) and the start script's revision 5. The merge from `origin/main` that this round did (conflict on `templates/containers.manifest` with #292, resolved by taking revision 5 for the start script and re-stamping) is recorded under Round 3 below once this question is answered.

**Options:** proceed and coordinate (my pick: this issue merges first; #312 plans on top of it and takes revision 6) · sequence after #312 · re-scope.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): proceed and coordinate.

### Q3 — #307 changes `tests/init.test.sh`, which this branch also changes. How should the two proceed?

**Why it matters:** `overlap.sh 293` printed `307 tests/init.test.sh`. #307 is on `fix/307-make-tests-init-test-sh`, assigned to kbajpai, at step `init (working)`; its footprint is `tests/init.test.sh`, `changelog.d/307.md` and its plan file. Its plan has not been written. This branch changed `tests/init.test.sh` for the `plugin.sha` that `scripts/codeo-init.sh` writes (the new `init: note:` line and one assertion). This issue is at QC, so it will probably merge first; #307 then rebases onto it, and the two edits are on different passages unless #307 rewrites the same cases.

**Options:** proceed and coordinate (my pick: different passages; the second to merge rebases and re-runs `bash tests/run.sh init`) · sequence after #307 · re-scope.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): proceed and coordinate.

## Notes

- 2026-12-07 — deferred minors from the reviews, none blocking: the other ruleset rows' jq calls print an ordinary result when jq fails (only `ruleset-claims` got an error path); `tools/rulesets.sh check` reads the first page of rulesets only, where doctor reads every page; doctor and `check` probe different sample refs, so an odd exclude such as `refs/tags/v0.*` can differ between them (the three shapes of the acceptance criterion agree); `docs/skills.md:320` lacks a comma after `ruleset-branches`' parenthesis; `changelog.d/293.md`'s `plugin-pin` bullet says "corrected" without saying what the message tells you to do; `docs/troubleshooting.md` still says "has no config yet" in the `plugins:` refusal entry.
- 2026-12-07 — live `bash tools/rulesets.sh check` still reports the default-branch rules and bypass actors differ and `issue branches` not found live: applying the ruleset files is the post-merge host step the issue puts out of scope.
- 2026-12-07 — template stamp: `.devcontainer/scripts/devcontainer-start.sh` moved from revision 3 to 4, so `changelog.d/293.md` says `Safe to bump mid-workflow: yes, with a step` (run `containers.sh --force`).

## Outcome

**Built:** plan tasks 1-7, 9 and 10, commits `b68f4a4`..`2ad9b0c` on top of the plan commit `199f5c7`; every task reviewed, Task 9 after one fix round, the whole branch reviewed with one fix wave (`2ad9b0c`) and re-reviewed clean.
- `lib/refmatch.jq` is the one ref matcher; `scripts/doctor.sh` and `tools/rulesets.sh check` both use it (exclude, wildcard include, `refs/tags/*`, `exempt` bypass, every page of rulesets, CODEOWNERS owner).
- The `ruleset` row: `qc-verdict` must come from GitHub Actions (15368), any other required check from any pinned app. `ruleset-tags` is judged only where `plugin.repo` names this repository. `ruleset-claims` fails when it cannot evaluate.
- `plugin-allow` reads the default branch's config with the `origin/HEAD` fallback (no fetch) and treats an empty `plugin.sha` as unset; `codeo-init.sh` writes `plugin.sha`; the `tools` check shows a bad entry as quoted JSON and reads a newline entry as one; the `plugin-pin` behind message names `plugin.sha`.
- Pages: `docs/troubleshooting.md`, `configuration.md`, `setting-up.md`, `skills.md`, `updating.md`, `container-templates.md`, `skills/doctor/SKILL.md`; `changelog.d/293.md` (`Safe to bump mid-workflow: yes, with a step`; `devcontainer-start.sh` stamp 3 to 4).

**Not built (Q1, option A):** Task 8, the `qc-verdict.yml` `edited` trigger and event-SHA fetch. The workflow file is valid; its `startup_failure` on `pull_request_target` is repository-side and cannot be tried before merge. `.github/workflows/` is unchanged. The first acceptance criterion (a PR editing `scripts/qc-verdict.sh` cannot satisfy the required check through its own run) is therefore met only by the follow-up (workflow fix, then removing the head-run `qc-verdict` job from `ci.yml`), which has no issue number yet; file it with `/codeo:issue` in the home checkout. `/codeo:qc` and `/codeo:close` should name the gap in the pull request.

**Proof:** build (`true`) passes; `bash scripts/containers.sh --check` exits 0; `bash tests/run.sh` ends `all cases passed`. No environment, so no deploy.

**Rulings:** Tasks 9 and 10 do not depend on Task 8; carried on with them (cost if wrong: none).

**Deviations from the plan:** Task 8 not built (above); Task 9 and 10 also edited `docs/updating.md`, `docs/skills.md` and `docs/setting-up.md` sample output, which were false against the code.

### Round 2 — 2026-12-07
(send-back from qc.md round 1)

Step 2a: `sync-main.sh` found the branch already containing `origin/main`; `overlap.sh 293` printed nothing new (Q1 and Q2 of `qc.md` are answered).

**Built** (commits `cd53609`, `9259b52`, `a6580ad`, `ee669f4`), one fix per blocking finding of QC round 1, each test first where code changed, then reviewed with no open finding:
- F2: `tests/rulesets.test.sh` runs `doctor.sh` and `tools/rulesets.sh check` on one fixture (exclude, wildcard include, `refs/tags/*`), agreeing-ok and agreeing-fail. The probes stay as they were; the `ruleset-branches` entry says why doctor and `check` can differ on a one-segment wildcard include.
- F3: the `ruleset-bypass` ok line, the sample in `docs/setting-up.md` and the `ci.requiredChecks` row say `always` or `exempt`.
- F4: the pages say doctor recognises only `~ALL`, `~DEFAULT_BRANCH`, `*`, `**` and `?`, and does not match a ruleset written with `[...]` or `**/`. The matcher is unchanged.
- F5: doctor runs `git ls-remote --symref` without `timeout` where it is missing, with a test on a PATH without it.
- F6: `tools/rulesets.sh` lists rulesets with `--paginate`, so `check` and `apply` see every page; test on a second page.
- F7: `ruleset-tags` is judged by `plugin.repo` before the rulesets are read: `ok … not checked` for an unset or another-repository pin even when `gh` is missing or the rulesets are unreadable; it fails with the cause only for this repository's own pin. An existing consumer-project test that expected the failure was changed to expect the `ok` row.
- F8: `docs/setting-up.md` names the `plugin.sha` note, when it prints and where.
- F11: `docs/skills.md` names the four rows that use the matcher and has the comma.
- `changelog.d/293.md` has bullets for the bypass text, the `timeout` fallback and the pagination, and its `plugin-pin` bullet says what the message tells you to do.

**Pages changed:** `docs/troubleshooting.md`, `docs/configuration.md`, `docs/setting-up.md`, `docs/skills.md`, `changelog.d/293.md`.

**Build:** the `shell` suite has no `build`; nothing to run. `bash tests/run.sh` ends `all cases passed`; `bash scripts/containers.sh --check` exits 0 (`.devcontainer/scripts/devcontainer-start.sh` unchanged, stamp stays at 4). No environment, so no deploy.

**Not changed (QC's non-blocking findings):** F1 (Task 8 and the `ci.yml` job: the follow-up, still to be filed with `/codeo:issue` in the home checkout), F9 (`docs/skills.md` and `docs/updating.md` outside the plan's footprint), F10 (`ruleset-claims` probes one `codeo-live` shape) and F12 (CODEOWNERS owner compare is case-sensitive).

**Deviations from the plan:** none beyond Round 1's Task 8. `tests/doctor.test.sh` now runs about 85 seconds by itself.

### Round 3 — 2026-12-07
(send-back from qc.md round 2)

Step 2a: `sync-main.sh` conflicted on `templates/containers.manifest` (#292, via #313, shipped revision 4 of `.devcontainer/scripts/devcontainer-start.sh`; this branch's one-line `tools` change to the same script had also taken 4). Resolved in the merge commit: the script takes revision 5 and keeps both changes (main's content plus this branch's `tools` filter); the manifest is main's with the start script's row re-stamped by `bash scripts/containers.sh --stamp`. Files `origin/main` also changed that this branch's work was re-checked against: `docs/setting-up.md` and `templates/containers.manifest` (no overlapping passages; the sample blocks this branch edits are unaffected). A later `sync-main.sh` found the branch already containing `origin/main`.

Overlaps raised and answered "proceed and coordinate": Q2 (#312, which claims `skill:doctor` and plans on top of this branch; takes revision 6 of the start script) and Q3 (#307, `tests/init.test.sh`, different passages).

**Built:** no code change beyond the conflict resolution; `changelog.d/293.md` now says the `devcontainer-start.sh` template revision moved from 3 to 5.

**Build:** the `shell` suite has no `build`; nothing to run. `bash scripts/containers.sh --check` exits 0, and `bash tests/run.sh devcontainer` and `changelog` end `all cases passed`. No environment, so no deploy.

**Deviations from the plan:** none.

### Round 4 — 2026-12-07
(send-back from close.md round 2)

CI `tests` failed on #316 (`init.test.sh`, `an_unattended_run_adopts_another_project`): the case expected exactly 8 `fail` rows from doctor and CI printed 7. Checked against the code: the finding holds. `ruleset-tags` is `ok … not checked` where `plugin.repo` is another repository (this branch's Q3 decision), so the sixth ruleset row no longer fails; on a dev container a host-dependent `fail image` row had made it 8 locally.

Step 2a: `sync-main.sh` merged `origin/main` (1 commit, #307 / #315). Also changed on main: `tests/init.test.sh`. Re-checked against this branch's work: #307 removed the `image` row from the count's dependence on the host, and the merge left the 8 assertion in place, which still fails with doctor's 7 rows (`bash tests/run.sh init` failed before the fix).

**Built:** `tests/init.test.sh` (`a6e9d14`): the case now compares the set of failing row names to exactly `plugin-pin`, `plugin-allow` and the five ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`), and asserts `ok ruleset-tags: not checked` and `ok ruleset-claims`. It no longer counts a total, so a host-dependent row cannot move it.

**Build:** the `shell` suite has no `build`; nothing to run. `bash tests/run.sh init` and `bash tests/run.sh pipefail-safe` end `all cases passed`; `bash scripts/containers.sh --check` exits 0. No environment, so no deploy.

**Deviations from the plan:** none; the test file is in the plan's footprint.

## Log

- 2026-12-07 — Tasks 1-7, 9, 10 implemented and reviewed, Task 8 blocked, Q1 raised · cost: codeo 1.1.0 · 156m · sonnet-5-5 1.7M in + 38.8M cached / 200k out
- 2026-12-07 — Q1 answered (option A); implemented and handed off to /codeo:qc · cost: codeo 1.1.0 · 171m · sonnet-5-5 1.8M in + 39.4M cached / 206k out
- 2026-12-07 — round 2: sent back by qc round 1, F2-F8 and F11 fixed and reviewed · cost: codeo 1.1.0 · 31m · sonnet-5-5 188k in + 6M cached / 38k out
- 2026-12-07 — round 3: merged origin/main (conflict resolved), Q2 raised (overlap with #312) · cost: codeo 1.1.0 · 3m · sonnet-5-5 38k in + 1.5M cached / 4k out
- 2026-12-07 — round 3: Q2 answered, Q3 raised (overlap with #307) · cost: codeo 1.1.0 · 7m · sonnet-5-5 40k in + 2.6M cached / 6k out
- 2026-12-07 — round 3: sent back by qc round 2, conflict resolved, Q2-Q3 answered, handed off · cost: codeo 1.1.0 · 2m · sonnet-5-5 1k in + 798k cached / 2k out
- 2026-12-07 — round 4: sent back by close.md round 2 (CI `tests` failed), merged main, init test fixed and reviewed, handed off · cost: codeo 1.1.0 · 2m · sonnet-5-5 186k in + 3.3M cached / 5k out

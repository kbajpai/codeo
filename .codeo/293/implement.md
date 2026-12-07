# Issue #293 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

Tasks 1-7, 9 and 10 of the plan are committed (`b68f4a4` through `2ad9b0c`), each through its own review, and a whole-branch review plus one fix wave came back clean. The configured build (`true`) and `bash scripts/containers.sh --check` pass, and the whole suite (`bash tests/run.sh`) ends `all cases passed`.

Task 8 (the `qc-verdict.yml` fix) is deliberately left out (Q1, option A). Ready for `/codeo:qc`.

## Questions

### Q1 — Task 8: the standalone `qc-verdict` workflow file is valid, so what is making it fail at startup, and what should this pull request do about it?

**Why it matters:** the first acceptance criterion (a PR that edits `scripts/qc-verdict.sh` cannot satisfy the required check through its own run) needs a working `.github/workflows/qc-verdict.yml`, and then the later removal of the head-run `qc-verdict` job from `ci.yml`. Task 8's plan says to find the startup failure with a probe branch and fix the file. The probe started: the same file, triggered by `push`, parses and runs, so there is no syntax or schema fault in it to fix. All 26 `pull_request_target` runs since #282 ended `startup_failure` with no reason in the API (the run page is https://github.com/kbajpai/codeo/actions/runs/47828310743). A `pull_request_target` run uses the base branch's copy, so a change made here cannot be tried before it merges. The probable causes are repository-side (Actions settings, a policy on `pull_request_target`, or the workflow's permissions), which no commit here changes. Nothing in `ci.yml` or `qc-verdict.yml` was touched.

**Options:**
- **A — merge without Task 8, state the gap (my pick).** This pull request ships everything else. You read the error at the top of that run page (or the Actions settings) and tell me the cause; the `edited` trigger and the event-SHA fetch then go in a follow-up issue together with the `ci.yml` job removal that `plan.md`'s Notes already promise. The first acceptance criterion is met by that follow-up, and `/codeo:close` says so in the pull request.
- **B — stay here until the cause is known.** You paste the error from the run page; I add the `edited` trigger and the event-SHA fetch to `qc-verdict.yml` with tests, and fix whatever the error names, in this pull request. Cost: the pull request waits on you.
- **C — add the `edited` trigger and the event-SHA fetch now, blind.** Not provable before merge (the base branch's copy runs), and a wrong guess changes nothing the run can show. Not recommended.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A. Merge without Task 8 and state the gap; the workflow fix and the `ci.yml` job removal go to a follow-up.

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

## Log

- 2026-12-07 — Tasks 1-7, 9, 10 implemented and reviewed, Task 8 blocked, Q1 raised · cost: codeo 1.1.0 · 156m · sonnet-5-5 1.7M in + 38.8M cached / 200k out
- 2026-12-07 — Q1 answered (option A); implemented and handed off to /codeo:qc · cost: codeo 1.1.0 · 171m · sonnet-5-5 1.8M in + 39.4M cached / 206k out

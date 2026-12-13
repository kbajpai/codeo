# Issue #364 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 |
| Branch | `fix/364-fix-github-workflows-qc-verdict` |
| Updated | 2026-12-13 |

## Where this stands

Finished. Tasks 1-6 are built, committed and pushed, Q1-Q3 are answered and nothing is open. Next: `/codeo:qc`. The live proof that `qc-verdict.yml` starts is the pull request's own run (Notes).

## Questions

### Q1 — #377 changes files this branch also changes. How should the two proceed?

**Why it matters:** `overlap.sh 364` printed, for #377, `docs/release-checklist.md` and `docs/troubleshooting.md` (and the same two as `glob:` entries). #377 is on `feat/377-reduce-token-consumption-accumulated-codeo`, assigned to kbajpai, at step `plan (working)`; its plan is written (`docs/plans/2026-12-13-reduce-token-consumption-377.md`) and it waits for `/codeo:implement`. Its footprint holds many files of its own and the lease `exclusive:skill:triage`, which this branch does not need. Its `sequenced:` line already says `beside #364 — docs/release-checklist.md, docs/troubleshooting.md (Q6)`. This branch adds one bullet to step 4's list in `docs/release-checklist.md` and one entry at the end of the "During a workflow" block of `docs/troubleshooting.md` (with its entry count); whichever merges second rebases and re-reads both pages.

**Options:** proceed and coordinate (my pick: both sides already chose it; different passages) · sequence after #377 · re-scope.

**Answer:**
Proceed and coordinate (the engineer, in the session on 2026-12-13: "go with your picks").

### Q2 — #382 changes files this branch also changes. How should the two proceed?

**Why it matters:** `overlap.sh 364` printed, for #382, `docs/setting-up.md` and `docs/troubleshooting.md` (and the same two as `glob:` entries). #382 is on `feat/382-enforce-single-controller-worker-only`, assigned to kbajpai, at step `plan (working)`; its plan is written (`docs/plans/2026-12-13-host-pool-roles-382.md`) and it waits for `/codeo:implement`. Its `sequenced:` line already says `beside #364 — docs/setting-up.md (Q5); beside #364 — docs/troubleshooting.md (Q6)`. This branch changes one sentence in the ruleset paragraph of `docs/setting-up.md` and adds one entry to `docs/troubleshooting.md`; the second to merge rebases.

**Options:** proceed and coordinate (my pick: both sides already chose it; different passages) · sequence after #382 · re-scope.

**Answer:**
Proceed and coordinate (the engineer, in the session on 2026-12-13: "go with your picks").

### Q3 — The same two overlaps also print as `glob:` entries. Do Q1 and Q2's answers cover them?

**Why it matters:** `overlap.sh 364` still prints four `glob:` lines, because a pair counts as raised only when a question names `#M` and the printed token itself, and Q1 and Q2 named the paths but not these tokens: for #377 `glob:docs/release-checklist.md` and `glob:docs/troubleshooting.md`; for #382 `glob:docs/setting-up.md` and `glob:docs/troubleshooting.md`. They describe the same files as Q1 and Q2 (a footprint glob of theirs against this branch's changed paths), so nothing new is at stake: the branches are #377 (`feat/377-reduce-token-consumption-accumulated-codeo`, assigned to kbajpai, step `plan (working)`) and #382 (`feat/382-enforce-single-controller-worker-only`, assigned to kbajpai, step `plan (working)`).

**Options:** proceed and coordinate with #377 and #382 on these four (my pick: the same as Q1 and Q2) · sequence after #377 or #382 · re-scope.

**Answer:**
Proceed and coordinate with #377 and #382 on these four (the engineer, in the session on 2026-12-13: "go with your picks").

## Notes

- 2026-12-13 — Task 2 ruling: the plan's re-run of failed run 49049645101 is impossible (GitHub: "This workflow run cannot be retried"; no pull request is open to fire a new `pull_request_target` run). The proof that the workflow now starts moves to the pull request `/codeo:close` opens: its `qc-verdict` check now comes only from the base branch's copy, so `/codeo:qc` and `/codeo:close` must read `gh run list --workflow qc-verdict.yml --event pull_request_target --branch fix/364-fix-github-workflows-qc-verdict -L 1 --json conclusion`. A `startup_failure` there means the policy is not in force; revert `2f75b95` (the `ci.yml` removal) to unblock the pull request.
- 2026-12-13 — Task 1/2 deviation: the first `POST` of the policy was refused (422, `/conditions`); GitHub's schema requires `conditions.workflow_path.exclude` (an empty array is accepted). The file and its test were fixed test first (`066c30c`) and the retry created the policy.
- 2026-12-13 — `shellcheck tests/rulesets.test.sh` was not silent before this issue (SC1010 warnings, SC2012, SC2016, SC1091). This branch adds one info-level SC2016 in the new `grep` patterns, the same form as lines already in the file.
- 2026-12-13 — Probe: `.github/workflows/qc-verdict-probe.yml` (a `push` workflow on this branch) fetched the head SHA of #394, a commit reachable only through its pull ref, with the token header; run 49055617152 ended `success`. The probe is deleted (`7e0385d`).
- 2026-12-13 — No whole-branch subagent review here: `/codeo:qc` reviews independently.

## Outcome

**Built** (plan `docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md`, commits `0a855a8` to `b417273` on top of the plan commit `c16e4b5`; each task reviewed by the controller from its diff, no whole-branch subagent review: `/codeo:qc` reviews independently):
- Task 1: `.github/actions-policies/qc-verdict.json` and the case `actions_policy_file_allows_only_pull_request_target_for_the_qc_workflow` in `tests/rulesets.test.sh`, test first (`0a855a8`).
- Task 2: the policy created on the repository after the engineer's yes (id 31039, active, scoped to `.github/workflows/qc-verdict.yml`, allows only `pull_request_target`). The first request was refused with a 422 because the API requires `conditions.workflow_path.exclude`; the file and its test were fixed first (`066c30c`) and the retry succeeded.
- Task 3: `qc-verdict.yml` triggers on `opened, synchronize, reopened, edited` and fetches `$HEAD_SHA` (the event's `pull_request.head.sha`), no `refs/pull` or `PR_NUMBER`; two cases changed first (`36daf81`). A throwaway `push` probe fetched #394's head by SHA, a commit reachable only through its pull ref, and ended `success` (run 49055617152); the probe is deleted (`7e0385d`).
- Task 4: the head-run `qc-verdict` job is removed from `ci.yml`; the case `ci_workflow_has_no_head_run_qc_verdict_job` first (`2f75b95`).
- Task 5: documentation and `changelog.d/364.md` (`b417273`).
- Task 6: whole suite.

**Documentation pages changed:** `docs/handoff.md` (the base-branch `qc-verdict` bullet and a Mermaid flow), `docs/troubleshooting.md` (a `startup_failure` entry, entry count 40 to 41), `docs/release-checklist.md` (the policy and its command), `docs/setting-up.md` (one sentence), `changelog.d/364.md`.

**Build:** the `shell` suite's `build` is `true` and exits 0. `bash scripts/containers.sh --check` exits 0 and `bash tests/run.sh` ends `all cases passed`. No shared environment is configured, so no lease and no deploy.

**Deviations from the plan:**
- The 422 and its fix (Task 1 file and test changed after Task 2's first request).
- Task 2 step 2, the re-run of failed run 49049645101, could not be done (GitHub: "cannot be retried"; no pull request is open to fire a new `pull_request_target` run). Ruling: the proof that the policy is in force moves to the pull request `/codeo:close` opens. Its `qc-verdict` check now comes only from the base branch's copy, so `/codeo:qc` and `/codeo:close` read `gh run list --workflow qc-verdict.yml --event pull_request_target --branch fix/364-fix-github-workflows-qc-verdict -L 1 --json conclusion`. A `startup_failure` there means the policy is not in force: revert `2f75b95` to unblock the pull request. Cost if wrong: the pull request has no `qc-verdict` check until reverted.
- `shellcheck tests/rulesets.test.sh` was not silent before this issue; this branch adds one info-level SC2016 in the new `grep` patterns (the form lines already in the file use).
- The `/codeo:doctor` row for the policy is not built: it is a follow-up still to be filed with `/codeo:issue` in the home checkout (`plan.md`'s Notes).

**Overlaps:** with #377 (`docs/release-checklist.md`, `docs/troubleshooting.md`, and as globs), #382 (`docs/setting-up.md`, `docs/troubleshooting.md`, and as globs) and #372 (`docs/troubleshooting.md`), all answered "proceed and coordinate" (Q1-Q3 here, Q4 of `plan.md`); the second of each pair to merge rebases and re-reads the page.

## Log

- 2026-12-13 — Q1-Q2 raised (overlap with #377 and #382) after tasks 1-6 · cost: codeo 1.1.1 · 47m · sonnet-5-5 294k in + 9.8M cached / 36k out · time: model 34m55s · tools 12m14s · network 0m00s · engineer 0m18s · idle 0m00s · wall 47m27s · on linux-x86_64
- 2026-12-13 — Q1-Q2 answered; Q3 raised (glob tokens of the same overlaps) · cost: codeo 1.1.1 · 53m · sonnet-5-5 299k in + 10.8M cached / 41k out · time: model 35m26s · tools 12m24s · network 0m00s · engineer 4m49s · idle 0m00s · wall 52m39s · on linux-x86_64
- 2026-12-13 — Q3 answered; implemented: tasks 1-6, build ok · cost: codeo 1.1.1 · 54m · sonnet-5-5 302k in + 11.6M cached / 45k out · time: model 35m48s · tools 12m34s · network 0m00s · engineer 5m28s · idle 0m00s · wall 53m50s · on linux-x86_64

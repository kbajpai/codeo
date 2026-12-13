# Issue #364 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 |
| Branch | `fix/364-fix-github-workflows-qc-verdict` |
| Updated | 2026-12-13 |

## Where this stands

Tasks 1-6 of `docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md` are built and pushed; the tests and `containers.sh --check` pass. Q1 and Q2 (overlaps with #377 and #382) are answered. Q3 is open: the same overlaps printed as `glob:` tokens, which `overlap.sh` counts as separate until a question names them. Nothing else is open.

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

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1-Q2 raised (overlap with #377 and #382) after tasks 1-6 · cost: codeo 1.1.1 · 47m · sonnet-5-5 294k in + 9.8M cached / 36k out · time: model 34m55s · tools 12m14s · network 0m00s · engineer 0m18s · idle 0m00s · wall 47m27s · on linux-x86_64
- 2026-12-13 — Q1-Q2 answered; Q3 raised (glob tokens of the same overlaps) · cost: codeo 1.1.1 · 53m · sonnet-5-5 299k in + 10.8M cached / 41k out · time: model 35m26s · tools 12m24s · network 0m00s · engineer 4m49s · idle 0m00s · wall 52m39s · on linux-x86_64

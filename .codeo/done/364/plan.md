# Issue #364 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 |
| Branch | `fix/364-fix-github-workflows-qc-verdict` |
| Updated | 2026-12-13 |

## Where this stands

Finished. Q1-Q4 are answered, the plan is approved and written at `docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md`, unstaged, and the footprint check prints nothing. Open for the engineer: the follow-up issue for a `/codeo:doctor` row is to be filed with `/codeo:issue` in the home checkout (see Notes). Next: commit the plan, then `/codeo:implement`.

## Questions

### Q1 — Who creates the Actions policy that allows `pull_request_target`, and is it kept in the repository?

**Why it matters:** the policy is the fix for the first acceptance criterion, and it is a security setting of the repository, not a file. It decides the plan's first task: a browser step for you, a command, or a checked-in file with a tool. It has to exist before any task can show the workflow green. I plan to scope it to `.github/workflows/qc-verdict.yml` only, so every other workflow stays under GitHub's default block.

Two things the GitHub pages do not say, which the first attempt will show: whether a repository under a personal account can create a policy through the API (the pages say "enterprise, organization, and repository levels" and nothing about personal accounts), and whether the policy's allowed-events list must name only `pull_request_target` or every event the targeted workflow uses. If the API refuses, the Settings page is the fallback in every option.

**Options:**
- *A — a checked-in request body plus one command* (recommended): the plan adds `.github/actions-policies/qc-verdict.json` (name, `enforcement: active`, `workflow_path` including only `qc-verdict.yml`, a `restrict_action_events` rule allowing `pull_request_target`) and a test that it is valid and scoped to that one file. The policy is created with one command, `gh api --method POST repos/kbajpai/codeo/actions/policies --input .github/actions-policies/qc-verdict.json`. Say who runs it: you on your host, or `/codeo:implement` in this container after it shows you the body and you say yes. The setup page documents the command for a new clone or fork.
- *B — you create it in the browser:* Settings → Actions → Policies, a policy that restricts events for `qc-verdict.yml` and allows `pull_request_target`. Nothing is checked in; the docs describe the setting in words. The plan's first task is yours and has no command.
- *C — a full tool like `tools/rulesets.sh`:* `check` and `apply` for the policy files, with tests, as #310 did for rulesets. About three more tasks, for one policy.

**Answer:**
Option A, the checked-in request body plus one command, created by `/codeo:implement` after it shows the body and you say yes (the engineer, in the session on 2026-12-13: "go with your picks").

### Q2 — One pull request for the whole cutover, or two merges?

**Why it matters:** a `pull_request_target` run uses `main`'s copy of the workflow, so this branch's edits to `qc-verdict.yml` (the event-SHA fetch and the `edited` trigger) first run under that event only after they merge. `main-checks` has no bypass actor. If the merged copy were broken and the `ci.yml` job were already gone, no pull request could pass `qc-verdict`, the fixing one included, until you disabled the ruleset by hand.

What one pull request can still prove before merge: once the policy exists, `main`'s current copy runs on this pull request and reports `qc-verdict` from the base branch, which is the live proof the second criterion asks for. The new steps themselves are proven by a temporary probe workflow on this branch that runs the same steps on `pull_request` under another job name, and is deleted before merge. What stays unproven is only that the edited file starts under `pull_request_target`.

**Options:**
- *One pull request* (recommended): tasks in order: policy, show `main`'s copy green on this pull request, edit `qc-verdict.yml` with the probe, remove the `ci.yml` job, docs. All five acceptance criteria close with #364. The remaining risk is the one above; the plan's Global Constraints name the recovery (set `main-checks` to disabled, merge the fix, enable it again).
- *Two merges:* this pull request fixes the policy and `qc-verdict.yml` and updates the docs, and keeps the `ci.yml` job. A second issue, filed through `/codeo:issue`, removes the job after a later pull request shows the merged copy green. Safer, but #364's fourth criterion is then met by the second issue, as happened with #293, and the gap stays open until it merges.

**Answer:**
One pull request (the engineer, in the session on 2026-12-13: "go with your picks").

### Q3 — Should `/codeo:doctor` learn to check this policy, as its own issue?

**Why it matters:** every public repository that runs `qc-verdict` from the base branch hits the same block, and nothing in codeo reports it: the run ends `startup_failure` with the reason only on the run's web page. A doctor row (`pull_request_target` allowed for the workflow that reports `qc-verdict`, on a public repository) would catch it. It is new behaviour in `scripts/doctor.sh` with its own tests and would hold the `skill:doctor` lease, so it does not belong in this fix. In this plan I only document the cause: `docs/handoff.md`, `docs/setting-up.md` and an entry in `docs/troubleshooting.md`.

**Options:**
- *File it* (recommended): I call `/codeo:issue` for the doctor row and record the number here; this plan stays as it is.
- *Do not file it:* the documentation is the whole answer.
- *Put it in this plan:* about three more tasks, and this workflow takes the `skill:doctor` lease.

**Answer:**
File it through `/codeo:issue` (the engineer, in the session on 2026-12-13: "go with your picks").

### Q4 — #372 also changes `docs/troubleshooting.md`, which this plan's Task 5 edits. How should the two proceed?

**Why it matters:** `overlap.sh 364` printed `372	glob:docs/troubleshooting.md`. #372 is on `fix/372-review-sh-tell-agy-staged`, assigned to kbajpai, at step `plan (working)`, and waits for `/codeo:implement`; its footprint lists `scripts/review.sh`, `docs/review-engine.md`, `docs/troubleshooting.md` and others, and none of this plan's other files. #372 edits the `agy did not run` entries; Task 5 adds one new entry to "During a workflow" (`startup_failure`), a different passage. The second to merge rebases and re-reads the page; a conflict is possible only if both insert at the same spot. No exclusive resource is involved.

**Options:** proceed and coordinate (my pick: different entries; the second to merge rebases and re-runs `bash tests/run.sh`) · sequence after #372 · re-scope (drop the troubleshooting entry from this plan).

**Answer:**
Proceed and coordinate (the engineer, in the session on 2026-12-13: "go with your picks").

## Notes

- 2026-12-13 — **Root cause.** The run page of a failed run (https://github.com/kbajpai/codeo/actions/runs/49049645101) carries one annotation: "GitHub restricts `pull_request_target` on public repositories by default. To allow the event trigger, configure an Actions policy." The repository is public and `GET repos/kbajpai/codeo/actions/policies` returns none, so GitHub's default policy applies. GitHub's page (https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target) says the default was enforced from 2026-12-02; `qc-verdict.yml` arrived with #282 right after, which is why it has never run on a pull request. The workflow file is valid, as #293's `push` probe showed. The API gives no reason for the failure, which is why #293 could not find it.
- 2026-12-13 — **Settled without a question.**
  - `qc-verdict.yml` fetches the event's SHA (`github.event.pull_request.head.sha`) in place of `refs/pull/<N>/head`, so the commit judged is the commit of the event, not whatever the ref points to by the time the step runs.
  - `edited` is added to the trigger types. The script judges the head against `origin/<base>`, and changing a pull request's base branch fires only `edited`. The job runs in full on every `edited` event, title and body edits included. I will not add an `if:` that skips it for those: a skipped job reports as passing and would replace a failing verdict on the same commit.
  - `tests/rulesets.test.sh`'s `qc_workflow_triggers_on_pull_request_target` pins the old trigger list; it changes first, with new assertions for the SHA fetch and for `ci.yml` having no `qc-verdict` job.
  - `scripts/qc-verdict.sh` is not changed (out of scope in the issue).
  - Pages that change: `docs/handoff.md` ("`qc-verdict` from the base branch", which still says the head-run job stays), `docs/setting-up.md` (the policy a public repository needs), `docs/troubleshooting.md` (a `startup_failure` entry), and `changelog.d/364.md`.
- 2026-12-13 — The lock's `host` is `container`, so any task you run on your own machine is marked `Runs on: the engineer's host`. The one command in Q1 option A has no quotes, variables or globs, so it needs no shell question.
- 2026-12-13 — `engineering:system-design` and `engineering:architecture` are not installed here; their structure is applied directly where it fits.

- 2026-12-13 — Follow-up to file: a `/codeo:doctor` row that checks a public repository's Actions policy allows `pull_request_target` for the workflow that reports `qc-verdict` (Q3's answer). `/codeo:issue` refused in this checkout (its role check wants the home checkout), so no issue exists yet: file it with `/codeo:issue` in the home checkout. It changes `scripts/doctor.sh`, `skills/doctor/SKILL.md`, `tests/doctor.test.sh` and docs, and takes the `skill:doctor` lease.
- 2026-12-13 — Approved by the engineer in the session; the plan is `docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md`, unstaged.


## Outcome

**Plan:** `docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md`, unstaged, approved by the engineer on 2026-12-13. Shape: an executable plan under `docs/plans` (six tasks, each with its proof of done); no separate reference doc, the reasoning is in the plan's Decisions.

**Root cause.** The `startup_failure` of every `pull_request_target` run of `qc-verdict.yml` is GitHub's default block of that event on public repositories, enforced from 2026-12-02. The run page's annotation says so; the API does not. The repository has no Actions policy (`GET repos/kbajpai/codeo/actions/policies` returns none), and the workflow file is valid.

**Decisions.**
- Fix it with an Actions policy scoped to `.github/workflows/qc-verdict.yml` that allows only `pull_request_target`, kept as `.github/actions-policies/qc-verdict.json` and created with one `gh api` command after the engineer says yes (Q1, option A). Rejected: a browser-only step; a `check`/`apply` tool.
- One pull request, staged inside it (Q2): policy, re-run of the failed #394 run, a throwaway `push` probe of the SHA fetch, then removal of the `ci.yml` job. The live proof is this pull request's own `qc-verdict` check coming only from `main`'s copy. Rejected: two merges.
- `qc-verdict.yml` fetches `github.event.pull_request.head.sha` and gains `edited`; no `if:` skips the job, since a skipped job reports as passing.
- #372 overlaps on `docs/troubleshooting.md`: proceed and coordinate (Q4).
- A `/codeo:doctor` row for the policy is a follow-up (Q3). `/codeo:issue` refused in this checkout (role check), so no issue exists yet: file it with `/codeo:issue` in the home checkout.

**Documentation the plan changes:** `docs/handoff.md` (the base-branch bullet and a Mermaid flow), `docs/troubleshooting.md` (a `startup_failure` entry), `docs/release-checklist.md`, `docs/setting-up.md`, `changelog.d/364.md`.

**Intake questions resolved here:** none. `init.md` had none open.

### Footprint

```
files:      .github/workflows/qc-verdict.yml, .github/workflows/ci.yml, .github/actions-policies/qc-verdict.json, tests/rulesets.test.sh, docs/handoff.md, docs/troubleshooting.md, docs/release-checklist.md, docs/setting-up.md, changelog.d/364.md, docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md
wiki:       none
exclusive:  none
sequenced:  beside #372 — docs/troubleshooting.md (Q4)
```

## Log

- 2026-12-13 — Q1-Q3 raised; `engineering:system-design` and `engineering:architecture` unavailable · cost: codeo 1.1.1 · 3m · fable-5-2 95k in + 1.3M cached / 15k out · sonnet-5-5 34k in + 33k cached / 4k out · time: model 3m00s · tools 0m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m16s · on linux-x86_64
- 2026-12-13 — plan approved and written; Q4 raised (overlap with #372) · cost: codeo 1.1.1 · 5m · sonnet-5-5 153k in + 2.1M cached / 28k out · time: model 3m23s · tools 0m17s · network 0m00s · engineer 1m41s · idle 0m00s · wall 5m21s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md; no issue filed (role check); engineering:* unavailable · cost: codeo 1.1.1 · 6m · sonnet-5-5 157k in + 2.8M cached / 32k out · time: model 3m45s · tools 0m29s · network 0m00s · engineer 2m11s · idle 0m00s · wall 6m25s · on linux-x86_64

# Issue #364 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/364 |
| Branch | `fix/364-fix-github-workflows-qc-verdict` |
| Updated | 2026-12-13 |

## Where this stands

Round 1. The plan is approved by the engineer and written at `docs/plans/2026-12-13-qc-verdict-pull-request-target-364.md`, unstaged. The footprint check printed one overlap, with #372 on `docs/troubleshooting.md`, now Q4. Nothing else is open, so `## Outcome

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

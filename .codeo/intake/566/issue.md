# Issue #566 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/566 |
| Branch | _none — intake only_ |
| Updated | 2026-12-23 |

## Where this stands

Filed as #566 after Q1 (a), Q2 (stop at code; apply post-merge), Q3 (priority: high). Round 1. Problem restated and confirmed against the code and the live rulesets; no duplicate
issue found (closest: #457, #535, #536, all closed and not covering commit statuses). The
engineer's request already defers the design choices (status context name, `pending` on queue,
`--no-merge` behaviour, status-API failure handling, doctor check, which ruleset file) to
`/codeo:plan`; those stay in the issue as plan decisions, not questions here.

**Restated problem.** Under `gate.mode: "local"`, nothing on GitHub's side stops a pull request
from being merged before, during, or after a failed `codeo gate` run. The `main-checks` ruleset
(GitHub Actions `tests` + `qc-verdict`) is disabled; the active `default branch` ruleset requires
a PR and one code-owner approval, but the Admin repository role bypasses it in `pull_request`
mode, so for the owner it is effectively "PR only". `codeo gate` only comments and toggles the
`ready-to-merge` label — it never posts a commit status — so GitHub's Merge button stays enabled.
The issue asks `scripts/gate.sh` to post a `codeo/gate` commit status through the run's
lifecycle, and a ruleset (with no bypass) that requires it on `main`.

**Verified:** rulesets live on `kbajpai/codeo` — `default branch` active (bypass: Admin role,
`pull_request` mode), `main-checks` disabled; `.codeo/config.json` has `gate.mode: "local"`;
`scripts/gate.sh` `merge_pr()` (≈line 1064) calls `gh pr merge --squash --delete-branch
--match-head-commit`; no `statuses` call anywhere in `scripts/gate.sh`, `tools/rulesets.sh`,
`scripts/doctor.sh`.

## Questions

### Q1 — What happens to people (or the repo) using `gate.mode: "github"` once `codeo/gate` is required?

**Why it matters:** `gate.mode` can be switched per user (#489) or repo-wide. If the new ruleset
requires `codeo/gate` with no bypass, anyone merging through the GitHub Actions path can never
merge, because nothing posts `codeo/gate` there. The issue needs to say which outcome is required.
**Options:** (a) in scope — the ruleset is only enabled while the repo default is `local`, and
switching back to `github` must document/disable it (doctor or docs say so) · (b) in scope —
the GitHub Actions workflow must also post `codeo/gate` so both modes satisfy it · (c) out of
scope — note it as a known limitation / follow-up.

**Answer:**

### Q2 — Should the issue require the ruleset to be *enabled* on `kbajpai/codeo`, or only checked in and supported by `tools/rulesets.sh`?

**Why it matters:** decides whether "done" includes the live change on GitHub (an outward
action, done by the owner after merge) or stops at the files and the tool. The first acceptance
criterion ("GitHub blocks merging when the ruleset is active") reads as conditional.
**Options:** enable it live as part of done · ship files/tool only; enabling is a manual
follow-up step · no preference.

**Answer:**

### Q3 — Priority: `high`?

**Why it matters:** `issue.priority` is on, so the issue carries one priority label.
Proposed `priority: high` — rubric: "a gap that affects normal use and has no acceptable
workaround" (any PR can be merged unvalidated by hand today). `medium` if you treat "just don't
click Merge" as an acceptable workaround.

**Answer:**

## Notes

- Engine cue: none typed; `CODEO_REVIEW_DEFAULT` unset → no agy review.

## Outcome

Filed as #566 with labels enhancement and priority: high; Q1 (a), Q2, Q3 answered as proposed.

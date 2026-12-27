# Issue #677 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/677 |
| Branch | `fix/677-gate-cannot-merge-solo-repository` |
| Updated | 2026-12-26 |

## Where this stands

Round 2 is planned and approved; nothing is open. Next is `/codeo:implement`, once the round 2 plan file is committed.

## Questions

### Q1 — Does `codeo release`'s own merge get the same guard, or is it left alone?

`issue.md` lists "release.sh merge path" among the five additions, but the filed Key Requirements
only say that `--no-merge` must still validate an unapproved pull request. `scripts/release.sh`
merges with REST `PUT /repos/{owner}/{repo}/pulls/<n>/merge` (`merge_release_pr`), which has no
`--admin` flag. `gh pr merge --admin` only skips a check gh makes on its own side, so GitHub most
likely applies the admin bypass to the REST call by itself. I could not confirm that without
merging a real pull request.

**Why it matters:** if the release merge is in scope, the solo check and the pre-bypass conditions
move into a shared file (`lib/gate-bypass.sh`) that both `scripts/gate.sh` and `scripts/release.sh`
call, `release.sh` refuses before step 5's 20-minute gate run when the conditions fail, its summary
records the bypass, and `tests/release-runner.test.sh` gains cases. If it is not, the logic stays
inside `scripts/gate.sh`, `release.sh` is untouched, and `docs/gate.md` only notes that a release
merge on a solo repository relies on GitHub applying the bypass, with no conditions checked.
**Options:** same guard in `release.sh`, in this pull request (my recommendation: otherwise the
release path bypasses the review rule with none of the conditions the gate enforces) · leave
`release.sh` alone and document it · file it as its own issue through `/codeo:issue`.

**Answer:**
Same guard in `scripts/release.sh`, in this pull request, via shared `lib/gate-bypass.sh`. Both GraphQL `MergePullRequestInput` and REST `PUT /repos/{owner}/{repo}/pulls/<n>/merge` take no `admin` parameter, so GitHub applies the bypass automatically on REST calls; leaving `release.sh` unguarded would bypass the review rule without checking any conditions. In `release.sh`, run the guard twice on merging runs (skipped on `--dry-run` and `--prepare-only`): before Step 5's gate run (early refusal) and again after interactive approval right before posting `codeo/gate` `success` and calling `merge_release_pr`. Record the bypass in the release summary.

Notes corrections to incorporate into the plan:
1. **Other required checks:** `gh pr view --json statusCheckRollup` does not include `isRequired`, and a required check that has never reported on the PR head is absent from `statusCheckRollup` entirely. Read all required check contexts for the base branch from `GET /repos/{owner}/{repo}/rules/branches/{base}` (excluding `codeo/gate`) and require every one to be present and `SUCCESS` on `$PR_HEAD` (paginated check-runs + commit statuses), plus fail on any paginated GraphQL `isRequired(pullRequestNumber: $pr)` entry (excluding `codeo/gate`) that is not `SUCCESS`.
2. **Live rulesets:** `GET /repos/{owner}/{repo}/rulesets` returns `current_user_can_bypass: null` and omits `rules`/`bypass_actors`. Resolve applicable ruleset IDs for `$gate_base_branch` via `GET /repos/{owner}/{repo}/rules/branches/{base}` and fetch each via `GET /repos/{owner}/{repo}/rulesets/{id}`: every active review ruleset on the base branch must have `current_user_can_bypass` in `("always", "pull_requests_only")`, at least one active ruleset on the base branch must require `codeo/gate`, and every such ruleset must have `bypass_actors == []` and `current_user_can_bypass == "never"`.
3. **`codeo gate queue` vs Check #1:** Do not run the bypass/early-refusal check inside `cmd_queue` (only in merging `run` and `queued_pr`/`next`), and ensure `gate_run_mode=$mode` is set before `pr_trust` in `run_pr`.
4. **Mid-run failure cleanup & `team` check:** At both Check #2 (post-`gate_reload_trusted_settings`, reading `team` and `requireApproval` from `$main_wt/.codeo/config.json`) and Check #3 (pre-`success`), post `codeo/gate` `error` naming the condition and clear `gate_status_sha` before exiting 2 (since `gate_cleanup` leaves `pending` on exit 2). Match `scripts/authz.sh` for `team` presence (`has("team") and .team != null`).

### Q2 — How does this fix's own pull request get merged, and is that the live proof of the first acceptance criterion?

The gatekeeper runs its installed codeo (1.12.0), not the pull request's, so the installed gate
cannot merge #677's own pull request while `main` requires a review: it would run every suite, post
`success`, fail the merge and exit 4. The tests in this plan use the `gh` stub, so they prove the
logic but not that GitHub accepts the bypass.

**Why it matters:** it decides whether the plan carries a last step for you to run on the host,
and what `/codeo:qc` can count as proof of "merges a passing pull request". With the first option
the plan ends with a host step that runs this branch's `scripts/gate.sh` against its own pull
request, and that merge is the live proof. With the second there is no host step, and the first
live proof is the next pull request after a release that contains this fix.
**Options:** run the gate from this branch's checkout on the host for this one pull request (my
recommendation: it changes no ruleset, which the issue puts out of scope, and proves the bypass on
GitHub; it needs a checkout of this branch on the host) · turn the review rule off, merge with the
installed gate, turn it back on · something else you have in mind.

**Answer:**
Run this branch's `scripts/gate.sh` from a temporary detached worktree of this branch on the host to merge #677's own PR (no ruleset toggle). Note the workflow timing: `/codeo:qc` grades against the stubbed tests (`tests/gate-solo.test.sh` and `tests/release-runner.test.sh`), and the host merge run happens at `/codeo:close` once QC passes and the PR is open, serving as the live GitHub proof of the first acceptance criterion.

### Q3 — Overlap with #665 on `glob:changelog.d/**`

#665 (`fix/665-close-codeo-docs-docs-branch`, assignee kbajpai, step plan) lists `changelog.d/**`
in its footprint, and this plan will too: `CONTRIBUTING.md` requires the changelog entry at
`changelog.d/677.md` and the footprint to name `changelog.d/**`. The two workflows write different
files (`changelog.d/665.md` and `changelog.d/677.md`).

**Why it matters:** *proceed and coordinate* records `beside #665` and the plan goes ahead;
*sequence after #665* makes this plan wait for #665 to merge; *re-scope* would drop the changelog
entry, which `CONTRIBUTING.md` does not allow.
**Options:** proceed and coordinate (my recommendation: one file per issue, so the branches cannot
conflict) · sequence after #665 · re-scope.

**Answer:**
Proceed and coordinate (`beside #665`). Each issue writes its own `changelog.d/<n>.md` file.

### Q4 — Overlap with #676 on `glob:changelog.d/**`

#676 (`fix/676-doctor-do-not-fail-ruleset`, assignee kbajpai, step plan) lists `changelog.d/**` in
its footprint, as this plan will. The files differ (`changelog.d/676.md` and `changelog.d/677.md`).
This plan stays out of #676's other files: it does not touch `scripts/doctor.sh` or
`docs/troubleshooting.md`.

**Why it matters:** as in Q3: *proceed and coordinate* records `beside #676` and the plan goes
ahead; *sequence after #676* makes this plan wait for #676 to merge; *re-scope* would drop the
changelog entry.
**Options:** proceed and coordinate (my recommendation, for the same reason as Q3) · sequence
after #676 · re-scope.

**Answer:**
Proceed and coordinate (`beside #676`). Disjoint `changelog.d/<n>.md` files and no overlap with #676's other files.

## Notes

Decisions I intend to make without asking; say so under any answer if one is wrong. Where Q1's corrections differ from a line below, Q1 wins.

- 2026-12-26 — Q1-Q4 were answered in the conversation; the answers above are the engineer's words, transcribed.

- **What counts as "the review rule blocks the merge":** the pull request's `reviewDecision` is
  `REVIEW_REQUIRED`. `APPROVED` or empty merges as today, without `--admin`. `CHANGES_REQUESTED`
  always refuses.
- **Where the conditions are read:** live from GitHub, never from the committed ruleset files, and
  anything unreadable counts as not holding. Solo: paginated `collaborators`, exactly one entry with
  `permissions.push == true` and `type == "User"`. Admin bypass present and `codeo/gate` not
  bypassable: each active ruleset's `current_user_can_bypass` and `bypass_actors`. Other required
  checks: the pull request's status roll-up, required entries only, `codeo/gate` itself left out.
  Unresolved threads: the pull request's review threads, paginated. Checked live on 2026-12-26:
  one push-capable user, the review ruleset reports `pull_requests_only`, `codeo-gate` reports
  `never` with no bypass actor.
- **When they are checked:** three times in a merging run: at the first trust check (the early
  refusal, exit 2, nothing written, so `next` skips it), after the trusted settings are reloaded
  from the base branch, and at the last re-check before `success` is posted. `--no-merge` and
  `--dry-run` skip all three.
- **A condition that stops holding mid-run:** exit 2, `codeo/gate` set to `error` with a
  description naming the condition, label kept, no comment. `success` is posted only after the last
  check passes.
- **One pull request**, with tests in a new `tests/gate-solo.test.sh` and the `gh` stub extended in
  `tests/fixtures/gate-lib.sh`.
- The existing refusals that can leave `pending` behind after the trusted reload (an approval lost
  mid-run under `gate.requireApproval`, say) are not changed here.

## Outcome

**Plan:** `docs/plans/2026-12-26-gate-solo-admin-bypass-677.md` (an executable plan under `docs/plans/`), approved 2026-12-26.

**Decided:**
- A guarded solo admin bypass in `lib/gate-bypass.sh`, shared by `scripts/gate.sh` and `scripts/release.sh` (Q1). Rejected: turning the review rule off; passing `--admin` unconditionally; leaving `release.sh` unguarded.
- The guard reads GitHub live and refuses on anything unreadable, with the four corrections of Q1.
- Beyond the answers, accepted with the plan: refuse when a bypassed ruleset holds other rule types; count classic branch protection's required checks and refuse a review requirement that comes only from it; drop the `codeo/gate` ruleset condition for a release in `github` mode; add the library to `CODEOWNERS` and `tools/rulesets.sh`.
- This fix's own pull request is merged at `/codeo:close` with this branch's `scripts/gate.sh` from a detached worktree on the host, the live proof of the first criterion; `/codeo:qc` grades against the stubbed tests (Q2).

**Documentation the plan changes:** `docs/gate.md`, `docs/configuration.md`, `changelog.d/677.md`. No wiki or man page.

**Intake questions:** none were open.

### Round 2

2026-12-26
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-12-26-gate-solo-admin-bypass-677-round-2.md` (an executable plan under `docs/plans/`), approved 2026-12-26.

**Decided** (approved with the draft):
- F1: classic protection's `checks[]` is read with `app_id`; a pinned check needs a check run of that app.
- F2: only a pull request rule that demands a review makes a review ruleset.
- F3: a bypassable ruleset that requires an up-to-date branch or disallows squash is refused. Rejected: comparing head with base; only listing limits.
- F4: documentation only; the `pending` left by an approval withdrawn under `requireApproval` predates this work.
- F7: the `github`-mode relaxation in release stays, tested (F6) and documented. F8: "only user with push access". F9: release reads the gate mode again after approval.

**Documentation the plan changes:** `docs/gate.md`.

### Footprint

```
files:      lib/gate-bypass.sh, scripts/gate.sh, scripts/release.sh, tests/gate-bypass.test.sh, tests/gate-solo.test.sh, tests/fixtures/gate-lib.sh, tests/release-runner.test.sh, tests/rulesets.test.sh, tools/rulesets.sh, .github/CODEOWNERS, docs/gate.md, docs/configuration.md, docs/plans/2026-12-26-gate-solo-admin-bypass-677.md, docs/plans/2026-12-26-gate-solo-admin-bypass-677-round-2.md, changelog.d/**
wiki:       none
exclusive:  none
sequenced:  beside #665 — glob:changelog.d/** (Q3); beside #676 — glob:changelog.d/** (Q4)
```

## Log

- 2026-12-26 — Q1-Q4 raised · cost: codeo 1.12.0 · 3m · fable-5-2 131k in + 1.6M cached / 16k out · time: model 2m44s · tools 0m07s · network 0m03s · engineer 0m00s · idle 0m00s · wall 2m54s · on linux-aarch64
- 2026-12-26 — planned: docs/plans/2026-12-26-gate-solo-admin-bypass-677.md · cost: codeo 1.12.0 · 28m · fable-5-2 137k in + 1.8M cached / 17k out · sonnet-5-6 184k in + 1.3M cached / 23k out · time: model 5m16s · tools 0m09s · network 0m12s · engineer 22m53s · idle 0m00s · wall 28m30s · on linux-aarch64
- 2026-12-26 — planned: docs/plans/2026-12-26-gate-solo-admin-bypass-677-round-2.md · cost: codeo 1.12.0 · 3m · fable-5-2 218k in + 896k cached / 13k out · sonnet-5-6 41k in + 436k cached / 3k out · time: model 2m24s · tools 0m03s · network 0m07s · engineer 0m12s · idle 0m00s · wall 2m46s · on linux-aarch64

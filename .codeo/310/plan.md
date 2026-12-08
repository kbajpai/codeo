# Issue #310 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/310 |
| Branch | `fix/310-apply-checked-rulesets-so-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Explored, nothing drafted. The four files under `.github/rulesets/` are consistent with the docs and the tests, so no file needs correcting: the work is one `bash tools/rulesets.sh apply` against the live repository, then the proofs. Blocked on Q1-Q4, which are about that live change and how it is proved, not about code.

## Questions

### Q1 — Apply all four files as they stand?

`bash tools/rulesets.sh check` today prints three lines: `default branch: … rules differ`, `… bypass_actors differ`, `issue branches: … not found live`. `apply` PUTs every file, so it makes these live changes:

1. `default branch: PR only, no force-push, no delete` (id 25344511): approving reviews 0 → 1, code-owner review off → on.
2. Same ruleset: RepositoryRole 5 (admin) bypass `always` → `pull_request`. A direct push to `main` by you stops working; every merge of yours becomes a recorded bypass of the review rule. I found no script, skill or release step that pushes to `main` directly after the first push.
3. `issue branches: no force-push, no delete`: created. `feat/**`, `fix/**`, `docs/**`, `chore/**`, `issue/**` refuse deletion and force-push for everyone but an admin, who bypasses always. It covers this branch and #291, #309 and #314's branches at once; you are admin, so nothing changes for them.
4. `main-checks` (id 26641826) and `release tags: owner only` (id 25344538): rewritten with the same meaning they have live.

**Why it matters:** all four as they stand is a one-command plan; holding one back means editing that file first (and the docs and tests that describe it), and `check` or doctor will keep failing for whatever is held back.
**Options:** apply all four as they stand (recommended) · hold something back, say what.

**Answer:**
Apply all four as they stand (the recommendation). — given in the conversation, 2026-12-08: "Go with your picks".

### Q2 — Who runs `apply`, and may it run before the pull request merges?

The `gh` login in this container reads bypass actors, so it is an admin token and `apply` works from here. `apply` has to run before the merge either way: the third acceptance criterion is about merging under the new rules.

**Why it matters:** run here, it is an ordinary plan task that `/codeo:implement` executes after your approval of the plan. Run by you, the task is marked `Runs on: the engineer's host`, `/codeo:implement` stops and waits for you at it, and I need to know your shell if the command cannot be written neutrally (it can: `bash tools/rulesets.sh apply`).
**Options:** `/codeo:implement` runs it in this container (recommended) · you run it yourself.

**Answer:**
/codeo:implement runs it in this container (the recommendation). — given in the conversation, 2026-12-08: "Go with your picks".

### Q3 — How is "a pull request to main still merges for the owner" proved?

`/codeo:qc` grades before the merge, so it cannot see this branch's own pull request merge.

**Why it matters:** decides whether the plan has a task that merges something into `main` ahead of QC.
**Options:**
- QC takes the API's word (the ruleset's `current_user_can_bypass` reads `pull_request`, and `main-checks` has no review requirement to bypass), and this branch's own merge at `/codeo:close` is the final proof (recommended; if the merge is refused, the rollback in the plan restores the old bypass).
- A throwaway pull request is opened and merged by you before QC. Certain, but leaves an empty-ish commit on `main`.
- One of #291, #309 or #314 merging first counts as the proof. Certain, but makes this issue wait on another.

**Answer:**
QC takes the API's word, and this branch's own merge at /codeo:close is the final proof; the plan carries the rollback (the recommendation). — given in the conversation, 2026-12-08: "Go with your picks".

### Q4 — Does the branch carry a changelog fragment?

Nothing in the shipped plugin changes: the branch holds the plan and the dossier only. Every recent issue has a `changelog.d/<N>.md`.

**Why it matters:** with a fragment the plan has one more task and the next release notes carry a line about this repository's own settings, which no user of the plugin sees; without one the diff is documentation only.
**Options:** no fragment (recommended) · a fragment, `Safe to bump mid-workflow: yes`, one line.

**Answer:**
No fragment (the recommendation). — given in the conversation, 2026-12-08: "Go with your picks".

## Notes

- 2026-12-08 — `main-checks.json` keeps `required_approving_review_count: 0` and no bypass actor. It is deliberate, not a wrong file: `tests/rulesets.test.sh:283-285` pins both, `docs/release-checklist.md` and `docs/handoff.md` describe them, and GitHub takes the strictest rule across rulesets, so `main` still requires 1 review from the default-branch ruleset (doctor's `ruleset-review` reads the maximum). Setting it to 1 would leave a review rule nobody can bypass, and with one collaborator no pull request could merge. This is the decision the issue asks to have recorded; say so under Q1 if you disagree.
- 2026-12-08 — Rollback is small and goes in the plan: PUT the default-branch ruleset back with count 0, code-owner off and bypass `always`, and delete the issue-branches ruleset by id.
- 2026-12-08 — No page under `docs/` moves: they already describe the intended state.
- 2026-12-08 — In flight: #291, #309 and #314 are all at `init` with no footprint and `changed: none`, so there is nothing to compare yet. None is known to touch rulesets.
## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-apply-checked-in-rulesets-310.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`; no reference doc, no diagram |
| Intake questions resolved | none |
| Documentation pages changed | none; the pages already describe the intended state |

**Decisions.** Apply all four checked-in files as they stand (Q1), run by `/codeo:implement` in this container (Q2). The criterion-3 proof is the API's `current_user_can_bypass` read before QC, with this branch's own merge at `/codeo:close` as the final proof and a written rollback (Q3). No changelog fragment (Q4). `main-checks.json` keeps 0 required reviews and no bypass on purpose: `tests/rulesets.test.sh` pins it and the default-branch ruleset supplies the 1 review.

**Rejected.** Editing any ruleset file; a throwaway pull request merged ahead of QC; waiting on #291, #309 or #314 to merge first; a changelog fragment.

**Overlap.** `overlap.sh 310` printed nothing; no exclusive resource to lease.

### Footprint

```
files:      docs/plans/2026-12-08-apply-checked-in-rulesets-310.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-08 — Q1-Q4 raised · cost: codeo 1.1.0 · 2m · fable-5-2 76k in + 450k cached / 6k out
- 2026-12-08 — planned: docs/plans/2026-12-08-apply-checked-in-rulesets-310.md · cost: codeo 1.1.0 · 11m · fable-5-2 87k in + 651k cached / 10k out · sonnet-5-5 98k in + 804k cached / 9k out

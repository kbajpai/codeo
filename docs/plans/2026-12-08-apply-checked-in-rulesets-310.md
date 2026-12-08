# Apply the checked-in rulesets (#310) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The live GitHub rulesets of `kbajpai/codeo` match `.github/rulesets/*.json`, so `bash tools/rulesets.sh check` exits 0 and `/codeo:doctor`'s `ruleset-review`, `ruleset-bypass` and `ruleset-branches` rows are ✅.

**Architecture:** No file in the repository changes. The checked-in files already hold the intended values (Q1: apply all four as they stand), and `tools/rulesets.sh apply` PUTs each existing ruleset by id and POSTs the missing one. The work is that one live change, three read-only proofs of it, and a rollback if the owner's merge is refused.

**Tech Stack:** bash, `gh api`, `jq`; `tools/rulesets.sh`, `scripts/doctor.sh`.

**Spec:** none; the issue (`.codeo/310/issue.md`) and the answers to Q1-Q4 in `.codeo/310/plan.md` are the design.

## Global Constraints

- The four files under `.github/rulesets/` are not edited. `main-checks.json` keeps `required_approving_review_count: 0` and no bypass actor on purpose (`tests/rulesets.test.sh:283-285` pins both; `main` still requires 1 review through the default-branch ruleset, and doctor's `ruleset-review` reads the maximum). This is the decision the issue asks to have recorded.
- `tools/rulesets.sh` and `scripts/doctor.sh` are not edited (out of scope: #293).
- The other live doctor failures are out of scope (#294), so doctor as a whole may still exit non-zero; the proof reads the three rows.
- The live change is outward-facing and was approved in Q1 and Q2 for these exact changes: `main` goes from 0 to 1 required review with code-owner review on; the admin role (RepositoryRole 5) bypasses `main` in `pull_request` mode, not `always`; `issue branches: no force-push, no delete` is created. After it, the owner can no longer push to `main` directly.
- Task 1 runs in this container, where `gh` carries an admin token (Q2). No shared environment is configured, so no task carries a lease marker, and no task runs on the engineer's host.
- Documentation: no page under `docs/` moves (`docs/release-checklist.md`, `docs/handoff.md` and `docs/troubleshooting.md` already describe the intended state). No wiki module is configured. There is no changelog fragment (Q4): nothing in the shipped plugin changes.
- Criterion 3 is proved at the merge of this branch at `/codeo:close`; `/codeo:qc` takes Task 3's reading of the API as the evidence (Q3). If that merge is refused, run the rollback below before anything else.
- Footprint `exclusive:` is `none`: no plan file matches the `skill` resource's globs.

## Rollback

If the owner's pull request is refused after Task 1, or Task 1 leaves a ruleset half-applied: restore the old default-branch ruleset and remove the new one.

Write the old live values to a scratch file outside the repository (`mktemp -d`), then PUT it: `.github/rulesets/default-branch.json` with `required_approving_review_count: 0`, `require_code_owner_review: false` and the bypass actor `{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"always"}`.

```bash
gh api -X PUT repos/kbajpai/codeo/rulesets/25344511 --input <scratch file>
```

Then delete the created ruleset by id (`gh api repos/kbajpai/codeo/rulesets` lists it as `issue branches: no force-push, no delete`): `gh api -X DELETE repos/kbajpai/codeo/rulesets/<id>`. `main-checks` and `release tags: owner only` differ only in fields GitHub fills in, so they need no rollback.

## Review Focus

- `apply` rewrites `main-checks` too; its effective rules must not weaken: Task 3 reads that `tests` and `qc-verdict` are still required from integration 15368.
- A partial apply (the first PUT lands, a later one fails) leaves `check` non-zero: Task 1's proof is `check` exit 0, not `apply` exit 0.
- The admin bypass must read `pull_request`, not merely not `always`: Task 3 asserts the exact mode and `current_user_can_bypass`.
- The new issue-branches ruleset covers this very branch and the branches of #291, #309 and #314; the admin bypasses it `always`, so Task 3 reads that it is active and bypassed by role 5.

---

### Task 1: Apply the rulesets

**Files:** none changed; the live repository settings change.

**Interfaces:**
- Consumes: `.github/rulesets/*.json` (four files); `bash tools/rulesets.sh apply|check`.
- Produces: live rulesets equal to the files by `check`'s meaning comparison.

- [ ] **Step 1: Show the failing check first**

Run: `bash tools/rulesets.sh check; echo "exit=$?"`
Expected: exit=1 with exactly `rulesets: default branch: PR only, no force-push, no delete: rules differ`, `… bypass_actors differ` and `rulesets: issue branches: no force-push, no delete: not found live`.

- [ ] **Step 2: Apply**

Run: `bash tools/rulesets.sh apply`
Expected: no output, exit 0. A line `rulesets: <name>: apply failed …` on stderr is a stop: run Step 3, then the rollback.

- [ ] **Step 3: Proof of done**

Run: `bash tools/rulesets.sh check; echo "exit=$?"`
Expected: no `rulesets:` lines and `exit=0`.

### Task 2: Doctor's three rows pass

**Files:** none changed.

**Interfaces:**
- Consumes: Task 1's live state; `bash scripts/doctor.sh`.
- Produces: the evidence for criterion 2.

- [ ] **Step 1: Run doctor and read the three rows**

Run: `bash scripts/doctor.sh | grep -E '^(ok|fail) ruleset-(review|bypass|branches):'`
Expected: three lines, all starting `ok`: `ruleset-review: main requires 1 approving review(s), code-owner review on`, `ruleset-bypass: no actor bypasses main always or exempt`, `ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push`.

If a row starts `fail`, the cause is in its detail: do not edit doctor or the rulesets to make it pass; report it.

### Task 3: The owner still merges through a pull request

**Files:** none changed.

**Interfaces:**
- Consumes: Task 1's live state, ruleset id 25344511 (default branch), id 26641826 (`main-checks`).
- Produces: the evidence for criterion 3 that exists before the merge.

- [ ] **Step 1: The bypass reads `pull_request` for this login**

Run: `gh api repos/kbajpai/codeo/rulesets/25344511 | jq -e '.current_user_can_bypass == "pull_request" and .bypass_actors == [{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"pull_request"}]'`
Expected: `true`, exit 0.

- [ ] **Step 2: `main` requires one review, and still requires the checks from GitHub Actions**

Run: `gh api repos/kbajpai/codeo/rules/branches/main | jq -e '([.[] | select(.type == "pull_request") | .parameters.required_approving_review_count] | max) == 1 and ([.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[] | select(.integration_id == 15368) | .context] | sort) == ["qc-verdict","tests"]'`
Expected: `true`, exit 0.

- [ ] **Step 3: The issue-branches ruleset is active and the admin role bypasses it**

Run: `gh api repos/kbajpai/codeo/rulesets | jq -r '.[] | select(.name == "issue branches: no force-push, no delete") | .enforcement'`
Expected: `active`.

### Task 4: The repository's own suite still passes

**Files:** the plan file under `docs/plans/` (added by the engineer, not by this task).

**Interfaces:**
- Consumes: the committed plan document.
- Produces: evidence that the branch's one documentation file breaks no docs test.

- [ ] **Step 1: Run the suite**

Run: `bash tests/run.sh`
Expected: exit 0. A failure that also fails on `main` is reported, not fixed here.

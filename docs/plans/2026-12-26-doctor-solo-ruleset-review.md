# Doctor: solo repository under the local gate (#676) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `ruleset-review` no longer fails on a one-collaborator repository under `gate.mode` `local` with 0 required approvals.

**Architecture:** Only the failing branch of `ruleset-review` in `scripts/doctor.sh` changes. There, and only there, the doctor counts collaborators with push access on GitHub; any doubt keeps today's failure.

**Tech Stack:** bash, jq, `gh api`, the stubbed-`gh` tests in `tests/`.

**Spec:** issue #676 (`.codeo/676/init.md`, `## Outcome`).

## Approaches

| Approach | Trade-off |
|---|---|
| **Count push-capable collaborators (chosen)** | One extra API call, only when the row would otherwise fail; follows the real team. |
| Reuse `gate.sh`'s `requireApproval` derivation from `default-branch.json` | No API call, but a multi-developer repository with 0 approvals reads as solo, which breaks criterion 2. |
| A config key declaring the repository solo | Explicit, but new surface to set and keep true. |

## Global Constraints

- Exempt only when all hold: committed `gate.mode` is `local`; required approvals are 0; `gate.requireApproval` is not `true`; exactly one collaborator has `permissions.push == true`.
- A failed or unparseable collaborator read, or a count of 0, fails the row.
- `github` mode (and an absent `gate.mode`) behaves as before. No other `ruleset-*` row changes.
- No change to live rulesets, `tools/rulesets.sh` or `scripts/gate.sh`.
- Documentation: `docs/troubleshooting.md` and the changelog fragment only.

## Review Focus

1. Read-only collaborators beside one writer: solo (cannot give a counting approval).
2. Collaborator list over one page: count across all pages.
3. Token without access to the list (HTTP 403): the row fails and names the cause.
4. `gate.requireApproval: true` on a solo repository: still fails.
5. Code-owner review on with 0 approvals: does not fail, but warns that owned files still block a merge.

### Task 1: the solo exemption

**Files:** Modify `scripts/doctor.sh` (final `else` of `ruleset-review`), `tests/fixtures/doctor-lib.sh` (gh stub), `tests/doctor-3.test.sh`.

**Interfaces:**
- Call: `gh api --paginate "repos/$repo/collaborators?affiliation=all"`; count with `jq -s 'add | [.[] | select(.permissions.push == true)] | length'`.
- Stub: answers that call from `GH_COLLABORATORS` (JSON array), default two entries with `push: true` so existing tests keep their meaning; `GH_COLLABORATORS_ERR` prints to stderr and exits 1.
- Rows (`<b>` is the base branch):
  - `ok ruleset-review: <b> requires 0 approving review(s); none needed: one collaborator has push access (gate.mode local)`
  - code-owner on: `unverified ruleset-review:` the same text plus `; warning: code-owner review is on and still blocks a merge of owned files`
  - read failed: `fail ruleset-review: <b> requires 0 approving review(s), code-owner review <on|off>; could not count collaborators: <first line>`
  - otherwise: today's message, unchanged.

- [ ] **Step 1: Write the failing test** `doctor_ruleset_review_solo_local`, registered like its siblings. With `solo='[{"login":"a","permissions":{"push":true}},{"login":"r","permissions":{"push":false}}]'`, `GH_CHECKS=codeo/gate`, `GH_APPROVALS=0`:
  - local, `GH_CODE_OWNER=false`, solo: the exact `ok` row, and `rc` 0
  - local, code-owner on, solo: the `unverified` row, `rc` 0
  - local, default collaborators: `^fail ruleset-review: `, `rc` 1
  - local, `GH_COLLABORATORS_ERR='HTTP 403'`: row ends `could not count collaborators: HTTP 403`
  - local, `GH_COLLABORATORS='[]'`: fails
  - `{"mode":"local","requireApproval":true}`, solo: fails
  - `github` mode, `GH_CHECKS="tests qc-verdict"`, solo: fails, and `gh.log` has no `collaborators` line
  - two arrays one after the other (two pages), one writer in each: fails
- [ ] **Step 2:** `bash tests/run.sh doctor-3`. Expected: FAIL on the `ok` row.
- [ ] **Step 3:** Implement in `scripts/doctor.sh`.
- [ ] **Step 4:** `bash tests/run.sh` and `bash tools/shellcheck.sh`. Expected: both exit 0.
- [ ] **Step 5:** Commit `fix(doctor): do not fail ruleset-review for a solo repository under the local gate (#676)`.

### Task 2: documentation and changelog

**Files:** Modify `docs/troubleshooting.md` (the `**ruleset-review.**` paragraph); create `changelog.d/676.md`.

- [ ] **Step 1:** State the rule from Global Constraints, the warning and the collaborator-read failure. Replace the stale sentence saying `tools/rulesets.sh` under `local` sets 0 approvals and that doctor does not judge the row: the script keeps the values in `default-branch.json` in both modes, and doctor judges the row in both.
- [ ] **Step 2:** `changelog.d/676.md`: one bullet naming the relaxed case, ending `(#676).`
- [ ] **Step 3:** `bash tests/run.sh` exits 0. Commit `docs: describe the solo ruleset-review rule (#676)`.

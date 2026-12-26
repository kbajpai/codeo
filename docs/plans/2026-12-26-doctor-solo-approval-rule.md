# Doctor: solo exemption follows the gate's approval rule (#676, round 2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `ruleset-review` gives the solo exemption only when `codeo gate` itself would not require an approval.

**Architecture:** One helper in `scripts/doctor.sh` computes the gate's effective `requireApproval` exactly as `scripts/gate.sh` does. The exemption and the existing `gate` row both use it, so the two rows cannot disagree.

**Tech Stack:** bash, jq, the stubbed-`gh` tests in `tests/`.

**Spec:** issue #676 (`.codeo/676/init.md`, `## Outcome`) and `.codeo/676/qc.md` round 1 (F1-F4). Builds on `docs/plans/2026-12-26-doctor-solo-ruleset-review.md`, already implemented on this branch.

## Approaches

| Approach | Trade-off |
|---|---|
| **A helper in `doctor.sh` used by both rows (chosen)** | Removes the duplicated jq in the `gate` row; the rule still lives in two scripts. |
| Ask `gate.sh settings` for the value | One source of truth, but `settings` fails on any bad gate setting, and the ruleset rows must not depend on that. |
| Patch only the exemption's condition | Smallest diff, but leaves a third copy of the rule in the file. |

## Global Constraints

- Effective `requireApproval`, as in `scripts/gate.sh` (lines 171-186):
  - `gate.requireApproval` is a boolean: that value.
  - absent or `null`: `true` when `.github/rulesets/default-branch.json` in the project root is a regular file (not a symlink) whose `pull_request` rule requires at least 1 approval and whose `bypass_actors` is empty or absent; otherwise `false`.
  - any other type: `invalid`.
- The solo exemption applies only when the effective value is `false`. `true` and `invalid` keep the row failing, and the collaborator list is not read.
- Everything else from round 1's constraints stands: committed `gate.mode` `local`, 0 required approvals, exactly one collaborator with push access, any failed read fails the row.
- The `gate` row's messages do not change.
- No change to `scripts/gate.sh`, `tools/rulesets.sh` or the live rulesets.
- Known and not this plan's: `bash tests/run.sh` fails in `authz`, `manpage` and `worktree-pool` on `main`. "Passes" below means no other file fails.
- Documentation: `docs/troubleshooting.md`, `docs/skills.md`, `docs/configuration.md` and `changelog.d/676.md`. `CONTRIBUTING.md` is out of scope (noted for triage).
- In flight: #665 edits another section of `docs/skills.md`; #677 edits `docs/configuration.md` and `scripts/gate.sh`. Touch only the sentences named in Task 2.

## Review Focus

1. Key unset and the adopter template committed (`templates/rulesets/default-branch.json`: count 1, no bypass actors): not exempt.
2. Key unset and the file has a bypass actor, or no file: exempt.
3. `gate.requireApproval: "true"` (a string): not exempt.
4. `gate.requireApproval: null` with the template file: not exempt (null is unset).
5. `default-branch.json` is a symlink: treated as absent, as the gate does.

### Task 1: one approval rule for both rows

**Files:** Modify `scripts/doctor.sh`, `tests/doctor-3.test.sh`.

**Interfaces:**
- `gate_require_approval` — no arguments; prints `true`, `false` or `invalid`; reads `$CODEO_STATE_DIR/config.json` and `$CODEO_PROJECT_ROOT/.github/rulesets/default-branch.json`. Defined above the ruleset rows.
- Exemption (`ruleset-review`, final `else`): replace the `.gate.requireApproval == true` test with `[[ $(gate_require_approval) == false ]]`.
- `gate` row: replace the two inline `jq` reads of `requireApproval` and the `default-branch.json` test with `[[ $(gate_require_approval) == true ]]`. The host-runner and `allowHostRunner` conditions stay as they are.
- Row when local, 0 approvals and the value is `true`: today's message plus `; the gate requires an approval (gate.requireApproval)`. When `invalid`: today's message unchanged (the `gate` row names the bad value).

- [ ] **Step 1: Write the failing tests** in `doctor_ruleset_review_solo_local`, each with `GH_CHECKS=codeo/gate GH_APPROVALS=0 GH_CODE_OWNER=false` and the test's `solo` collaborators. `tpl` is a copy of `templates/rulesets/default-branch.json` placed at `.github/rulesets/default-branch.json` in the scratch project; remove it before the case returns.
  - `{"mode":"local"}` + `tpl`: row is `fail ruleset-review: main requires 0 approving review(s), code-owner review off; the gate requires an approval (gate.requireApproval)`, `rc` 1, and `gh.log` has no `collaborators` line
  - `{"mode":"local","requireApproval":null}` + `tpl`: fails
  - `{"mode":"local","requireApproval":false}` + `tpl`: the `ok … none needed` row, `rc` 0
  - `{"mode":"local"}` + `tpl` with `bypass_actors` set to one actor: `ok`
  - `{"mode":"local"}` + `tpl` as a symlink to a file outside the project: `ok`
  - `{"mode":"local","requireApproval":"true"}`, no file: `^fail ruleset-review: `
  - existing explicit-`true` case: now also ends `; the gate requires an approval (gate.requireApproval)`
  - F4: the existing code-owner-on case, run again with `--markdown`: the line starts `| ruleset-review | ⚠️ |`
- [ ] **Step 2:** `bash tests/run.sh doctor-3`. Expected: FAIL on the first new assertion.
- [ ] **Step 3:** Implement in `scripts/doctor.sh`.
- [ ] **Step 4:** `bash tests/run.sh doctor` and `bash tools/shellcheck.sh`. Expected: both exit 0 (the `gate`-row case "multidev host runner" in `doctor-3` still passes).
- [ ] **Step 5:** Commit `fix(doctor): the solo ruleset-review exemption follows the gate's approval rule (#676)`.

### Task 2: documentation

**Files:** Modify `docs/troubleshooting.md`, `docs/skills.md`, `docs/configuration.md`, `changelog.d/676.md`.

- [ ] **Step 1:** `docs/troubleshooting.md`, `**ruleset-review.**`: replace "`gate.requireApproval` is not `true`" with the effective rule from Global Constraints, and add the `; the gate requires an approval (gate.requireApproval)` row with its fix (set `gate.requireApproval` to `false`, or require the approval on the base branch).
- [ ] **Step 2:** `docs/skills.md`, the doctor paragraph: after the `ruleset-review` description, say that a solo repository under the local gate is exempt, linking to the troubleshooting entry. Change nothing under `## docs`.
- [ ] **Step 3:** `docs/configuration.md`, the `ci.requiredChecks` row: the same one-clause exception with the same link. Change no other row.
- [ ] **Step 4:** `changelog.d/676.md`: replace "`gate.requireApproval` is not `true`" with "the gate does not require an approval".
- [ ] **Step 5:** `bash tests/run.sh doctor readme` exits 0. Commit `docs: the solo ruleset-review rule follows the gate's approval setting (#676)`.

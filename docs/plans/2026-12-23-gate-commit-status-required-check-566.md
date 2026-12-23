# `codeo/gate` commit status and required check Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Under `gate.mode: "local"`, GitHub blocks every merge into `main` whose head SHA has not passed `codeo gate`.

**Architecture:** `scripts/gate.sh` posts a `codeo/gate` commit status on the pull request's head SHA through the run's lifecycle. A new ruleset, `codeo-gate`, requires that context with no bypass. `tools/rulesets.sh` applies and checks the rulesets according to the committed `gate.mode`.

**Tech Stack:** bash, `gh api` (REST statuses and rulesets), jq, the repository's shell test suite.

**Spec:** issue #566 and the answers Q1-Q6 in `.codeo/566/plan.md`.

## Decision record

**Context.** The local gate leaves GitHub's Merge button enabled: it only comments and toggles a label, and the one active ruleset on `main` lets the owner bypass it.

**Decision.** A commit status posted by the gatekeeper's own `gh` token, required by a separate ruleset with `bypass_actors: []` and `strict_required_status_checks_policy: false`.

| Option | For | Against |
|---|---|---|
| Separate `codeo-gate` ruleset, tool follows `gate.mode` (chosen) | No bypass; one command switches modes | The tool rewrites parts of two files as it reads them |
| Separate ruleset, mode-blind tool | Less code | `apply` under `local` re-enables `main-checks` and locks `main` |
| Add the check to `default-branch.json` | No new file | The admin bypass keeps the gap open |
| A dedicated GitHub App as the status source | Only the gate can post the status | Out of scope in the issue |

**Consequences.** The gate becomes the only way into `main` while `codeo-gate` is active. A fork pull request (the gate refuses it) cannot be merged until its commits are on a branch of this repository; release pull requests go through the gate. Any account or app that can write commit statuses can still post `codeo/gate`.

```mermaid
stateDiagram-v2
    [*] --> pending: run starts
    pending --> failure: a gate or the trial merge fails
    pending --> pending: head or main moved, or --no-merge
    pending --> error: infrastructure failure (exit 4)
    pending --> success: all gates and the re-check pass
    success --> merged: gh pr merge
    success --> error: merge fails or the run is stopped
    success --> pending: head moved at the merge
```

## Global Constraints

- The context is exactly `codeo/gate`; no config key.
- Every status `description` is at most 140 characters.
- `--dry-run` writes nothing to GitHub.
- Only a merging run ever posts `success`, after the final head and `origin/<base>` re-check, immediately before `gh pr merge`.
- A failed `success` write ends the run with exit 4, nothing merged, label kept. A failed `pending`, `failure` or `error` write is one warning line and the run goes on.
- `codeo gate queue`, `unqueue`, `status` and `/codeo:doctor` do not change.
- `tools/rulesets.sh` reads the committed `.gate.mode` of `.codeo/config.json` (default `github`), never a user's own setting.
- **Bootstrap order.** The gatekeeper runs its installed codeo, not the pull request's. `codeo-gate` must not be applied until the installed codeo on the gatekeeper is a release that posts the status; applied earlier, it blocks every merge, the release pull request included. Nobody runs `rulesets.sh apply` in this issue.
- Every line `gate.sh` prints starts `codeo gate: `.
- No invariants document is configured. No wiki module: the documentation that moves is Tasks 4 and 5.

## Review Focus

1. The run is stopped (`TERM`/`INT`) after `success` is posted and before the merge: the status must not stay `success`. (Task 2)
2. GitHub refuses the merge for a moment because it has not yet counted the status: the gate re-checks and retries, and does not send the pull request back through the whole suite. (Task 2)
3. GitHub refuses the `success` write (token without permission, or the 1000-statuses-per-commit limit reached by a long exit-4 retry loop): exit 4 with GitHub's own message, no merge. (Task 2)
4. A person whose own mode differs from the committed one runs `rulesets.sh apply`: the committed mode decides. (Task 3)
5. The `failure` write itself fails: the label still comes off, the comment is still posted, exit stays 1. (Task 2)

## File Structure

- `scripts/gate.sh`: status writing and its place in the run's lifecycle.
- `.github/rulesets/codeo-gate.json`: the required check (new).
- `tools/rulesets.sh`: the mode-following view of the ruleset files.
- `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`, `tests/rulesets.test.sh`: proofs.
- `docs/gate.md`, `docs/troubleshooting.md`, `docs/configuration.md`, `docs/handoff.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.claude/skills/release/SKILL.md`, `changelog.d/566.md`: documentation.

---

### Task 1: The status lifecycle on a normal run

**Files:** Modify `scripts/gate.sh`, `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`.

**Interfaces (produces):**
- `GATE_STATUS_CONTEXT=codeo/gate`; globals `gate_status_sha` (the head whose status this run owns; empty otherwise), `gate_status_last` (last state written), `GATE_STATUS_ERR` (first line of `gh`'s message).
- `gate_status <state> <description>`: returns 0 when written or when `gate_status_sha` is empty, 1 when `gh` fails. Calls `gh api -X POST repos/$gate_repo/statuses/$gate_status_sha -f state=<state> -f context=codeo/gate -f description=<first 140 characters>` with `9>&-`.
- `gate_status_warn <state> <description>`: `gate_status`, and on failure prints `codeo gate: warning: could not post the codeo/gate <state> status on <sha, 12 characters>: <GATE_STATUS_ERR>`; returns 0.
- Fixture: `gh_statuses` prints one `<sha> <state> <description>` line per status write; `gh_writes` no longer lists status writes; the `gh` stub fails a write of state `S` with `gh: forbidden (HTTP 403)` when `$GH_STATE/status-fail-S` exists.

| Point in the run | State | Description |
|---|---|---|
| `run_pr`, after `pr_load`/`pr_trust`, before `wt_setup`, unless `--dry-run` (sets `gate_status_sha=$PR_HEAD`) | `pending` | `validating` |
| `gate_fail` (then clears `gate_status_sha`) | `failure` | `gate <name> failed` |
| `gate_report_moved` | `pending` | `re-validation pending` |
| `--no-merge`, all gates green (then clears `gate_status_sha`) | `pending` | `validated with --no-merge; not merged` |
| merge mode, after `recheck_moved` returns 0, before `merge_pr` | `success` | `all gates passed` |
| after `merge_pr` returns 0 | none; clear `gate_status_sha` | |

- [ ] **Step 1: Add the fixture support, then write the failing tests** in `tests/gate.test.sh`, and add them to `cases`. `head` is `jq -r .headRefOid "$GH_STATE/pr-7.json"`; `states` is `gh_statuses | awk '{print $2}' | tr '\n' ' '`.
  - `t_green_run_posts_pending_then_success_before_the_merge`: rc 0; `states` = `pending success `; every line starts with `head`; in `gh_calls`, the `state=success` line number is lower than the `pr merge` line number; the calls contain `context=codeo/gate`.
  - `t_gate_failure_posts_failure` (`FAIL_TESTS=`): rc 1; `states` = `pending failure `; contains `gate tests failed`.
  - `t_conflict_posts_failure` (set up as `t_conflict_now_removes_the_label_and_comments` does): `states` = `pending failure `.
  - `t_no_merge_never_posts_success`: rc 0; `states` = `pending pending `; contains `validated with --no-merge; not merged`.
  - `t_dry_run_posts_no_status`: green and `FAIL_TESTS=` dry runs each: `gh_statuses` empty, `gh_writes` empty.
  - `t_moved_leaves_pending` (`tests/run.sh=$(move_head_script)`, then `$(move_main_script)`): rc 3; `states` = `pending pending `; contains `re-validation pending`.
  - `t_status_description_is_capped_at_140`: source `gate.sh` in a subshell, set `gate_repo=o/r`, `gate_status_sha` to 40 `a`s, call `gate_status error "$(printf 'x%.0s' {1..300})"`; the logged description is exactly 140 characters.
- [ ] **Step 2:** Run `bash tests/gate.test.sh`. Expected: the new cases fail (`states` empty).
- [ ] **Step 3:** Implement the interfaces and the table above. Update the header comment of `scripts/gate.sh` (it is the `--help` text) with one sentence about the status and when it is written.
- [ ] **Step 4:** Proof: `bash tests/run.sh` exits 0 (an existing assertion that a status write breaks is updated only if it is about status writes).
- [ ] **Step 5:** Commit: `feat(gate): post the codeo/gate commit status through a run (#566)`.

### Task 2: Failures around the status

**Files:** Modify `scripts/gate.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`.

**Interfaces (consumes):** Task 1's functions and globals. **Fixture produces:** `$GH_STATE/merge-fail-once` holds a message the first `pr merge` fails with; later calls behave normally.

Behaviour to implement:
- A failed `success` write: print `codeo gate: could not post the codeo/gate success status on <sha12>: <GATE_STATUS_ERR>; nothing merged`, return 4.
- `gate_cleanup` takes `local rc=$?` as its first statement. When `gate_status_sha` is non-empty, and either `rc` is 4 or (`gate_status_last` is `success` and `rc` is not 0), it posts `error` with `run stopped before the merge; not merged`, best effort. This covers every `exit 4` path, a failed merge, and a signal after `success`.
- `merge_pr`: when `gh pr merge` fails, the PR is not merged, the head has not moved, and the message (lower-cased) contains `base branch policy prohibits` or `required status check`, then `sleep 5`, run `recheck_moved` (return its status when not 0), and try again; at most 3 retries, then the existing exit 4.

- [ ] **Step 1: Write the failing tests.**
  - `t_success_write_failure_exit_4_nothing_merged` (`status-fail-success`): rc 4; no `pr merge`; no `pr edit`; stderr contains `could not post the codeo/gate success status` and `HTTP 403`; `states` ends `success error ` (the refused attempt is logged).
  - `t_pending_write_failure_is_a_warning` (`status-fail-pending`): rc 0; merged; stderr contains `warning: could not post the codeo/gate pending status`.
  - `t_failure_write_failure_changes_nothing_else` (`status-fail-failure`, `FAIL_TESTS=`): rc 1; label removed; one comment; warning on stderr.
  - `t_infrastructure_exit_posts_error` (the `required` review with `REVIEW_EXIT=12`): rc 4; `states` = `pending error `.
  - `t_merge_failure_overwrites_success` (`merge-fail` = `GraphQL: Pull request is not mergeable`): rc 4; `states` = `pending success error `.
  - `t_merge_head_moved_overwrites_success` (`merge-fail` = `GraphQL: Head branch was modified.`): rc 3; `states` = `pending success pending `.
  - `t_merge_retries_while_github_has_not_counted_the_status` (`merge-fail-once` = `the base branch policy prohibits the merge`): rc 0; two `pr merge` calls; `sleep.log` contains `5`.
  - `t_merge_gives_up_after_three_retries` (same text in `merge-fail`): rc 4; four `pr merge` calls.
  - `t_signal_after_success_overwrites_it`: make the stub's `pr merge` block on a fifo (`$GH_STATE/merge-block`) and send `TERM` to the gate (the pattern of `t_term_mid_run_cleans_up`), then release the fifo with `merge-fail` present: the last status state is `error`.
  - `t_killed_mid_suite_leaves_pending`: in the existing `t_term_mid_gate_cleans_up`, assert `states` = `pending `.
- [ ] **Step 2:** Run `bash tests/gate.test.sh`. Expected: the new cases fail.
- [ ] **Step 3:** Implement the behaviour above.
- [ ] **Step 4:** Proof: `bash tests/run.sh` exits 0.
- [ ] **Step 5:** Commit: `feat(gate): fail closed on the success status and clear it when a run stops (#566)`.

### Task 3: The ruleset and `tools/rulesets.sh`

**Files:** Create `.github/rulesets/codeo-gate.json`. Modify `tools/rulesets.sh`, `tests/rulesets.test.sh`.

The file:

```json
{
  "name": "codeo-gate",
  "target": "branch",
  "enforcement": "active",
  "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
  "rules": [{"type": "required_status_checks", "parameters": {
    "strict_required_status_checks_policy": false,
    "required_status_checks": [{"context": "codeo/gate"}]}}],
  "bypass_actors": []
}
```

The tool builds, in a `mktemp -d` directory removed on exit, a copy of each ruleset file as the committed mode wants it, and `check` and `apply` use the copies:

| File | `local` | `github` |
|---|---|---|
| `codeo-gate.json` `enforcement` | `active` | `disabled` |
| `main-checks.json` `enforcement` | `disabled` | `active` |
| `default-branch.json` `pull_request` parameters | `required_approving_review_count: 0`, `require_code_owner_review: false` | as the file (1, `true`) |
| every other value and file | as the file | as the file |

A `.gate.mode` that is neither `github` nor `local` prints `rulesets: gate.mode must be "github" or "local"` and exits 1; an absent one is `github`. Put this table's meaning in the header comment (it is the `--help` text).

- [ ] **Step 1: Write the failing tests** in `tests/rulesets.test.sh`. Add `set_mode <github|local|absent>` (writes `$work/root/.codeo/config.json`); make `live_matches` build the live state as the table says for the current mode, with its own jq; extend the `gh` stub to keep each POST/PUT body as `$GH_LIVE/body-<ruleset file name>`.
  - `rulesets_apply_follows_local_mode`: empty live list; `apply` under `local` makes five POSTs; bodies: codeo-gate `active`, main-checks `disabled`, default branch `0` and `false`.
  - `rulesets_apply_follows_github_mode`: the reverse, with `1` and `true`; the same for `absent`.
  - `rulesets_check_passes_when_live_matches` run under both modes: exit 0, no output.
  - `rulesets_check_fails_under_the_other_mode`: live built for `github`, config `local`: names `codeo-gate: enforcement differs`, `main-checks: enforcement differs` and `default branch: PR only, no force-push, no delete: rules differ`.
  - `rulesets_check_requires_the_codeo_gate_context`: remove the context from the live ruleset: `rulesets: codeo-gate: rules differ`.
  - `rulesets_ignore_the_users_own_mode`: with `XDG_CONFIG_HOME` holding `{"acme/widgets":{"mode":"github"}}` and the committed mode `local`, `apply` sends `codeo-gate` `active`.
  - `rulesets_invalid_mode_exits_1`.
  - `rulesets_codeo_gate_file_has_no_bypass`: `bypass_actors` `[]`, strict `false`, context `codeo/gate`, no `integration_id`.
  - Update: five ruleset files; `rulesets_apply_posts_a_missing_ruleset_and_puts_an_existing_one` expects four PUTs.
- [ ] **Step 2:** Run `bash tests/rulesets.test.sh`. Expected: FAIL.
- [ ] **Step 3:** Create the file and implement the copies.
- [ ] **Step 4:** Proof: `bash tests/run.sh` exits 0, and `bash tools/rulesets.sh check` (read-only) prints exactly `rulesets: codeo-gate: not found live` and exits 1, since the ruleset is applied only after release.
- [ ] **Step 5:** Commit: `feat(rulesets): require codeo/gate and follow the committed gate.mode (#566)`.

### Task 4: User documentation

**Files:** Modify `docs/gate.md`, `docs/troubleshooting.md`, `docs/configuration.md`, `docs/handoff.md`.

- [ ] **Step 1:** `docs/gate.md`:
  - New section `## The codeo/gate status and ruleset`, in `## Contents`: the state diagram of this plan, the description strings, what is written when a status call fails, the known limit (any status writer can post it), fork pull requests, and turning it on (the bootstrap order of Global Constraints, then `bash tools/rulesets.sh apply` from an updated `main`, then `check`).
  - New subsection `### Switching the repository between local and github`: change `gate.mode`; merge that pull request under the mode still in force (gate for `local`, GitHub CI for `github`); enable or disable the workflows; from an updated `main` run `bash tools/rulesets.sh apply`, then `check`. Say that this tool is this repository's own, and that another project sets the two rulesets by hand.
  - `## What it is and why`: replace "nothing server-side is expected to protect the base branch" with what the ruleset now does where the plan allows rulesets; add the status writes to the flowchart.
  - `Running it`: `--dry-run` writes no status; `--no-merge` ends `pending`. `Exit codes`: add a refused `success` write to exit 4.
  - `Several people on one repository`: with `codeo-gate` active nobody merges by hand, so a person in `github` mode queues for the gatekeeper too; fix the sequence diagram.
- [ ] **Step 2:** `docs/troubleshooting.md`: "four rulesets" becomes five; a new entry for a pull request blocked on `codeo/gate` (Expected, `pending`, `failure`, `error`, and what to do for each; the 1000-status limit is cleared by pushing a new commit).
- [ ] **Step 3:** `docs/configuration.md` `gate.mode` row: under `local` the gate posts `codeo/gate`, and `tools/rulesets.sh` follows the committed value. `docs/handoff.md` (Admin bypass bullet): `codeo-gate` has no bypass actor either.
- [ ] **Step 4:** Proof: `bash tests/run.sh` exits 0; `grep -c 'codeo/gate' docs/gate.md docs/troubleshooting.md docs/configuration.md docs/handoff.md` gives no zero.
- [ ] **Step 5:** Commit: `docs(gate): document the codeo/gate status and ruleset (#566)`.

### Task 5: Maintainer documentation

**Files:** Modify `docs/release-checklist.md`, `CONTRIBUTING.md`, `.claude/skills/release/SKILL.md`.

- [ ] **Step 1:** `docs/release-checklist.md`: five rulesets, with a `codeo-gate` bullet; say `apply` and `check` follow the committed `gate.mode`; rewrite the `On kbajpai/codeo under local codeo gate` paragraph (`check` now passes; `codeo-gate` active, `main-checks` disabled); replace "all four rulesets must show as `active`" with the per-mode states. Add the one-time step: after the first release that posts the status is installed on the gatekeeper, run a pull request through the gate, confirm `gh api repos/kbajpai/codeo/commits/<head>/statuses` lists `codeo/gate`, then `bash tools/rulesets.sh apply`.
- [ ] **Step 2:** `CONTRIBUTING.md` paragraph at the "Mac worker" sentence: the same states, the gate as the only way in, and that `check` passes.
- [ ] **Step 3:** `.claude/skills/release/SKILL.md`: remove "merge the PR on GitHub" and "(or merge the PR)"; the release pull request is queued for `codeo gate`.
- [ ] **Step 4:** Proof: `bash tests/run.sh` exits 0; `grep -n 'four rulesets\|merge the PR' docs/release-checklist.md CONTRIBUTING.md .claude/skills/release/SKILL.md` prints nothing.
- [ ] **Step 5:** Commit: `docs(release): switch the runbooks to the codeo-gate ruleset (#566)`.

### Task 6: Changelog and the acceptance run

**Files:** Create `changelog.d/566.md`.

- [ ] **Step 1:** Write:

```markdown
Config schema: 1 (unchanged)
Shared state: a `codeo/gate` commit status on each pull request head a local gate run validates
Safe to bump mid-workflow: yes

- Added a `codeo/gate` commit status to `codeo gate run`, `next` and `watch`, so a ruleset can block merging a head the gate has not passed; under `gate.mode` `local` the gate now needs permission to write commit statuses, and stops with exit 4 without merging when GitHub refuses the success status (`#566`).
- For this repository: a `codeo-gate` ruleset, and `tools/rulesets.sh` follows the committed `gate.mode`. Apply it only once the gatekeeper runs a codeo that posts the status (`#566`).
```

- [ ] **Step 2:** Proof, all four exit 0: `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, `bash tests/run.sh`.
- [ ] **Step 3:** Commit: `docs(changelog): codeo/gate status and ruleset (#566)`.

## Not part of this plan

Applying the live ruleset; a GitHub App; a status from the GitHub Actions path; a `/codeo:doctor` row for the required check; `queue` posting `pending`.

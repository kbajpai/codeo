# Issue #566 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/566 |
| Branch | `feat/566-enforce-local-codeo-gate-results` |
| Updated | 2026-12-23 |

## Where this stands

Planned and approved; Q1-Q8 are answered. Next: review and commit `docs/plans/2026-12-23-gate-commit-status-required-check-566.md`, then `/codeo:implement`.

## Questions

### Q1 — Which ruleset file carries the `codeo/gate` check, and how does `tools/rulesets.sh` treat it beside `main-checks`?

**Why it matters:** `codeo/gate` (local mode) and `main-checks` (`tests` + `qc-verdict` from GitHub Actions) cannot both be active: whichever mode is off has nothing posting its check, so its ruleset would block every merge. Today `tools/rulesets.sh` knows nothing about modes: it compares and applies every file as written, `main-checks.json` says `active` while the live ruleset is disabled, so `check` already reports `main-checks: enforcement differs` on `kbajpai/codeo`, and `apply` would switch `main-checks` back on. The answer decides whether the tool changes behaviour or only gains a file, and what the "switching modes" doc section says.
**Options:**
- **A: a new file `.github/rulesets/codeo-gate.json`, and `tools/rulesets.sh` follows the committed `gate.mode` (recommended).** The file requires `codeo/gate` on `~DEFAULT_BRANCH`, `bypass_actors: []`, `strict_required_status_checks_policy: false` (the gate validates a trial merge and re-checks the base itself; strict would block the gate's own merge of a branch that is behind `main`). Under a committed `local`, `check` expects `codeo-gate` active and `main-checks` disabled, and `apply` sends them that way; under `github`, the reverse. Switching modes is then: change `gate.mode`, merge, run `bash tools/rulesets.sh apply`. `check` goes green on this repository for the first time under `local`.
- **B: the new file only; the tool stays mode-blind.** Both files say `active`; whoever switches modes disables the other ruleset by hand in GitHub's settings, and `check` keeps reporting the disabled one as `enforcement differs`. Less code, but `apply` under `local` would activate `main-checks` and lock `main` until someone disables it again.
- **C: add the check to `default-branch.json`.** Not recommended: that ruleset lets the Admin role bypass in `pull_request` mode, so the owner could still merge an unvalidated PR, which is the gap this issue closes.

**Answer:**
A — add `.github/rulesets/codeo-gate.json` (`bypass_actors: []`, `strict_required_status_checks_policy: false`, `{"context": "codeo/gate"}` with `integration_id` omitted so `covers()` works regardless of GitHub's response shape) and make `tools/rulesets.sh` follow the committed `gate.mode` (`local` => `codeo-gate` active and `main-checks` disabled; `github` => reverse). _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q2 — Is the status context fixed as `codeo/gate`, or configurable (`gate.statusContext`)?

**Why it matters:** a key means one more entry in `lib/config-keys.tsv`, `gate.sh settings`, the docs and tests, and a second place (the ruleset file) that must be edited to match or merging locks.
**Options:**
- **Fixed `codeo/gate` (recommended).** One name in the script, the ruleset file and the docs. A key can be added later if a project ever needs a second gate on one repository.
- **Configurable, default `codeo/gate`.** `tools/rulesets.sh check` would also compare the file's context with the setting.

**Answer:**
Fixed `codeo/gate` (no config key). _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q3 — What does `codeo gate run <PR#> --no-merge` leave on the head commit when every gate passes?

**Why it matters:** the acceptance criteria say `success` is posted "immediately before merging", and `--no-merge` never merges. A `success` it leaves behind stays on that SHA for good: with the ruleset active, anyone could then merge by hand later, against a `main` that has moved since the validation (the ruleset cannot be strict, see Q1). It decides one branch of `run_pr` and one test.
**Options:**
- **A: no `success`; it ends as `pending` with the description `validated with --no-merge; not merged` (recommended).** `pending` at start, `failure` on a failed gate, as a merging run. Only a merging run's final step can unblock the Merge button, so the gate stays the only way in. The proof comment still records the green run.
- **B: `success`, like a merging run.** `--no-merge` becomes "validate, then let me press Merge myself". Simpler to explain, but a hand merge is no longer tied to the base that was validated.

**Answer:**
A — `--no-merge` never posts `success`; ends as `pending` (`validated with --no-merge; not merged`). _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q4 — What does a run do when the status call itself fails (network, token without status permission)?

**Why it matters:** it sets the exit code and whether the merge is attempted. With the ruleset active, a missing `success` means `gh pr merge` is refused anyway; without the ruleset (a project on a plan with no rulesets) the merge would go through with no status. These are the calls I would make; say which to change.
**Options:**
- **A: fail closed on `success` only (recommended).** A failed `pending` or `failure` write is a one-line warning and the run goes on, as a failed comment is today. A failed `success` write stops the run with exit 4 (infrastructure), nothing merged, label kept, so `watch` naps and retries.
- **B: every status write is best effort.** Warn and carry on to the merge; with the ruleset active the merge then fails with exit 4 through `merge_pr`, with GitHub's message.
- **C: every status write is required.** A failed `pending` at start stops the run with exit 4 before any gate runs.

Along with either: a run that ends 3 (head or `main` moved) leaves `pending` with `re-validation pending`; a run that ends 4 after the first write posts `error`, best effort, and so does a merge that fails after `success` was posted; a killed run leaves the `pending` it wrote, which the next run overwrites. `--dry-run` writes nothing. The status is posted in every project under `gate.mode` `local`, with or without the ruleset.

**Answer:**
A — fail closed on `success` only (exit 4, nothing merged, label kept), plus the stated exit-3 / exit-4 / post-success-merge-failure / `--dry-run` behaviour. Note: cap/truncate the Commit Status `description` to ≤ 140 characters so GitHub's API never returns 422. _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q5 — Do `codeo gate queue` and `/codeo:doctor` change in this issue?

**Why it matters:** both are named as open in the issue and neither is in the acceptance criteria; each adds files, tests and doc pages to the plan.
**Options:**
- **Neither (recommended).** `queue` stays label-only: GitHub already shows a required check with no status as "Expected", `queue` runs on machines that are not the gatekeeper, and `unqueue` would leave a stale `pending`. `/codeo:doctor` keeps saying `not checked, gate.mode is local`; `bash tools/rulesets.sh check` is the check that the ruleset is live, and the docs say so. A doctor row for it (which must not fail projects that cannot have rulesets, or this repository between the merge and the post-merge `apply`) goes to its own issue through `/codeo:issue`.
- **`queue` posts `pending` (`queued`).** The PR shows the check as pending from the moment it is queued.
- **A `ruleset-gate` doctor row now.** Under a committed `local`: `ok` when the base branch requires `codeo/gate`, ⚠️ `unverified` when it does not or rulesets are unavailable; it never fails. Touches `scripts/doctor.sh`, the doctor tests and the check counts in `docs/skills.md` and `docs/troubleshooting.md`.
- **Both.**

**Answer:**
Neither (`queue` stays label-only; any `ruleset-gate` doctor row can be a separate follow-up issue). _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q6 — The post-merge `bash tools/rulesets.sh apply` would also tighten the live `default branch` ruleset. How should the plan handle that?

**Why it matters:** `apply` rewrites every file under `.github/rulesets/`. The live `default branch` ruleset requires 0 approvals and no code-owner review (checked today with `gh api`), while `default-branch.json` requires 1 approval and code-owner review. So the post-merge step for this issue would also turn review on, and with one collaborator the gate's `gh pr merge` (no `--admin`) would likely be refused on every pull request. It also means what I wrote in Q1 was wrong: following `gate.mode` for the two check rulesets alone does not make `check` pass on this repository; `default branch: rules differ` remains. The answer decides what `tools/rulesets.sh` does with that file and what the post-merge instruction is.
**Options:**
- **A: under a committed `local`, the tool also expects the relaxed review rule (recommended).** For `default branch`, `check` and `apply` use 0 approvals and no code-owner review under `local`, and the file's values under `github`. The plain `bash tools/rulesets.sh apply` of the issue is then safe, matches what `CONTRIBUTING.md` already describes, and `check` passes.
- **B: `check` and `apply` take ruleset names.** The post-merge step becomes `bash tools/rulesets.sh apply codeo-gate`. Nothing else live is touched, but a later plain `apply` still turns review on, and plain `check` still reports the difference.
- **C: set `default-branch.json` to 0 approvals and no code-owner review.** Smallest change, but `github` mode then has no review rule in the file, and `/codeo:doctor`'s `ruleset-review` row would fail after an `apply` there.

**Answer:**
A — under committed `gate.mode: "local"`, have `tools/rulesets.sh` expect and apply 0 approvals and no code-owner review on `default branch` (keeping 1 approval + code-owner review under `github` mode), so a plain `apply` is safe and `check` passes. _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q7 — This plan's footprint overlaps #568 on `glob:docs/**` and `glob:tests/**`. How do the two proceed?

**Why it matters:** #568 (`feat/568-wire-single-engine-host-modes`, assignee kbajpai, step `init`, plan not finished) wires host modes into the container templates, `install.sh`, the host CLI and the docs. Its footprint claims all of `docs/**` and `tests/**`; it has changed no files yet. It does not list `scripts/gate.sh`, `tools/rulesets.sh` or the rulesets. The answer decides what the footprint's `sequenced:` line says and when this plan is implemented.
**Options:**
- **Proceed and coordinate (recommended).** Both claims are whole directories; this plan touches `tests/gate*`, `tests/rulesets.test.sh` and the gate passages of the docs. Whichever merges second resolves any conflict.
- **Sequence after #568.** No conflicts, but `main` stays unprotected until #568 has merged.
- **Re-scope.** Drop the documentation tasks here and do them after #568. The acceptance criteria require the mode-switching docs, so I do not recommend it.

**Answer:**
Proceed and coordinate — #566 touches gate/ruleset tests and gate doc passages only, and landing it ahead of #568 gets `main` protected sooner. _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

### Q8 — This plan's footprint overlaps #570 on `glob:changelog.d/**` and `glob:docs/troubleshooting.md`. How do the two proceed?

**Why it matters:** #570 (`fix/570-quiet-output-can-hide-real`, assignee kbajpai, step `init`, its plan waiting on its own Q6) makes a failed container start show its reason. It published its footprint after this plan was drafted and has changed no files yet. Each issue writes its own changelog fragment (`changelog.d/566.md` here), and this plan adds one `codeo/gate` entry to `docs/troubleshooting.md`, so a conflict is unlikely. The answer goes on the footprint's `sequenced:` line.
**Options:**
- **Proceed and coordinate (recommended).** Nothing in the plan changes; whichever merges second resolves any conflict in `docs/troubleshooting.md`.
- **Sequence after #570.** No conflict, but `main` stays unprotected until #570 has merged.
- **Re-scope.** Leave the troubleshooting entry out of this issue.

**Answer:**
Proceed and coordinate _(The engineer's words, given in the conversation on 2026-12-23 and copied here.)_

## Notes

- Later work, not filed: a `/codeo:doctor` `ruleset-gate` row that reports, without failing, whether the base branch requires `codeo/gate` under `gate.mode` `local` (Q5).
- Engine cue: none typed; `CODEO_REVIEW_DEFAULT` unset, so no agy review.
- No invariants document, no shared environment and no `wiki` module are configured: no invariants check, no lease marker, footprint `wiki: none`.
- Known limit, not a question: the gatekeeper posts the status with its own `gh` token, so the ruleset entry can carry no `integration_id`, and any account or app with write access to commit statuses can post `codeo/gate`. Closing that needs the dedicated GitHub App the issue puts out of scope; the docs task will state it.
- The `default-branch.json` review difference noted in the first round is now Q6, because the post-merge `apply` would act on it.
- Follows from Q1, not a question: with `codeo-gate` active the gate is the only way into `main`. A fork pull request (which the gate refuses) cannot be merged until its commits are pushed to a branch of this repository, and release pull requests must go through `codeo gate` too, so `.claude/skills/release/SKILL.md` no longer offers a plain GitHub merge. Both get documentation tasks.
- One pull request; shape will be a plan under `docs/plans/` (`2026-12-23-gate-commit-status-required-check-566.md`), with documentation tasks for `docs/gate.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `docs/troubleshooting.md` and `changelog.d/566.md`.

## Outcome

Plan: `docs/plans/2026-12-23-gate-commit-status-required-check-566.md`, approved by the engineer as drafted on 2026-12-23. Shape: an implementation plan of six tasks (with a short decision record) under `docs/plans/`; `docs/gate.md` stays the reference and Task 4 updates it.

**Decided.**
- A new `.github/rulesets/codeo-gate.json` requires `codeo/gate` on the default branch, with no bypass, not strict, no `integration_id` (Q1). The context is fixed (Q2).
- `tools/rulesets.sh` follows the committed `gate.mode`, including 0 approvals and no code-owner review on `default branch` under `local` (Q1, Q6).
- `--no-merge` never posts `success` (Q3). Only a refused `success` write stops a run (exit 4); descriptions are capped at 140 characters (Q4).
- `codeo gate queue` and `/codeo:doctor` do not change (Q5).
- The plan adds a bounded merge retry for the moment before GitHub counts the status, and an `error` status over `success` when a run stops before the merge.

**Rejected.** A mode-blind tool; adding the check to `default-branch.json`; a configurable context; `success` from `--no-merge`; a doctor row in this issue.

**Intake's open items** are all resolved by Q1-Q5.

**Documentation.** `docs/gate.md`, `docs/troubleshooting.md`, `docs/configuration.md`, `docs/handoff.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.claude/skills/release/SKILL.md`, `changelog.d/566.md`.

**Order after merge.** `codeo-gate` is applied only once the gatekeeper's installed codeo posts the status; applied earlier, it blocks every merge.

### Footprint

```
files:      scripts/gate.sh, tools/rulesets.sh, .github/rulesets/codeo-gate.json, tests/gate.test.sh, tests/fixtures/gate-lib.sh, tests/rulesets.test.sh, docs/gate.md, docs/troubleshooting.md, docs/configuration.md, docs/handoff.md, docs/release-checklist.md, CONTRIBUTING.md, .claude/skills/release/SKILL.md, changelog.d/566.md, docs/plans/2026-12-23-gate-commit-status-required-check-566.md
wiki:       none
exclusive:  none
sequenced:  beside #568 — glob:docs/**, glob:tests/** (Q7); beside #570 — glob:changelog.d/**, glob:docs/troubleshooting.md (Q8)
```

## Log

- 2026-12-23 — Q1-Q5 raised · cost: codeo 1.7.0 · 2m · fable-5-2 100k in + 804k cached / 11k out · time: model 1m49s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 1m54s · on linux-x86_64
- 2026-12-23 — Q1-Q5 answered, Q6-Q6 raised · cost: codeo 1.7.0 · 7m · fable-5-2 105k in + 924k cached / 11k out · sonnet-5-6 148k in + 726k cached / 8k out · time: model 2m46s · tools 0m10s · network 0m09s · engineer 4m22s · idle 0m00s · wall 7m27s · on linux-x86_64
- 2026-12-23 — Q6 answered; plan drafted, Q7-Q7 raised, awaiting approval · cost: codeo 1.7.0 · 11m · fable-5-2 105k in + 924k cached / 11k out · sonnet-5-6 199k in + 1.8M cached / 30k out · time: model 4m58s · tools 0m11s · network 0m11s · engineer 5m26s · idle 0m00s · wall 10m46s · on linux-x86_64
- 2026-12-23 — Q7 answered, plan approved and written; Q8-Q8 raised · cost: codeo 1.7.0 · 14m · fable-5-2 105k in + 924k cached / 11k out · sonnet-5-6 206k in + 3.4M cached / 36k out · time: model 5m36s · tools 0m26s · network 0m30s · engineer 7m31s · idle 0m00s · wall 14m03s · on linux-x86_64
- 2026-12-23 — planned: docs/plans/2026-12-23-gate-commit-status-required-check-566.md · cost: codeo 1.7.0 · 15m · fable-5-2 105k in + 924k cached / 11k out · sonnet-5-6 211k in + 4.1M cached / 39k out · time: model 5m52s · tools 0m26s · network 0m40s · engineer 7m44s · idle 0m00s · wall 14m42s · on linux-x86_64

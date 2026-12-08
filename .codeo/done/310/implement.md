# Issue #310 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/310 |
| Branch | `fix/310-apply-checked-rulesets-so-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. All four tasks of `docs/plans/2026-12-08-apply-checked-in-rulesets-310.md` ran; the live rulesets match the files. Nothing is open.

## Questions

None.

## Notes

- 2026-12-08 — Executed inline with `superpowers:executing-plans`: the tasks are shell commands against live settings, with no code to dispatch.

## Outcome

| | |
|---|---|
| Built | no repository file changed. `bash tools/rulesets.sh apply` (exit 0) updated the default-branch ruleset (id 25344511), `main-checks` and `release tags: owner only`, and created `issue branches: no force-push, no delete` |
| Build | no build command runs for the `shell` suite beyond `true`, which exited 0 |
| Documentation | none; the plan names no page |

**Task proofs.**
- Task 1: `bash tools/rulesets.sh check` exited 1 with the three expected lines before `apply`, and exited 0 with no output after it.
- Task 2: `bash scripts/doctor.sh | grep -E '^(ok|fail) ruleset-(review|bypass|branches):'` printed three `ok` lines: `ruleset-review: main requires 1 approving review(s), code-owner review on`, `ruleset-bypass: no actor bypasses main always or exempt`, `ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push`. Doctor printed no other `fail` row.
- Task 3: step 2 returned `true` (1 review required, `tests` and `qc-verdict` from integration 15368), step 3 printed `active`. Step 1 is Ruling 1.
- Task 4: `bash tests/run.sh` exited 1 on one case, Ruling 2.

**Deviations.**
- Ruling 1 (Task 3, step 1): the plan asserted `.current_user_can_bypass == "pull_request"`. GitHub reports that field as `"pull_requests_only"` (the field names a different vocabulary from `bypass_mode`), so the assertion printed `false`. The `bypass_actors` half of it was true: exactly role 5 in `pull_request` mode. I re-ran the same command with `"pull_requests_only"` and it printed `true`. Cost if wrong: none; the reading is the same fact in GitHub's word. The plan text was not edited.
- Ruling 2 (Task 4): `tests/manpage.test.sh` fails with `mandoc … .devcontainer/codeo.1:196:2: WARNING: skipping paragraph macro: PP empty`. `.devcontainer` is identical to `origin/main`, so it fails at the base, and the plan says such a failure is reported, not fixed. It is the fault #314 (`fix/314-remove-empty-pp-codeo-man`, in flight) removes. Cost if wrong: `/codeo:qc` will see the same red case until #314 merges.

**Criterion 3.** Not yet proved by a merge. The API reads the admin bypass as `pull_requests_only`; the merge of this branch at `/codeo:close` is the final proof. If it is refused, run the plan's Rollback first.

## Log

- 2026-12-08 — implemented: 4 of 4 tasks, rulesets applied live · cost: codeo 1.1.0 · 8m · sonnet-5-5 21k in + 934k cached / 3k out

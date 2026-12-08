# Issue #310 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/310 |
| Branch | `fix/310-apply-checked-rulesets-so-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Round 1 graded; the verdict is clear. Nothing is open.

## Questions

None.

## Notes

- 2026-12-08 — the diff against `origin/main` is the plan file and four dossier files; the change itself is to live repository settings, so the criteria were judged against the live state, read fresh in this pass.

## Outcome

### Round 1 — 2026-12-08

Graded base: 0cded90d491a89efcf5a0f5d62c68726da52443b

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 310` and `overlap.sh --outside 310`: no output, exit 0. `scope.sh origin/main HEAD`: `suite.shell=true` (the `.codeo/310/*` paths are unclassified). No environment, invariants file or overlay rules are configured, so there is no `#### Environment` block.

**Commands and output.**
- Build: the `shell` suite's build is `true`; exit 0.
- Suite: `bash tests/run.sh` exited 1 with one failing file, `manpage.test.sh`: `FAIL case_renders_when_a_renderer_exists: mandoc failed: … .devcontainer/codeo.1:196:2: WARNING: skipping paragraph macro: PP empty`. `.devcontainer` is identical to `origin/main`, so the failure is at the base.
- `bash tools/rulesets.sh check`: no output, exit 0.
- `bash scripts/doctor.sh`: exit 0; `ok` on ruleset, ruleset-base, ruleset-review (`main requires 1 approving review(s), code-owner review on`), ruleset-bypass (`no actor bypasses main always or exempt`), ruleset-branches (`chore/**, docs/**, feat/** and fix/** block deletion and force-push`), ruleset-tags and ruleset-claims; no `fail` row.
- `gh api repos/kbajpai/codeo/rulesets/25344511`: `current_user_can_bypass: "pull_requests_only"`, `bypass_actors` = RepositoryRole 5 in `pull_request` mode. `gh api repos/kbajpai/codeo/rules/branches/main`: the default-branch ruleset's `pull_request` rule has 1 review and code-owner review on; `main-checks` (26641826) has 0 reviews and no bypass actor.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `bash tools/rulesets.sh check` exits 0 | met | `check` exit 0, above |
| 2 | `/codeo:doctor` shows ruleset-review, ruleset-bypass and ruleset-branches as ✅ (exit 0) | met | `scripts/doctor.sh` exit 0 and the three `ok` rows, above |
| 3 | A pull request to main still merges for the owner through the pull-request bypass | met as far as it can be checked before the merge: the API reports the owner's bypass as `pull_requests_only` and `main-checks` requires no review to bypass; this branch's own merge at `/codeo:close` is the final proof (plan, Q3) | the `gh api` reads above |

**Documentation.** The plan says no page moves. Checked: `docs/release-checklist.md` (lines 6-11, 39-55) and `docs/handoff.md` (610-618) already describe the default-branch bypass in `pull_request` mode, `main-checks` with no bypass actor and the admin's `always` bypass of the issue-branch ruleset, which is what is now live. The claim stands.

**Independent review** (Opus, given the criteria only): no critical or important findings; assessment "Ready to merge: Yes". It confirmed the live state and that `main-checks.json`'s 0 reviews is correct, because main still needs 1 through the default-branch ruleset and a review rule nobody can bypass would stop every merge of the sole owner.

**Findings.**
- F1 — non-blocking, `/codeo:implement`'s: `tests/manpage.test.sh` fails on `.devcontainer/codeo.1:196`. Pre-existing at the base and outside this diff; #314 (`fix/314-remove-empty-pp-codeo-man`, in flight) removes it. It does not come from this change.
- F2 — non-blocking, `/codeo:plan`'s: the committed plan's Task 3 step 1 and the Q3 text in `plan.md` assert `current_user_can_bypass == "pull_request"`; GitHub returns `"pull_requests_only"`. Recorded as Ruling 1 in `implement.md`; the plan is a record and was not edited.
- F3 — non-blocking, `/codeo:plan`'s: the plan's last Review Focus bullet says Task 3 reads that the admin bypasses the issue-branches ruleset, but its step 3 checks only `enforcement == "active"`. The reviewer read the bypass itself and found role 5, `always`.
- F4 — non-blocking, `/codeo:implement`'s: the "Built" row of `implement.md` says `apply` updated `main-checks` and `release tags`; GitHub's `updated_at` on `main-checks` did not move, so those PUTs changed nothing. Harmless wording.

No issue was filed in this pass. None of the findings blocks the merge.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-08 — qc round 1: clear · cost: codeo 1.1.0 · 15m · opus-5-5 213k in + 1.1M cached / 9k out · sonnet-5-5 30k in + 319k cached / 330 out

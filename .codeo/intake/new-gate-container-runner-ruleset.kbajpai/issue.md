# Draft — issue (gate-container-runner-ruleset)

| | |
|---|---|
| Draft | `new-gate-container-runner-ruleset.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Round 1 of `/codeo:issue` Q&A. Problem restated and existing issues searched (no duplicates found; recent related work: #689 added `gate.appId`, #615 added commit-signing check/rulesets). Waiting on answers to Q1–Q2 before drafting the issue body for the step 6 review gate.

## Questions

### Q1 — What should happen to `shellcheck`'s `preflight` and any suite-runtime constraints when moving `containers`, `shellcheck`, and `tests` to `"runner": "container"`?

**Why it matters:** `shellcheck` in `.codeo/config.json` currently declares `"preflight": "bash tools/shellcheck.sh --check-host"`. `/codeo:doctor` only runs `preflight` for `runner: "host"` suites, and inside a container the pinned `shellcheck` comes from the devcontainer image rather than the host. Deciding whether to remove `preflight` (or keep it) and whether all three suites (`containers`, `shellcheck`, `tests`) must run cleanly under `codeo gate` with `runner: "container"` sets the acceptance criteria.
**Options:** drop `shellcheck.preflight` and require all 3 suites to pass under `runner: "container"` · keep `shellcheck.preflight` · other.

**Answer:**

### Q2 — For `.github/rulesets/default-branch.json`, should we only add `required_signatures` or also sync the other live ruleset fields?

**Why it matters:** Live ruleset `25344511` (`default branch: PR only, no force-push, no delete`) now has `{"type": "required_signatures"}`, plus `require_extra_approval_for_unattributed_changes: true` and `allowed_merge_methods: ["merge", "squash", "rebase"]` that are not yet in `.github/rulesets/default-branch.json`. Knowing whether this issue should only add `required_signatures` or bring the whole JSON file into parity with live ruleset `25344511` defines the exact scope.
**Options:** add `required_signatures` only · sync all live fields of ruleset `25344511` · split ruleset sync into a separate issue.

**Answer:**

## Notes

- Triggered while clearing `/codeo:doctor --run-probes` warnings on `spark.lan` after #698 set `gate.appId: 6418965`.
- Live GitHub ruleset `25344511` was updated to include `{"type": "required_signatures"}` on 2026-12-27; `commit-signing` now reports ✅.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-27 — Q1-Q2 raised · cost: codeo 1.13.0 · 1m · gemini-4-neon-high 21k in + 699k cached / 3k out

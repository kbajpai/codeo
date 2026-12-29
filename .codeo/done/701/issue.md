# Issue #701 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Updated | 2026-12-27 |

## Where this stands

Filed as #701 (`https://github.com/kbajpai/codeo/issues/701`) after engineer approval at the step 6 review gate. Waiting for `/codeo:triage` (to mark Ready on the board) and `/codeo:init #701`.

## Questions

### Q1 — What should happen to `shellcheck`'s `preflight` and any suite-runtime constraints when moving `containers`, `shellcheck`, and `tests` to `"runner": "container"`?

**Why it matters:** `shellcheck` in `.codeo/config.json` currently declares `"preflight": "bash tools/shellcheck.sh --check-host"`. `/codeo:doctor` only runs `preflight` for `runner: "host"` suites, and inside a container the pinned `shellcheck` comes from the devcontainer image rather than the host. Deciding whether to remove `preflight` (or keep it) and whether all three suites (`containers`, `shellcheck`, `tests`) must run cleanly under `codeo gate` with `runner: "container"` sets the acceptance criteria.
**Options:** drop `shellcheck.preflight` and require all 3 suites to pass under `runner: "container"` · keep `shellcheck.preflight` · other.

**Answer:**
Engineer said "Go with your picks": drop `shellcheck.preflight` and require all three suites (`containers`, `shellcheck`, `tests`) to run and pass under `"runner": "container"`.

### Q2 — For `.github/rulesets/default-branch.json`, should we only add `required_signatures` or also sync the other live ruleset fields?

**Why it matters:** Live ruleset `25344511` (`default branch: PR only, no force-push, no delete`) now has `{"type": "required_signatures"}`, plus `require_extra_approval_for_unattributed_changes: true` and `allowed_merge_methods: ["merge", "squash", "rebase"]` that are not yet in `.github/rulesets/default-branch.json`. Knowing whether this issue should only add `required_signatures` or bring the whole JSON file into parity with live ruleset `25344511` defines the exact scope.
**Options:** add `required_signatures` only · sync all live fields of ruleset `25344511` · split ruleset sync into a separate issue.

**Answer:**
Engineer said "Go with your picks": sync all live fields of ruleset `25344511` (`required_signatures`, `require_extra_approval_for_unattributed_changes: true`, and `allowed_merge_methods: ["merge", "squash", "rebase"]`) into `.github/rulesets/default-branch.json`.

## Notes

- Triggered while clearing `/codeo:doctor --run-probes` warnings on `spark.lan` after #698 set `gate.appId: 6418965`.
- Live GitHub ruleset `25344511` was updated to include `{"type": "required_signatures"}` on 2026-12-27; `commit-signing` now reports ✅.

## Outcome

- **Issue:** https://github.com/kbajpai/codeo/issues/701 (#701)
- **Title:** `chore(gate): run Linux suites in container runner and sync default-branch ruleset`
- **Labels:** `chore`, `priority: medium`
- **Summary:** Move the `containers`, `shellcheck`, and `tests` suites in `.codeo/config.json` from `"runner": "host"` to `"runner": "container"` (removing `shellcheck.preflight`) to clear the `gate.appId` + `runner: "host"` doctor warning, and sync `.github/rulesets/default-branch.json` with live GitHub ruleset `25344511` (`required_signatures`, `require_extra_approval_for_unattributed_changes: true`, and `allowed_merge_methods`).

## Log

- 2026-12-27 — Q1-Q2 raised · cost: codeo 1.13.0 · 1m · gemini-4-neon-high 21k in + 699k cached / 3k out
- 2026-12-27 — Q1-Q2 answered, draft prepared for review gate · cost: codeo 1.13.0 · 2m · gemini-4-neon-high 33k in + 1.3M cached / 7k out
- 2026-12-27 — filed #701 · cost: codeo 1.13.0 · 3m · gemini-4-neon-high 44k in + 1.9M cached / 13k out

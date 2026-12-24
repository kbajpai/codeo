# Issue #579 — implement

## Changes

- `scripts/gate.sh`:
  - In `gate_cleanup`, before overwriting `success` with `error` on a non-zero exit (including a signal during `merge_pr`), check `gh pr view <pr> --repo <repo> --json state --jq .state`; when `MERGED`, preserve the `success` commit status instead of writing `error`.
  - Add `gate_status_perm_error` to detect permanent token/permission/scope rejections (`HTTP 401`, `HTTP 403`, `HTTP 404`, `Resource not accessible`, `forbidden`, `unauthorized`, `not found`, `must have push access`, `insufficient scope`).
  - In `run_pr`, fail fast with exit `4` (`EX_INFRA`) and `stopping before gates` when the initial `pending` commit status write fails with a permanent permission error; retain warning-only behavior for transient failures (e.g. HTTP 502).
- `tools/rulesets.sh`:
  - Normalize `required_status_checks` with `norm_checks` (projecting `{context, integration_id: (.integration_id // null)}` sorted by `context`) and compare exact normalized equality in `rule_ok` for `required_status_checks` so pinned non-null `integration_id` values or extra contexts on `codeo-gate` are detected.
- `docs/gate.md`:
  - Document permission fail-fast on initial `pending`, `MERGED` preservation on `gate_cleanup`, and `rulesets.sh check` strictness for `required_status_checks`.
- `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`, `tests/rulesets.test.sh`:
  - Add stub support (`merge-lands-before-block`, custom `status-fail-<state>` text) and regression tests covering transient vs permission `pending` errors, signal during a merge that already landed, and `rulesets.sh check` rejecting pinned `integration_id` or extra contexts.
- `changelog.d/579.md`: changelog fragment.

## Verification

- `bash tools/shellcheck.sh` — pass (exit 0)
- `bash tests/rulesets.test.sh` — pass (all cases passed)
- `GATE_ONLY=pending bash tests/gate.test.sh` — pass (all cases passed)
- `GATE_ONLY=signal bash tests/gate.test.sh` — pass (all cases passed)
- `GATE_ONLY=hangup bash tests/gate.test.sh` — pass (all cases passed)

## Outcome

implement: complete

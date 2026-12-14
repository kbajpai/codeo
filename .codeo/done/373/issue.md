# Issue #373 — issue

## Questions

None open: the engineer supplied a complete draft with requirements, acceptance criteria and scope.

## Notes

Working title: exit 14 discards denied_actions and stderr
Proposed: labels bug, agy; priority per rubric (shown at the gate). No Issue Types in this repository.

## Draft

### Description

When `agy` exits `0` without a valid `structured_output`, `scripts/review.sh` exits `14` (`unusable output`), prints only a hardcoded message (`agy answered, but not with the expected document (summary and findings, pages, a map or files, as the point asks)`), and deletes both `out_file` and `err_file` in `cleanup`.

Because neither `agy`'s JSON fields (such as `denied_actions` or empty `response`) nor `agy`'s stderr diagnostic (such as `jetski: no output produced — a tool required the "command" permission...`) are surfaced or retained, engineers and agents cannot diagnose why exit 14 happened without re-running `agy` manually outside `review.sh`.

### Motivation / Context

Recorded as a triage note after repeated exit 14 failures on #336 and #344 (2026-12-11): `review.sh` discarded the raw answer and stderr, making it impossible to tell whether `agy`'s output schema changed in 1.5.30 or something else broke. In reality, `agy` had explicitly written both `"denied_actions"` on stdout and the exact cause on stderr, and `review.sh` threw both away.

### Key Requirements

- When `agy` produces unusable output (exit 14), `scripts/review.sh` should inspect stdout and stderr for actionable causes (specifically non-empty `.denied_actions` and/or stderr diagnostics when `response` is empty) and include that reason in the `codeo: agy not run: ...` stderr line.
- On exit 14, `scripts/review.sh` should keep a redacted diagnostic log of the unusable output (stdout and stderr, redacted for secrets/tokens and sensitive paths, and bounded in size) and print its path in the error message so the failure can be inspected afterward without re-running `agy`.
- Redaction must follow the repository's existing secret-redaction standards and must not leak OAuth tokens, bearer/API tokens, or credentials.
- Normal successful runs (`exit 0`) and other clean endings must not leave extra log files behind.

### Acceptance Criteria

- [ ] When `agy` exits `0` with no `structured_output` and non-empty `.denied_actions` (e.g. `Bash`), `scripts/review.sh` reports the denied action(s) in its stderr error message instead of only the generic unusable-output sentence.
- [ ] On exit 14, `scripts/review.sh` preserves a redacted diagnostic log of `agy`'s unusable stdout/stderr and prints the log path on stderr.
- [ ] Tokens/secrets appearing in `agy`'s unusable stdout or stderr are redacted before being written to the diagnostic log and before appearing in stderr detail text.
- [ ] Successful runs leave no diagnostic log behind.
- [ ] `tests/review.test.sh` covers the `denied_actions` case, the diagnostic log creation and path reporting on exit 14, redaction of secrets in the log, and absence of logs on success.
- [ ] `docs/review-engine.md` and `docs/troubleshooting.md` document the exit-14 diagnostic log and auto-denied tool behavior.

### Out of Scope

- Fixing why `agy` attempts shell commands during review runs (tracked in the companion issue).
- Logging raw output on successful runs.

### Reference

- `scripts/review.sh` (`agy_failure_cause`, `agy_failure_detail`, `cleanup`, lines 298–336, 391–407, 646–659)
- `tests/review.test.sh`
- `docs/review-engine.md`, `docs/troubleshooting.md`
- `.codeo/done/336/plan.md` (line 55), `.codeo/done/344/plan.md` (line 179)

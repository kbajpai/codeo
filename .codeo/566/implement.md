# Issue #566 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/566 |
| Branch | `feat/566-enforce-local-codeo-gate-results` |
| Updated | 2026-12-23 |

## Where this stands

All six tasks are implemented, reviewed and pushed; the build passes. Next: `/codeo:qc`.

## Questions

### Q1 — Overlap with #568 (`feat/568-wire-single-engine-host-modes`, kbajpai, step `plan`) on `docs/plans/2026-12-23-gate-commit-status-required-check-566.md`: how do the two proceed?

**Why it matters:** decides whether implementation starts now. #568 claims `docs/**`, which covers this plan file; its branch does not change the file.
**Options:** proceed and coordinate · sequence after #568 · re-scope.

**Answer:**
Proceed and coordinate _(Chosen by the engineer with the question tool on 2026-12-23.)_

## Notes

- Later work, not filed: a signal during a `gh pr merge` that then succeeds posts `error` "not merged" on an already merged head; no test covers it.

## Outcome

All six plan tasks, on `feat/566-enforce-local-codeo-gate-results`.

**Built.**
- `scripts/gate.sh` posts `codeo/gate` (`pending`, `failure`, `error`, `success`); a refused `success` write stops the run with exit 4; a merge GitHub refuses before counting the status is retried.
- `.github/rulesets/codeo-gate.json`; `tools/rulesets.sh` follows `gate.mode`.
- `changelog.d/566.md`; tests in `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`, `tests/rulesets.test.sh`.

**Documentation changed.** `docs/gate.md`, `docs/troubleshooting.md`, `docs/configuration.md`, `docs/handoff.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.claude/skills/release/SKILL.md`.

**Build.** The `shell` suite's build command is `true`: passed.

**Deviations from the plan.**
- Found in review and added: a signal during the `success` write, and `HUP`, no longer leave `success` behind.
- Added in review: `apply` writes `codeo-gate` first under `local` and last under `github`, and stops at the first failed write; an unreadable or empty config or ruleset file exits 1.
- The runbook gained a "Turning codeo-gate on" section after the publish steps, and hand `gh api` commands for first setup under `local`. Those commands have not been run against GitHub.
- Tasks 4 and 5 ran the documentation tests instead of the whole suite.

**Test evidence.** The four acceptance commands exited 0 on `73e5c14`. The later `a84e297` (wording, and assertions in one `tests/gate.test.sh` case) ran only that case, shellcheck and the documentation tests.

No deployment: no shared environment is configured.

## Log

- 2026-12-23 — implemented: 6 tasks, build ok · cost: codeo 1.7.0 · 321m · sonnet-5-6 2.5M in + 37.2M cached / 186k out · time: model 266m46s · tools 0m07s · network 0m49s · engineer 53m37s · idle 0m00s · wall 321m19s · on linux-x86_64

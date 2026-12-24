# Issue #579 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/579 |
| Branch | `fix/579-harden-codeo-gate-status-cleanup` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized on `fix/579-harden-codeo-gate-status-cleanup`, cut from `main` at `70ff944f5344e5a7e5b267beaca835860dca473d`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — started unattended overnight per engineer's `/goal` instruction to finish all Ready issues.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/579 — Harden codeo/gate status cleanup, permission fail-fast, and rulesets.sh check strictness (#566 follow-ups) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/579-harden-codeo-gate-status-cleanup` off `main` at `70ff944f5344e5a7e5b267beaca835860dca473d` |
| Board | Ready → In progress |

**Problem.** Three follow-up defects from #566: (1) a signal during a succeeding `gh pr merge` posts `error` "not merged" on an already-merged head; (2) `tools/rulesets.sh check` accepts extra live keys/elements on `codeo-gate`; (3) a token lacking commit-status write permission only warns at `pending` and fails after running all gates.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A signal (`HUP`/`INT`/`TERM`) arriving during `merge_pr()` after the PR has already merged on GitHub does not post `codeo/gate` `error` ("not merged") onto the merged head SHA; a test in `tests/gate.test.sh` proves both the landed-merge and unmerged-signal cases.
- [ ] `tools/rulesets.sh check` fails when the live `codeo-gate` ruleset pins a non-null `integration_id` on `codeo/gate` or requires an extra status check context not in `.github/rulesets/codeo-gate.json`; covered by `tests/rulesets.test.sh`.
- [ ] `codeo gate run` / `next` / `watch` stops with exit 4 before running the test suites when the initial `pending` `codeo/gate` write is refused for lack of permission, and `--dry-run` still makes no status writes; covered by `tests/gate.test.sh`.
- [ ] `docs/gate.md` matches the updated behaviour if any documented detail changes.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** Adding a `/codeo:doctor` `ruleset-gate` check row; changing `covers()` for unrelated server-added metadata keys; rewriting `codeo gate` progress or phase status descriptions (#578).

**Open at intake.** Fail-fast error-class filtering on `pending`; whether strict status-check matching applies to `main-checks` too.

## Log

- 2026-12-23 — initialized: branch fix/579-harden-codeo-gate-status-cleanup off main at 70ff944f5344e5a7e5b267beaca835860dca473d · cost: unavailable · time: unavailable

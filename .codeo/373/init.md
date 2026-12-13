# Issue #373 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/373-review-sh-surface-cause-exit` cut off `main` at `508162f19444ad90cccc09caeb9152d8c69843bd`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 — review.sh: surface the cause of exit 14 and keep a redacted diagnostic log |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/373-review-sh-surface-cause-exit` off `main` at `508162f` |
| Board | Ready → In progress |

**Problem.** When `agy` exits 0 without a valid `structured_output`, `scripts/review.sh` exits 14 (unusable output), prints only a hardcoded sentence, and deletes both `out_file` and `err_file` in `cleanup`. agy's own explanation (a non-empty `denied_actions` on stdout, or a stderr diagnostic such as `jetski: no output produced — a tool required the "command" permission...`) is thrown away, so exit 14 cannot be diagnosed without re-running agy by hand (seen on #336 and #344). On exit 14 `review.sh` should put the cause (denied actions, stderr diagnostic when `response` is empty) in the `codeo: agy not run: ...` line, and keep a redacted, size-bounded diagnostic log of stdout and stderr whose path it prints, following the repository's existing redaction standards so no OAuth, bearer or API tokens or credentials leak. Successful runs and other clean endings must leave no log behind.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] When `agy` exits `0` with no `structured_output` and non-empty `.denied_actions` (e.g. `Bash`), `scripts/review.sh` reports the denied action(s) in its stderr error message instead of only the generic unusable-output sentence.
- [ ] On exit 14, `scripts/review.sh` preserves a redacted diagnostic log of `agy`'s unusable stdout/stderr and prints the log path on stderr.
- [ ] Tokens/secrets appearing in `agy`'s unusable stdout or stderr are redacted before being written to the diagnostic log and before appearing in stderr detail text.
- [ ] Successful runs leave no diagnostic log behind.
- [ ] `tests/review.test.sh` covers the `denied_actions` case, the diagnostic log creation and path reporting on exit 14, redaction of secrets in the log, and absence of logs on success.
- [ ] `docs/review-engine.md` and `docs/troubleshooting.md` document the exit-14 diagnostic log and auto-denied tool behavior.

**Out of scope.** Fixing why `agy` attempts shell commands during review runs (tracked in #372). Logging raw output on successful runs.

**Open at intake.** None. Related: #372 (root cause) and #371 (redaction), which the plan should check for overlap with the redaction work.

## Log

- 2026-12-13 — initialized: branch feat/373-review-sh-surface-cause-exit off main at 508162f19444ad90cccc09caeb9152d8c69843bd · cost: codeo 1.1.1 · 0m · sonnet-5-5 22k in + 242k cached / 3k out · time:  · time: model 0m16s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m23s · on linux-x86_64

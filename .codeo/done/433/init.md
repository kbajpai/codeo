# Issue #433 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/433 |
| Branch | `fix/433-redact-generic-credential-forms-api` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `fix/433-redact-generic-credential-forms-api` cut off `main` at `6d7dad7a456ec3264dcbac334114c1dcd267d034`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/433 — Redact generic credential forms (api_key, password, Cookie, client_secret, code=) in the review.sh exit-14 log |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/433-redact-generic-credential-forms-api` off `main` at `6d7dad7` |
| Board | Ready → In progress |

**Problem.** The exit-14 diagnostic log written by `scripts/review.sh` (added by #373) holds agy's stdout and stderr, and `redact_text` (via `redact_credentials`, copied from `codeo-track.sh`) leaves generic credential forms unchanged: `api_key=…`, `x-api-key: …`, `password=…`, `Cookie: …`, `"client_secret":"…"` and a URL's `code=` parameter. Only `token`-named values, Bearer and Authorization values, `ghp_`-family tokens, URL credentials, 40+ hex strings and four Google forms are caught. The forms must be redacted in the log and in the stderr detail, while the rule set stays one piece of logic shared with `codeo-track.sh` (parity test, #387) and redaction stays on the safe side.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each of the six forms above comes out redacted from `redact_text`.
- [ ] A test per form fails if its rule is removed.
- [ ] The parity test between `review.sh` and `codeo-track.sh` still passes, and the templates are restamped where the repository requires it.
- [ ] `docs/review-engine.md` and `docs/troubleshooting.md` list what is redacted, matching the code.

**Out of scope.** Over-redaction of a whole `Authorization` line in agy's JSON output (accepted as safe); BSD sed behaviour of the escape (its own issue).

**Open at intake.** None. Related: #373, #387, #371; surfaced by `/codeo:triage` run 4, Q1, from `.codeo/done/373/qc.md` F1.

## Log

- 2026-12-17 — initialized: branch fix/433-redact-generic-credential-forms-api off main at 6d7dad7a456ec3264dcbac334114c1dcd267d034 · cost: codeo 1.3.0 · 0m · sonnet-5-5 22k in + 248k cached / 2k out · time: model 0m12s · tools 0m00s · network 0m12s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64

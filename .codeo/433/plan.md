# Issue #433 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/433 |
| Branch | `fix/433-redact-generic-credential-forms-api` |
| Updated | 2026-12-17 |

## Where this stands

Round 1. Q1-Q4 are answered (shared function; the families plus the `secret_key` forms; no floor and no prose exemption, `Cookie` to end of line, `}` and `]` stop a value; `code` in a URL query only). The plan is drafted in `.codeo/433/plan-draft.md` and waits for the engineer's approval; nothing is open in this file.

What the exploration found:

- `redact_text` (`scripts/review.sh:379`) pipes through `redact_credentials` (`scripts/review.sh:361`), then four Google rules, then the home-directory rewrite. `unusable_detail` and `log_stream` both call `redact_text`, so one change covers the stderr detail and the log.
- `redact_credentials` is a byte-for-byte copy of the function in `.devcontainer/codeo-track.sh:208` and `templates/containers/.devcontainer/codeo-track.sh:208`; `review_redaction_keeps_the_codeo_track_rules` (`tests/review.test.sh:2053`) compares the three bodies. The Google rules sit outside it, in `redact_text` only, and the parity test does not see them.
- In `codeo-track.sh` the function redacts the ` (gh: <cause>)` text of a tracking comment (`gh_cause`), tested row by row in `cause_redacts_every_credential_form` (`tests/track.test.sh:797`). The review side has `run_unusable_output_redacts_every_credential_form` (`tests/review.test.sh:1847`).
- A changed template needs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` (`CONTRIBUTING.md:9`); `tests/template-manifest.test.sh` and `tests/containers.test.sh` fail otherwise.
- The redaction is listed in one sentence of `docs/review-engine.md` (line 218) and not listed in `docs/troubleshooting.md` (its unusable-output entry says only "a redacted … file"); `tests/review-docs.test.sh` checks both passages. The entry for this issue is `changelog.d/433.md`.
- The rules are POSIX ERE for GNU and BSD `sed -E`: no `\b`, no `I` flag, every keyword spelled as `[Aa][Pp]…`.
- Other workflows in flight (#403, #421, #451, #452) are all at `init` with no footprint and no changed files, so there is nothing to compare yet; the check runs again when the footprint is written.

## Questions

### Q1 — Do the new rules go into the shared `redact_credentials`, or into `redact_text` only?

**Why it matters:** it decides which files the plan changes and whether the tracking comment's cause text changes too.

- **Shared (`redact_credentials`, three copies).** The same rules then also redact the ` (gh: <cause>)` text `codeo-track.sh` prints. The plan changes `scripts/review.sh`, `.devcontainer/codeo-track.sh` and its template, restamps the template (revision and `templates/containers.manifest`), and adds rows to both `tests/review.test.sh` and `tests/track.test.sh`. A `gh` message such as `password: incorrect` in a tracking comment would then read `password: <redacted>` (see Q3).
- **Review only (`redact_text`, beside the Google rules).** One file of code changes, no template restamp, the tracker's text stays as it is. The parity test still passes, but only because it does not look at `redact_text`; the "shared rule set" would then cover less than the review log does.

The issue's requirement "the shared rule set stays one piece of logic" and its criterion on restamping point at the shared function, and that is what I recommend.

**Options:** shared `redact_credentials` (recommended) · `redact_text` only.

**Answer:**
Shared redact_credentials (all three copies + template restamp).

### Q2 — Exactly the six named forms, or the families they belong to?

**Why it matters:** it sets the list of keywords in the rules, the number of test rows (the issue asks for one test per form that fails when its rule is removed), and the sentence the two pages carry. The issue says a missed form is worse than an over-redacted one, which argues for the families; each extra keyword is also one more word that can hide harmless text.

- **The six only:** `api_key`, `x-api-key`, `password`, `Cookie`, `client_secret`, and a URL's `code=`.
- **The families (recommended).** Keywords in any letter case, each matched as the end of a name so a prefix is covered (`OPENAI_API_KEY`, `db_password`, `client_secret`):
  - `api_key`, `api-key`, `apikey` (covers `x-api-key`);
  - `password`, `passwd`;
  - `secret` (covers `client_secret`, `secret_key` is not covered because the value follows `key`; `secret` followed directly by a separator is);
  - `Cookie` and `Set-Cookie` headers;
  - URL query parameters `code`, and with it `access_token`, `refresh_token`, `id_token`, `client_secret`, `password`, `api_key` and `key` when they follow `?` or `&`.
- **Something else:** name the keywords to add or drop.

Not proposed either way: a bare `key`, `auth`, `session` or `sig` outside a URL query, because each occurs in ordinary output (`key: value`, `session: started`).

**Options:** the six only · the families as listed (recommended) · your own list.

**Answer:**
The families as listed, plus secret_key / secret-key / secret_access_key (so AWS_SECRET_ACCESS_KEY and STRIPE_SECRET_KEY are covered without redacting bare key). (Drop the extra clause if you want the planner's exact list.)

### Q3 — What counts as a value after `api_key`, `password` and `secret`?

**Why it matters:** it decides whether short secrets are caught and whether plain sentences are redacted, and it fixes the expected text of every test row.

The existing `token` rule needs 20 or more token characters, so it leaves prose alone. `password=hunter2hunter2` is 14 characters and a real password can be shorter, so a floor would miss the issue's own example unless it is set low.

- **No floor, no prose exemption (recommended).** After the keyword, an optional quote, then `=` or `:` (spaces allowed around it), an optional quote, then everything up to the next space, quote, `&`, `,` or `;` is replaced by `<redacted>`; the name, the separator and the quotes are kept (`"client_secret":"<redacted>"`). A sentence such as `password: incorrect` becomes `password: <redacted>`; `password is wrong` and `enter your password` stay, because no `=` or `:` follows the keyword. A `Cookie:` or `Set-Cookie:` header loses everything after the colon to the end of the line, as `Authorization:` does today, since a cookie line holds several `name=value` pairs.
- **A floor of 8 characters.** `password: incorrect` (9 characters) is still redacted, `password: no` is kept, and a secret shorter than 8 characters is printed.
- **A prose exemption like the `Authorization` rule's** (three or more lowercase words are kept). More rule text in three copies, and #387 needed a second round to get that exemption right.

**Options:** no floor, no exemption (recommended) · a floor of 8 · a prose exemption.

**Answer:**
No floor, no prose exemption; Cookie: and Set-Cookie: redact to end of line. Include } / ] in the value stop characters so unquoted JSON stays intact.

### Q4 — Is `code` redacted only as a URL query parameter?

**Why it matters:** `code` is the one keyword of the six that is an everyday word. agy's JSON and error text carry `"code": 404`, `exit code: 1` and `code=ENOENT`; a rule that treats `code` like `password` would redact all of them and make the log harder to read, while a rule tied to `?` or `&` misses an authorization code that appears outside a URL (for example `"code":"4/0Af…"` in a JSON body).

- **URL query only (recommended).** `code=` is matched only directly after `?` or `&`, and its value runs to the next `&`, `#`, space or quote: `https://x.com/cb?code=<redacted>&state=1`. `"code": 404` and `exit code: 1` stay.
- **Everywhere, like the other keywords.** `"code":"4/0Af…"` is caught, and so is every status and error code.
- **URL query, plus a quoted JSON string value of 20 or more characters after `"code"`.** Catches a long authorization code in JSON, leaves numbers and short codes; one more rule to keep in three copies.

**Options:** URL query only (recommended) · everywhere · URL query plus long JSON string values.

**Answer:**
URL query only (?code= / &code=).

## Notes

- 2026-12-17 — Q1-Q4 were answered by the engineer in the session chat; the answers above are their words, transcribed verbatim by the skill. Q2's parenthesis offered a choice; the extended list (adding `secret_key`, `secret-key`, `secret_access_key`) is taken, since it is the engineer's stated list and the parenthesis only says it may be dropped.
- Shape, once the questions close: one implementation plan under `docs/plans/`, no separate reference document (a bug fix; the reasoning stays in the plan and here). One pull request.
- Documentation the change moves, whatever the answers: the redaction sentence in `docs/review-engine.md` ("The exit-14 line and its log"), the unusable-output entry in `docs/troubleshooting.md` (which gains the list), and `changelog.d/433.md`. With Q1 answered "shared", the comment above each copy of `redact_credentials` too.

## Outcome

**Plan:** `docs/plans/2026-12-17-redact-generic-credential-forms-433.md` (unstaged, approved by the engineer). **Shape:** an implementation plan under `docs/plans/`, no reference document: a bug fix, four tasks (failing rows; the rules in three copies plus restamp and a remove-each-rule check; documentation and changelog fragment; shellcheck and the whole suite).

**Decisions.** Q1: the rules go into the shared `redact_credentials`, all three copies, template restamped (so the tracking comment's cause text is redacted too). Q2: the families plus `secret_key`/`secret-key`/`secret_access_key`; bare `key` is not redacted. Q3: no floor, no prose exemption; `Cookie:`/`Set-Cookie:` to end of line; `}` and `]` stop a value. Q4: `code` only in a URL query. **Options rejected:** `redact_text` only (leaves the shared rule set covering less than the log); the six forms only; a floor of 8 or a prose exemption; `code` everywhere, or long JSON string values after `"code"`. **Accepted limits:** a quoted value holding a space stops at the space; a `code` in a JSON body is not caught.

**Documentation the plan changes:** `docs/review-engine.md` (the redaction sentence), `docs/troubleshooting.md` (the unusable-output entry and the tracking-comment cause entry), `changelog.d/433.md`; `tests/review-docs.test.sh` asserts the pages. No wiki module. No intake question was resolved here, no `/codeo:issue` was filed, and the optional `engineering` skills were not used.

### Footprint

```
files:      scripts/review.sh, .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/review.test.sh, tests/track.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, docs/plans/2026-12-17-redact-generic-credential-forms-433.md, changelog.d/433.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-17 — Q1-Q4 raised · cost: codeo 1.3.0 · 1m · fable-5-2 95k in + 605k cached / 8k out · time: model 1m19s · tools 0m02s · network 0m06s · engineer 0m00s · idle 0m00s · wall 1m27s · on linux-x86_64
- 2026-12-17 — Q1-Q4 answered; draft presented for approval (plan-draft.md) · cost: codeo 1.3.0 · 17m · fable-5-2 100k in + 840k cached / 8k out · sonnet-5-5 117k in + 397k cached / 21k out · time: model 3m51s · tools 0m03s · network 0m09s · engineer 12m59s · idle 0m00s · wall 17m02s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-redact-generic-credential-forms-433.md · cost: codeo 1.3.0 · 21m · fable-5-2 100k in + 840k cached / 8k out · sonnet-5-5 126k in + 681k cached / 23k out · time: model 4m12s · tools 0m03s · network 0m17s · engineer 16m20s · idle 0m00s · wall 20m52s · on linux-x86_64

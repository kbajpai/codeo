# Issue #433 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/433 |
| Branch | `fix/433-redact-generic-credential-forms-api` |
| Updated | 2026-12-17 |

## Where this stands

Round 4, after a send-back from `/codeo:qc` (`qc.md` round 4: F16 blocking, the plan's). No question was needed: the fix is a change to the rule text, verified against round 3's rules on 171 lines and on the real tests in a scratch worktree. The redrafted plan, with Tasks 13-16, is in `.codeo/433/plan-draft.md` and waits for the engineer's approval; nothing is open in this file.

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

### Q5 — A value that opens with a quote: redact up to the closing quote?

QC round 1's F2: the value after `password`, `api_key` or `secret` stops at a space, `,`, `;`, `&`, `}` or `]` even inside quotes, so `"password":"ab,cd;ef&gh"` prints `"password":"<redacted>,cd;ef&gh"`. Q3 set those stop characters for the unquoted case; it did not say what a quoted value does.

**Why it matters:** it decides whether rule 6 becomes two cases (quoted and unquoted) with new rows for each, or stays one case whose limits the documentation must list in full. It also removes or keeps the "quoted value with a space" limit the first round accepted.

- **To the closing quote (recommended).** When the value opens with `"` or `'`, everything up to the next quote of the same kind is replaced: `"password":"ab,cd;ef&gh"` gives `"password":"<redacted>"`, `password: "my long pass"` gives `password: "<redacted>"`. A quoted value with no closing quote on the line is redacted to the end of the line. An unquoted value is handled as Q6 decides.
- **Keep one case.** No rule change; `docs/review-engine.md` lists every character a value stops at, and the tails stay visible.

**Options:** to the closing quote (recommended) · keep one case and document it.

**Answer:**
To the closing quote (separate `"` and `'` cases, keeping empty `""`/`''` as-is; unclosed quote to end of line).

### Q6 — An unquoted value: where does it stop?

Same finding (F2), the unquoted half: `password=p@ss;word` prints `password=<redacted>;word`. Your Q3 answer added `}` and `]` so that unquoted JSON such as `{"a":{"password":hunter2},"b":1}` keeps its braces. Every stop character is also a character a real password may hold, so each one trades readable output for a possible leaked tail.

**Why it matters:** it fixes the character class of the unquoted case and the expected text of its rows, and it decides whether the `json-unquoted` rows from round 1 keep their exact-line assertion.

- **Stop only at a space, a quote or `&` (recommended).** `password=p@ss;word` and `password=ab,cd` are redacted whole; `&` stays so that `?password=x&state=1` keeps `&state=1`. The cost: `{"a":{"password":hunter2},"b":1}` becomes `{"a":{"password":<redacted>`, because `}` no longer stops the value. That input is not valid JSON (an unquoted string), so it should be rare; with Q5's answer, valid JSON has its values in quotes and keeps its shape.
- **Keep Q3's set** (space, quotes, `,`, `;`, `&`, `}`, `]`). Unquoted JSON-like text keeps its shape, and a tail after `,` or `;` in an unquoted secret stays visible; the documentation lists the characters.
- **Keep Q3's set and add `)`** so that `agy denied: Bash (export PASSWORD=hunter2), Bash (ls)` keeps its parenthesis (F5); one more character a secret can leak after.

**Options:** space, quote or `&` only (recommended) · keep Q3's set · keep Q3's set plus `)`.

**Answer:**
Space, quote, or `&` only.

### Q7 — JSON-escaped forms (`\"client_secret\":\"…\"`): in this change, or their own issue?

QC round 1's F4 (non-blocking): `{"response":"{\"client_secret\":\"GOCSPX-ZZ\"}"}` is printed unchanged, because the quote between the name and the `:` is written `\"`. The log's `== stdout ==` section is agy's JSON, whose `response` string is where escaped JSON would appear. The existing rules (`token`, `Authorization`) have the same limit, and `docs/review-engine.md` already says a token inside JSON-escaped text can remain.

**Why it matters:** in this change it adds an optional backslash before each quote in rule 6 (and, to be consistent, the Cookie rule), rows for the escaped forms, and a line in the docs; the rule text grows in three copies. As its own issue, this plan stays at the three blocking findings, the limit stays documented, and I record a later-work line for `/codeo:issue` (the role check allows that call only where the project permits it).

- **In this change, for the new rules only (recommended).** Rule 6 accepts `\"` where it accepts `"`, and a value opened by `\"` runs to the next `\"`. The existing `token` and `Authorization` rules are not touched (they are outside this issue).
- **Its own issue.** Nothing here; the documented limit stands.

**Options:** in this change, new rules only (recommended) · its own issue.

**Answer:**
In this change, for the new rules only. Make sure the `\"...\"` pattern doesn't match greedily across multiple escaped fields on one line (test with a second escaped field after it).

### Q8 — Tokens in a URL fragment (`#access_token=…`): match after `#` too?

QC round 1's F7 (non-blocking): rule 7 matches `code`, `access_token`, `refresh_token`, `id_token` and `key` only after `?` or `&`, so `https://x/cb#access_token=AbCdEf&token_type=Bearer` is untouched; the OAuth implicit flow returns tokens that way. Q4 chose "URL query only" for `code`, to keep `"code": 404` and `exit code: 1` readable; a fragment was not discussed.

**Why it matters:** with `#` accepted, the rule's anchor becomes `[?&#]`, one row is added, and the pages say "a URL query or fragment". The cost is small: `#code=` or `#key=` in non-URL text (a Markdown anchor, say) would be redacted. Without it, the gap stays and the pages keep saying "URL query".

**Options:** match after `#` too (recommended) · query only, as now.

**Answer:**
Match after `#` too (`[?&#]`).

### Q9 — #473 also changes `tests/review.test.sh`: proceed and coordinate, sequence after #473, or re-scope?

`overlap.sh 433` prints `473	tests/review.test.sh`. #473 (`fix/473-fix-real-hardware-defects-codeo`, assignee kbajpai, step `plan` (working)) lists `tests/review.test.sh` among the files its branch changed; this branch changes it too (rows in `run_unusable_output_redacts_every_credential_form`, Tasks 9 and 13). Q3 in `qc.md` and Q1 in `implement.md` were answered *proceed and coordinate* for `scripts/review.sh`, `docs/review-engine.md`, `docs/troubleshooting.md` and `tests/review-docs.test.sh`; this file was not named there. #473's `sequenced:` already says `beside #433 — scripts/review.sh, docs/review-engine.md, docs/troubleshooting.md, tests/review-docs.test.sh, disjoint functions and paragraphs`.

**Why it matters:** two branches editing one test file merge cleanly when they touch different functions; this branch only adds rows to one function, and a conflict would be a rebase of rows, not of logic. Sequencing after #473 would hold this change, which is on its fifth round, for a plan that is still being written.

**Options:** proceed and coordinate (recommended; add `tests/review.test.sh` to the `sequenced:` clause for #473) · sequence after #473 · re-scope.

**Answer:**
proceed & coordinate

## Notes

- 2026-12-18 — Q9 was answered by the engineer in the session chat as `proceed & coordinate`; the skill transcribed it under **Answer:**.

- 2026-12-17 — Q5-Q8 were answered by the engineer in the session chat; the answers above are their words, transcribed by the skill (Q7's backslash-quote text is as typed, with the escaping the dossier needs).
- 2026-12-17 — Q1-Q4 were answered by the engineer in the session chat; the answers above are their words, transcribed verbatim by the skill. Q2's parenthesis offered a choice; the extended list (adding `secret_key`, `secret-key`, `secret_access_key`) is taken, since it is the engineer's stated list and the parenthesis only says it may be dropped.
- Shape, once the questions close: one implementation plan under `docs/plans/`, no separate reference document (a bug fix; the reasoning stays in the plan and here). One pull request.
- Documentation the change moves, whatever the answers: the redaction sentence in `docs/review-engine.md` ("The exit-14 line and its log"), the unusable-output entry in `docs/troubleshooting.md` (which gains the list), and `changelog.d/433.md`. With Q1 answered "shared", the comment above each copy of `redact_credentials` too.

## Outcome

**Plan:** `docs/plans/2026-12-17-redact-generic-credential-forms-433.md` (unstaged, approved by the engineer). **Shape:** an implementation plan under `docs/plans/`, no reference document: a bug fix, four tasks (failing rows; the rules in three copies plus restamp and a remove-each-rule check; documentation and changelog fragment; shellcheck and the whole suite).

**Decisions.** Q1: the rules go into the shared `redact_credentials`, all three copies, template restamped (so the tracking comment's cause text is redacted too). Q2: the families plus `secret_key`/`secret-key`/`secret_access_key`; bare `key` is not redacted. Q3: no floor, no prose exemption; `Cookie:`/`Set-Cookie:` to end of line; `}` and `]` stop a value. Q4: `code` only in a URL query. **Options rejected:** `redact_text` only (leaves the shared rule set covering less than the log); the six forms only; a floor of 8 or a prose exemption; `code` everywhere, or long JSON string values after `"code"`. **Accepted limits:** a quoted value holding a space stops at the space; a `code` in a JSON body is not caught.

**Documentation the plan changes:** `docs/review-engine.md` (the redaction sentence), `docs/troubleshooting.md` (the unusable-output entry and the tracking-comment cause entry), `changelog.d/433.md`; `tests/review-docs.test.sh` asserts the pages. No wiki module. No intake question was resolved here, no `/codeo:issue` was filed, and the optional `engineering` skills were not used.


### Round 2

2026-12-18
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-12-17-redact-generic-credential-forms-433.md`, with a "Round 2" section and Tasks 5-8 added (unstaged, approved by the engineer); Tasks 1-4 stay as round 1. **Shape:** the same implementation plan, extended; no reference document.

**Decisions.** Q5: a quoted value is redacted to its closing quote, `"` and `'` as separate cases, empty `""`/`''` kept, an unclosed quote to the end of the line. Q6: an unquoted value stops only at a space, a quote or `&` (accepted cost: unquoted JSON-like text and the `agy denied: … (export PASSWORD=x), …` text lose their tail). Q7: the new rules also cover JSON-escaped forms, each value ending at its first `\"` so two fields on a line are two matches (tested); the `Cookie` rule too; `token` and `Authorization` untouched. Q8: the URL anchor is `[?&#]`. Without a question: F1 is fixed by moving the Google OAuth-URL rule ahead of `redact_credentials` inside `redact_text` (`scripts/review.sh` only, outside the compared function); F3, F8 and F9 are wording fixes in the troubleshooting page, the function comment and the changelog; F5 and F6 are accepted. **Options rejected:** keep round 1's single value rule and document every stop character (Q5); keep Q3's stop set, with or without `)` (Q6); leave the escaped forms as a documented limit (Q7); query only (Q8); put the OAuth rule behind the shared rules and widen its class instead (leaves the `<redacted>` token in the query for the next rule to trip on).

**Documentation the plan changes:** `docs/review-engine.md` (the redaction and limits sentences), `docs/troubleshooting.md` (the tracking-comment entry and the unusable-output entry), `changelog.d/433.md`; `tests/review-docs.test.sh` asserts the pages. No wiki module. No `/codeo:issue` was filed (F4-F7 were taken into this change instead), and the optional `engineering` skills were not used. #403 is now at `close` with a pull request open and may merge first; `templates/containers.manifest` is then restamped by this branch after merging `main` (`containers.sh --stamp`).


### Round 3

2026-12-18
(send-back from qc.md round 3)

**Plan:** `docs/plans/2026-12-17-redact-generic-credential-forms-433.md`, with a "Round 3" section and Tasks 9-12 added (unstaged, approved by the engineer); Tasks 1-8 stay as written. **Shape:** the same implementation plan, extended; no reference document. No question was needed.

**Decisions.** F11 (blocking): every value rule's head accepts an optional quote of either kind, plain or escaped, after the keyword, so a value quoted differently from its name is redacted (`"password": 'x'`, `{'api_key': "x"}`). F12 (blocking): the same head lets the escaped rules fire after `=` with no quote on the name (`export PASSWORD=\"abc def\"`), and the unquoted rule no longer stops at a lone backslash before a quote. F13 (taken in, one character class): a plain double-quoted value is `([^"\\]|\\.)+`, so an escaped quote inside it does not end it. F14 (deeper JSON escaping): documented as a limit ("one level"), not covered, because every depth needs a back-reference that POSIX ERE does not promise. F15 (a JSON `access_token` under 20 characters): out of scope, the old `token` rule's floor; later work for `/codeo:issue`, none filed. **Options rejected:** one rule per name-quote/value-quote pair; a back-reference to match the opening quote; letting the unquoted rule start at a quote.

**Documentation the plan changes:** `docs/review-engine.md` (the redaction and limits sentences) and `changelog.d/433.md`; `tests/review-docs.test.sh` asserts the page. `docs/troubleshooting.md` needs no change. No wiki module. No `/codeo:issue` was filed, and the optional `engineering` skills were not used. #403 has merged; #473's overlap is recorded in `sequenced:`.

### Round 4

2026-12-18
(send-back from qc.md round 4)

**Plan:** `docs/plans/2026-12-17-redact-generic-credential-forms-433.md`, with a "Round 4" section and Tasks 13-16 added (unstaged, approved by the engineer); Tasks 1-12 stay as written. **Shape:** the same implementation plan, extended; no reference document. One question (Q9, the new overlap with #473 on `tests/review.test.sh`), answered *proceed and coordinate*.

**Decisions.** F16 (blocking): the escaped rules' value class counts an escaped quote (`\\\"`), an escaped backslash (`\\\\`), a two-backslash-plus-character pair and a backslash-plus-other pair as part of the value, so an inner quote in one level of JSON escaping no longer ends it; the fix is in the rule, not a narrower sentence, because a missed credential is worse than over-redaction. F17 (taken in, the same head): the separator is any whitespace, one or more of `=` and `:`, and an optional `>` (`password:<TAB>"x"`, `"password" => "x"`, `password=='x'`), and an unquoted value cannot start with a separator character. The escaped-single-quote-first leak recorded since round 2 is taken in with one optional backslash on lines 6-7. F18 (docs only): the limits sentence says the separator after an unquoted value is redacted with it. F14 (more than one level of JSON escaping) stays a documented limit; F15 (a short JSON `access_token`) is out of scope, later work for `/codeo:issue`, none filed. **Options rejected:** narrowing the sentence and listing F16 as a limit; a back-reference; counting an even run of backslashes (ERE cannot).

**Documentation the plan changes:** `docs/review-engine.md` (the value and limits sentences) and, only if a bullet contradicts, `changelog.d/433.md`; `tests/review-docs.test.sh` asserts the page. `docs/troubleshooting.md` needs no change. No wiki module. No `/codeo:issue` was filed, and the optional `engineering` skills were not used.

### Footprint

```
files:      scripts/review.sh, .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/review.test.sh, tests/track.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, docs/plans/2026-12-17-redact-generic-credential-forms-433.md, changelog.d/433.md
wiki:       none
exclusive:  none
sequenced:  beside #403 — docs/troubleshooting.md, disjoint entries (qc.md Q1); beside #403 — templates/containers.manifest, restamped by whichever merges second (qc.md Q2); beside #473 — scripts/review.sh, docs/review-engine.md, docs/troubleshooting.md, tests/review-docs.test.sh, disjoint functions and paragraphs (implement.md Q1, qc.md Q3); beside #473 — tests/review.test.sh, rows added to one function (Q9)
```

## Log

- 2026-12-17 — Q1-Q4 raised · cost: codeo 1.3.0 · 1m · fable-5-2 95k in + 605k cached / 8k out · time: model 1m19s · tools 0m02s · network 0m06s · engineer 0m00s · idle 0m00s · wall 1m27s · on linux-x86_64
- 2026-12-17 — Q1-Q4 answered; draft presented for approval (plan-draft.md) · cost: codeo 1.3.0 · 17m · fable-5-2 100k in + 840k cached / 8k out · sonnet-5-5 117k in + 397k cached / 21k out · time: model 3m51s · tools 0m03s · network 0m09s · engineer 12m59s · idle 0m00s · wall 17m02s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-redact-generic-credential-forms-433.md · cost: codeo 1.3.0 · 21m · fable-5-2 100k in + 840k cached / 8k out · sonnet-5-5 126k in + 681k cached / 23k out · time: model 4m12s · tools 0m03s · network 0m17s · engineer 16m20s · idle 0m00s · wall 20m52s · on linux-x86_64
- 2026-12-17 — Q5-Q8 raised (round 2, send-back from qc.md round 1) · cost: codeo 1.3.0 · 1m · fable-5-2 293k in + 631k cached / 5k out · time: model 0m52s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 0m57s · on linux-x86_64
- 2026-12-17 — Q5-Q8 answered; round 2 draft presented for approval (plan-draft.md) · cost: codeo 1.3.0 · 27m · fable-5-2 296k in + 944k cached / 6k out · sonnet-5-5 58k in + 2.6M cached / 26k out · time: model 3m55s · tools 3m04s · network 0m05s · engineer 20m24s · idle 0m00s · wall 27m28s · on linux-x86_64
- 2026-12-18 — planned (round 2): docs/plans/2026-12-17-redact-generic-credential-forms-433.md · cost: codeo 1.3.0 · 49m · fable-5-2 296k in + 944k cached / 6k out · sonnet-5-5 61k in + 4M cached / 30k out · time: model 4m27s · tools 3m08s · network 0m29s · engineer 41m44s · idle 0m00s · wall 49m48s · on linux-x86_64
- 2026-12-18 — round 3 draft presented for approval (plan-draft.md); no question raised · cost: codeo 1.3.0 · 4m · fable-5-2 305k in + 663k cached / 10k out · time: model 1m35s · tools 2m47s · network 0m02s · engineer 0m00s · idle 0m00s · wall 4m24s · on linux-x86_64
- 2026-12-18 — planned (round 3): docs/plans/2026-12-17-redact-generic-credential-forms-433.md · cost: codeo 1.3.0 · 5m · fable-5-2 312k in + 1.3M cached / 11k out · sonnet-5-5 28k in + 960k cached / 3k out · time: model 2m05s · tools 2m51s · network 0m14s · engineer 0m22s · idle 0m00s · wall 5m32s · on linux-x86_64
- 2026-12-18 — round 4 draft presented for approval (plan-draft.md); no question raised · cost: codeo 1.3.0 · 5m · fable-5-2 259k in + 1.1M cached / 14k out · time: model 2m07s · tools 3m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 5m16s · on linux-x86_64
- 2026-12-18 — Q9 raised (overlap with #473 on tests/review.test.sh) · cost: codeo 1.3.0 · 11m · fable-5-2 265k in + 1.7M cached / 15k out · sonnet-5-5 267k in + 883k cached / 2k out · time: model 2m36s · tools 3m17s · network 0m13s · engineer 5m29s · idle 0m00s · wall 11m35s · on linux-x86_64
- 2026-12-18 — planned (round 4): docs/plans/2026-12-17-redact-generic-credential-forms-433.md · cost: codeo 1.3.0 · 12m · fable-5-2 265k in + 1.7M cached / 15k out · sonnet-5-5 270k in + 1.8M cached / 5k out · time: model 2m54s · tools 3m17s · network 0m27s · engineer 5m50s · idle 0m00s · wall 12m28s · on linux-x86_64

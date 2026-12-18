# Redact generic credential forms in the shared credential redaction — Implementation Plan (#433)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Rounds.** Tasks 1-4 are done (round 1: commits `00a7756`, `ba3b2c4`, `754bd77`). Tasks 5-8 are round 2, written after QC's round 1 (`.codeo/433/qc.md`, findings F1-F9) and the answers to Q5-Q8. Round 1's text below stays as it was written; where round 2 changes it, "Round 2" says so. Tasks 5-8 are done (round 2: commits `f556214`, `11a994f`, `a32a255`). Tasks 9-12 are done (round 3: commits `139954d`, `7a98e03`, `b31b3ab`, `6f25b83`). Tasks 13-16 are round 4, written after QC's round 4 (findings F16-F18). Only Tasks 13-16 are open.

**Goal:** `redact_text` in `scripts/review.sh` (and so the exit-14 stderr detail and the diagnostic log) redacts the six forms #373's reviewer found passing through — `api_key=…`, `x-api-key: …`, `password=…`, `Cookie: …`, `"client_secret":"…"`, a URL's `code=` — and the families they belong to, with the rules kept as one piece of logic shared with `codeo-track.sh`.

**Architecture:** Three rules are added to `redact_credentials` — the one function copied byte for byte into `scripts/review.sh`, `.devcontainer/codeo-track.sh` and its template — after the `token` rule and before the URL-userinfo rule. The Google rules and the home-directory rewrite stay in `redact_text`, outside the shared function. The template is edited, restamped, and the repository's own copy refreshed from it.

```mermaid
flowchart LR
    A[text] --> B["1 GitHub prefixes"] --> C["2 Bearer word"] --> D["3 Authorization header"] --> E["4 token value"]
    E --> F["5 NEW Cookie / Set-Cookie line"] --> G["6 NEW name=value: api_key, password, secret family"] --> H["7 NEW URL query: code, access_token, refresh_token, id_token, key"]
    H --> I["8 URL userinfo"] --> J["9 40+ hex"]
    J --> K["redact_text: Google forms, then ~ for HOME"]
```

**Tech Stack:** Bash 3.2-portable shell; `sed -E` with only POSIX ERE (GNU and BSD `sed`: no `\b`, no `I` flag, every keyword spelled with `[Aa]` classes); the shell suite (`bash tests/run.sh`, `tests/review.test.sh`, `tests/track.test.sh`, `tests/review-docs.test.sh`).

**Spec:** none — a bug fix; the reasoning is in this document and in `.codeo/433/plan.md` (Q1-Q4).

**Decisions (the engineer's answers, Q1-Q4, and my calls).**

- **Q1 — shared.** The rules go into `redact_credentials`, all three copies, with the template restamped. The tracking comment's ` (gh: <cause>)` text is then redacted the same way (`password: incorrect` there reads `password: <redacted>`); that is accepted, and a row in `tests/track.test.sh` shows it.
- **Q2 — the families, plus the secret-key forms.** Keywords match in any letter case, as the end of a name or the whole name: `api_key`, `api-key`, `apikey` (so `x-api-key` and `OPENAI_API_KEY`), `password`, `passwd`, `secret` (so `client_secret`), `secret_key`, `secret-key`, `secret_access_key`, `secret-access-key` (so `STRIPE_SECRET_KEY`, `AWS_SECRET_ACCESS_KEY`), `Cookie` and `Set-Cookie`, and in a URL query `code`, `access_token`, `refresh_token`, `id_token` and `key`. A bare `key`, `auth`, `session` or `sig` outside a URL query is **not** redacted. (My call, from the answer's "without redacting bare key": `access_token`, `refresh_token`, `id_token` take an optional `_` or `-` between the words; `client_secret`, `password` and `api_key` in a query are already caught by rule 6, so rule 7 does not list them, which keeps each rule's tests unique to it.)
- **Q3 — no floor, no prose exemption.** After the keyword: an optional quote, optional spaces, `=` or `:`, optional spaces, an optional quote, then one or more characters other than `]`, `}`, space, `"`, `'`, `,`, `;` and `&`, replaced by `<redacted>`; the name, separator and quotes are kept. `password: incorrect` becomes `password: <redacted>`; `enter your password` and `a secret garden` stay (no `=` or `:` follows). `Cookie:` and `Set-Cookie:` lose everything after the colon to the end of the line (a quote or spaces may come before the colon, a quote after it, as for `Authorization`). **Accepted limit:** a quoted value that holds a space stops at the space (`"password":"a b"` leaves ` b"`); redaction is best effort, as the documentation already says.
- **Q4 — `code` in a URL query only.** Matched directly after `?` or `&` and `=`; the value runs to the next `&`, `#`, space, quote, `<` or `>`. `"code": 404`, `exit code: 1` and `code=ENOENT` stay. **Accepted limit:** an authorization code in a JSON body (`"code":"4/0Af…"`) is not caught.
- **Order and over-redaction.** The new rules run after the `Authorization` and `token` rules (a header line that is already redacted is untouched) and before the URL-userinfo and 40-hex rules. Over-redaction stays on the safe side, as the issue requires.
- **Not touched:** rules 1-4, 8 and 9, the Google rules, the home-directory rewrite, `gh_cause`'s cut at 200 characters. `docs/review-engine.md`'s caveat that redaction is best effort stays.

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **One piece of logic.** `review_redaction_keeps_the_codeo_track_rules` (`tests/review.test.sh`) compares the bodies of the three copies; they must stay identical. The template is the source: edit it, then `bash scripts/containers.sh --stamp` and `--force` (CONTRIBUTING.md) rewrite the manifest and the repository's own `.devcontainer/codeo-track.sh`. `tools/man-embed.sh` is not needed: `codeo.1` does not change.
- **Portability.** POSIX ERE only, every keyword in `[Aa]` classes, `#` as the `s` delimiter, a `]` first in a negated bracket (`[^]} …]`), and the single-quoted sed program escapes each `'` as `'"'"'` as the existing rules do. No GNU-only escape.
- **Documentation moved:** `docs/review-engine.md` (the redaction sentence of "The exit-14 line and its log"), `docs/troubleshooting.md` (the unusable-output entry, and the tracking-comment entry that says credentials are replaced by `<redacted>`), `changelog.d/433.md`. No wiki module is configured, so no wiki page; no diagram on those pages changes.
- **Ordering:** no task needs the shared environment (none is configured), so no task carries `Needs lease:` and none runs on the engineer's own host.
- **Footprint:** none of the files are under the `skill` resource's `paths`, so `exclusive:` is `none`. The other workflows in flight (#403, #421, #451, #452) are at `init` with no footprint and no changed files, so there is nothing to overlap with; `overlap.sh` runs again once the footprint is written.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-track.sh` | `redact_credentials` gains rules 5-7 and its comment; restamped |
| `.devcontainer/codeo-track.sh` | rewritten by `containers.sh --force` from the template |
| `templates/containers.manifest` | the `codeo-track.sh` line, by `containers.sh --stamp` |
| `scripts/review.sh` | the same function body, copied byte for byte |
| `tests/review.test.sh` | rows in `run_unusable_output_redacts_every_credential_form` and its unchanged-lines loop |
| `tests/track.test.sh` | rows in `cause_redacts_every_credential_form` |
| `tests/review-docs.test.sh` | asserts that both pages name the new forms |
| `docs/review-engine.md`, `docs/troubleshooting.md` | the list of what is redacted |
| `changelog.d/433.md` | the entry (new file) |

## The rules (exact text)

Inside the single-quoted program of `redact_credentials`, between the `token` rule and the URL-userinfo rule. Shown here with the shell escape for `'` already applied, as it must be written:

```
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]["'"'"']? *: *["'"'"']?)[^ ].*#\1\2<redacted>#
        s#([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])(["'"'"']? *[=:] *["'"'"']?)[^]} "'"'"',;&]+#\1\2<redacted>#g
        s#([?&]([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>]*#\1<redacted>#g
```

I ran these three programs with GNU `sed` 4.9 on 18 lines (the six forms, `AWS_SECRET_ACCESS_KEY=…`, `STRIPE_SECRET_KEY: …`, unquoted JSON `{"password":hunter2}` and `{"a":{"api_key":xyz},"b":1}`, `?state=1&access_token=…&id_token=…#f`, `?key=…`, and the lines that must stay: `"code": 404 exit code: 1 code=ENOENT`, `enter your password`, `a secret garden`, `the bare key: value`); every credential came out `<redacted>` with its name and separator kept, and every stay-line was unchanged. BSD `sed` is not available here; the rules use only constructs the existing rules already use, and CI's macOS job runs the suite.

## Tasks

Run a single file with `bash tests/run.sh <name-substring>`; `bash tests/run.sh review.test track.test` runs the two test files this change grows.

### Task 1 — Failing rows first (tests only)

**Files:** `tests/review.test.sh`, `tests/track.test.sh`.

- [ ] In `run_unusable_output_redacts_every_credential_form` (`tests/review.test.sh`), after the `url-slash` row, add one `row` call per form (name, stderr line, secret fragments that must not appear):

  ```
  row api-key 'gh: api_key=sk-ant-api03-AbCdEf12' sk-ant-api03
  row x-api-key 'x-api-key: sk-ant-api03-AbCdEf12' sk-ant-api03
  row api-key-case 'OPENAI_API_KEY=sk-proj-AbCdEf12' sk-proj
  row password 'password=hunter2hunter2' hunter2
  row passwd 'passwd: hunter2hunter2' hunter2
  row cookie 'Cookie: SID=abcdef123456; theme=dark' abcdef123456 theme
  row set-cookie 'Set-Cookie: SID=abcdef123456; Path=/; HttpOnly' abcdef123456 HttpOnly
  row client-secret '{"client_secret":"GOCSPX-AbCdEf12"}' GOCSPX
  row secret-key 'STRIPE_SECRET_KEY=sk_live_AbCdEf12' sk_live
  row secret-access-key 'AWS_SECRET_ACCESS_KEY=wJalr/AbCdEf+12' wJalr
  row json-unquoted '{"a":{"password":hunter2xyz},"b":1}' hunter2xyz
  row url-code 'visit https://x.com/cb?code=4/0AfAbCdEf&state=1 now' 4/0AfAbCdEf
  row url-access-token 'GET /cb?state=1&access_token=AbCdEf12&x=2' AbCdEf12
  row url-refresh-token 'GET /cb?refresh_token=AbCdEf12' AbCdEf12
  row url-id-token 'GET /cb?id_token=AbCdEf12#frag' AbCdEf12
  row url-key 'GET /maps?key=AbCdEf12' AbCdEf12
  ```

  Then, after each of `url-code` and `json-unquoted`, assert the exact line (the way `oauth-kept` does) so the kept parts are proved: the `url-code` line must read `…visit https://x.com/cb?code=<redacted>&state=1 now`, the `json-unquoted` line `…{"a":{"password":<redacted>},"b":1}`. Add these lines to the loop that asserts a line is unchanged: `'"code": 404'`, `'exit code: 1'`, `'open ENOENT code=ENOENT'`, `'enter your password'`, `'a secret garden'`, `'the bare key: value'`.
- [ ] In `cause_redacts_every_credential_form` (`tests/track.test.sh`), after `auth-single`, add `redact_row` calls in that file's form (name, first line, expected cause text, secrets): one per rule and one for the Q1 consequence, for example `redact_row api-key 'gh: api_key=sk-ant-api03-AbCdEf12' 'api_key=<redacted>' sk-ant-api03`, `redact_row password 'gh: password: incorrect' 'password: <redacted>' incorrect`, `redact_row cookie 'gh: Cookie: SID=abcdef123456' 'Cookie: <redacted>' abcdef123456`, `redact_row client-secret 'gh: "client_secret":"GOCSPX-AbCdEf12"' '"client_secret":"<redacted>"' GOCSPX`, `redact_row secret-access-key 'gh: AWS_SECRET_ACCESS_KEY=wJalr/AbCdEf+12' 'AWS_SECRET_ACCESS_KEY=<redacted>' wJalr`, `redact_row url-code 'gh: https://x.com/cb?code=4/0AfAbCdEf&state=1' 'cb?code=<redacted>&state=1' 4/0AfAbCdEf`, and two stay rows: `redact_row code-number 'gh: "code": 404' '"code": 404' '<redacted>'`, `redact_row password-prose 'gh: enter your password' 'enter your password' '<redacted>'`.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test` must **fail**, and the output must name the new rows (`api-key`, `cookie`, `url-code` and the rest) as not redacted; the rows that were already green (`ghp`, `bearer`, the stay rows) must not appear in the failures. This is the expected failure the next task fixes.

### Task 2 — The rules, in all three copies, then the stamp

**Files:** `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `scripts/review.sh`.

- [ ] In the template's `redact_credentials`, insert the three lines of "The rules (exact text)" between the `token` rule and the `://` rule, and extend the comment above the function: after "…`token` and a space, `=`, `:` or quote that do not start like a path;" add "the rest of a `Cookie` or `Set-Cookie` line; the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key` or `secret_access_key` (a name that ends in one counts), an optional quote, `=` or `:` and an optional quote, up to a space, quote, `,`, `;`, `&`, `}` or `]`; the value of `code`, `access_token`, `refresh_token`, `id_token` and `key` in a URL query;". Keep the comment's last line, `Keywords match in any case.`
- [ ] Copy the function (comment and body) byte for byte into `scripts/review.sh`, replacing its own.
- [ ] Run `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`; the second rewrites `.devcontainer/codeo-track.sh` from the template. Check `git diff --stat`: the template, the manifest, `.devcontainer/codeo-track.sh` and `scripts/review.sh` only.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test template-manifest containers` exits 0 and prints no failing file. It covers the new rows (Task 1 now green), the parity test across the three copies, the manifest stamp and the own-files case.
- [ ] **Each rule can fail.** In a scratch copy, prove a row fails when its rule is gone: `cp scripts/review.sh "$TMPDIR/review.sh.keep"`, delete one of the three new lines from `scripts/review.sh` with `sed -i`, run `bash tests/run.sh review.test`, and expect it to fail (the removed rule's rows, and the parity test); restore with `cp "$TMPDIR/review.sh.keep" scripts/review.sh` and check `git diff --stat` is as before. Do it once per new line (three times) and once for the `secret_access_key` alternative alone (delete only that alternative from the keyword list), which must fail the `secret-access-key` row.

### Task 3 — Documentation and the changelog fragment

**Files:** `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`, `changelog.d/433.md`.

- [ ] `docs/review-engine.md`, "The exit-14 line and its log": in the sentence that begins "The redaction covers", add after "URL passwords and 40 or more hex digits," the new forms: "the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key` and `secret_access_key` (so `x-api-key`, `client_secret` and `AWS_SECRET_ACCESS_KEY` too) when `=` or `:` follows, the rest of a `Cookie:` or `Set-Cookie:` line, the value of `code`, `access_token`, `refresh_token`, `id_token` and `key` in a URL query,". Add that a bare `key`, a `code` outside a URL query and a value that holds a space inside quotes are not covered, next to the existing best-effort caveat.
- [ ] `docs/troubleshooting.md`: in the "agy did not run: unusable output" entry's **Fix**, where it says the log is "a redacted `codeo-agy-unusable.XXXXXX` file", add one sentence naming what is redacted and linking to the review-engine section; in the entry at line 41 (the tracking comment's cause), say the cause text is redacted with the same rules (GitHub tokens, `Authorization` and `token` values, the forms above), not only "credentials".
- [ ] `tests/review-docs.test.sh`, `diagnostics`: extend the `for s in …` list over the "When agy does not run" section with `'api_key'`, `'Cookie:'`, `'access_token'`, `'secret_access_key'`; in the check of the unusable-output entry in `docs/troubleshooting.md`, assert `'api_key'` and `'Cookie'`. Write these asserts first and run the file to see them fail before editing the pages.
- [ ] `changelog.d/433.md`: `Safe to bump mid-workflow: yes, with a step: run `bash <plugin>/scripts/containers.sh --force` in each project, then `codeo update` on every host` and a blank line, then one bullet: `- The credential redaction shared by `review.sh` (its exit-14 diagnostic log and detail) and `codeo-track.sh` (the tracking comment's cause) also redacts `api_key`, `password`, `secret` and `secret_key` values, `Cookie` and `Set-Cookie` lines, and the `code`, `access_token`, `refresh_token`, `id_token` and `key` parameters of a URL query (#433)`.
- [ ] **Proof of done.** `bash tests/run.sh review-docs changelog` exits 0, and `bash tools/changelog.sh cat | grep -F '(#433)'` prints the bullet.

### Task 4 — Whole suite and shellcheck

- [ ] **Proof of done.** `shellcheck scripts/review.sh .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/review.test.sh tests/track.test.sh tests/review-docs.test.sh` prints nothing and exits 0, and `bash scripts/containers.sh --check` exits 0 (no managed file older, edited or missing), and `bash tests/run.sh` exits 0.

## Acceptance criteria → tasks

| Criterion (issue #433) | Where it is met and proved |
|---|---|
| Each of the six forms comes out redacted from `redact_text` | Task 2's rules; Task 1's rows `api-key`, `x-api-key`, `password`, `cookie`, `client-secret`, `url-code` (through `redact_text`'s stderr detail and the log) |
| A test per form fails if its rule is removed | Task 1's rows; Task 2's last step removes each rule and each alternative in turn and shows a failure |
| The parity test still passes; templates restamped | Task 2: three copies identical, `--stamp` and `--force`, `template-manifest` and `containers` pass |
| `docs/review-engine.md` and `docs/troubleshooting.md` list what is redacted, matching the code | Task 3, checked by `tests/review-docs.test.sh` |

## Round 2 — answering QC round 1

### Decisions (Q5-Q8, and my calls for the rest)

- **Q5 — a quoted value is redacted up to its closing quote.** Separate `"` and `'` cases: `"password":"ab,cd;ef&gh"` gives `"password":"<redacted>"`, `password: "my long pass" next` gives `password: "<redacted>" next`. An empty `""` or `''` is left as it is. A quote that never closes is redacted to the end of the line: `password: "unclosed value here` gives `password: "<redacted>`.
- **Q6 — an unquoted value stops only at a space, a quote or `&`.** `password=p@ss;word` gives `password=<redacted>`; `?password=x&state=1` keeps `&state=1`. **Accepted over-redaction, the cost of Q6:** `,`, `;`, `}`, `]` and `)` no longer stop a value, so unquoted JSON-like text `{"a":{"password":hunter2},"b":1}` becomes `{"a":{"password":<redacted>"b":1}`, and `agy denied: Bash (export PASSWORD=hunter2), Bash (ls)` becomes `agy denied: Bash (export PASSWORD=<redacted> Bash (ls)`. Valid JSON has its strings in quotes, so Q5's case keeps its shape. Round 1's `json-unquoted` row, which expected the braces kept, changes (Task 5).
- **Q7 — JSON-escaped forms, for the new rules only.** `\"name\":\"value\"` as it appears inside a JSON string. The value runs to the first `\"` and no further: it is made of characters other than a backslash, and of a backslash followed by anything but a quote, so two escaped fields on one line are two matches. Tested: `{"response":"{\"client_secret\":\"GOCSPX-ZZ\",\"other\":\"keep\",\"password\":\"hunter2\",\"x\":1}"}` redacts `client_secret` and `password` and keeps `other`. An escaped value with no closing `\"` on the line is redacted to the end of the line. The `Cookie` rule also accepts `\"` where it accepts `"`; the existing `token` and `Authorization` rules are not touched.
- **Q8 — the URL anchor is `[?&#]`.** A token in a URL fragment is redacted: `https://x/cb#access_token=AbCdEf&token_type=Bearer` gives `…#access_token=<redacted>&token_type=Bearer`.
- **F1, the OAuth sign-in URL (my call).** In `redact_text` the OAuth-URL rule moves to the front: `sed` for that one rule, then `redact_credentials`, then the `ya29.`, `1//` and `AIza` rules, then the `~` rewrite. The generic rules then never write `<redacted>` into the query the Google rule is about to match. `redact_text` lives only in `scripts/review.sh` and is outside the compared function, so parity is unaffected. Tested: `https://accounts.google.com/o/oauth2/auth?key=AAA&login_hint=alice@example.com&client_secret_hint=zz` gives `…/auth?<redacted>`.
- **F3, F8, F9 (my calls).** The tracking-comment entry in `docs/troubleshooting.md` says the cause text goes through the shared credential rules (`redact_credentials`), and that the Google forms and the `~` rewrite belong to the exit-14 log only. The comment above `redact_credentials` says a `Cookie` rule needs a colon. The changelog bullet and the troubleshooting list say "among others" or link, and name every keyword.
- **F6, F5, kept.** The `Cookie` rule still runs to the end of the line (Q3's answer). The lost parenthesis after a `PASSWORD=` in `agy denied:` text is accepted with Q6.

### Rule text (replaces round 1's three lines)

In `redact_credentials`, between the `token` rule and the `://` rule, nine lines replace round 1's three. Written as they must stand in the single-quoted program (each `'` is `'"'"'`):

```
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]\\?["'"'"']? *: *\\?["'"'"']?)[^ ].*#\1\2<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\"[ ]*[=:][ ]*\\")([^\\]|\\[^"])+\\"#\1<redacted>\\"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\"[ ]*[=:][ ]*\\")([^\\]|\\[^"])+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])"?[ ]*[=:][ ]*")[^"]+"#\1<redacted>"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])"?[ ]*[=:][ ]*")[^"]+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])'"'"'?[ ]*[=:][ ]*'"'"')[^'"'"']+'"'"'#\1<redacted>'"'"'#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])'"'"'?[ ]*[=:][ ]*'"'"')[^'"'"']+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])["'"'"']?[ ]*[=:][ ]*)[^ "'"'"'&]+#\1<redacted>#g
        s#([?&#]([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>]*#\1<redacted>#g
```

In order: the `Cookie` line; an escaped double-quoted value, closed and unclosed; a double-quoted value, closed and unclosed; a single-quoted value, closed and unclosed; an unquoted value; the URL query or fragment. The keyword list (`api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key`, `secret-key`, `secret_access_key`, `secret-access-key`, any letter case) is unchanged. I ran the nine lines through GNU `sed` on 21 lines (every case above, `Cookie: SID=abc; x=1`, `"code": 404 exit code: 1 code=ENOENT` and the other stay-lines) and then through the real `tests/review.test.sh` and `tests/track.test.sh` in a scratch worktree with all three copies changed: the only new failure was round 1's `json-unquoted-kept` assertion, which Q6 changes on purpose, and the known unrelated case. BSD `sed` is not available here; the lines use only constructs round 1's lines and the existing rules already use (`\\` for a backslash, `[^\\]`, `[^"]`, `#` as the delimiter).

New `redact_text` (in `scripts/review.sh` only):

```bash
redact_text() {
    local home=${HOME:-} esc
    sed -E 's#(accounts\.google\.com/o/oauth2/[A-Za-z0-9_/.-]*\?)[^ "<>]*#\1<redacted>#g' | redact_credentials | sed -E '
        s/ya29\.[A-Za-z0-9_.-]+/<redacted>/g
        s#(^|[^A-Za-z0-9])1//[A-Za-z0-9_-]{20,}#\1<redacted>#g
        s/AIza[A-Za-z0-9_-]{20,}/<redacted>/g' |
        if [[ -n $home && $home != / ]]; then
            ...the home-directory branch, unchanged
```

with the comment above it saying the order: the OAuth sign-in URL first, then the shared rules, then the `ya29.`, `1//` and `AIza` forms, then `~`.

```mermaid
flowchart LR
    A[text] --> O["OAuth sign-in URL query (moved first)"] --> B["1-4 GitHub, Bearer, Authorization, token"]
    B --> C["5 Cookie / Set-Cookie line, escaped form too"] --> D["6 name = value: escaped, double-quoted, single-quoted (closed, unclosed), unquoted"]
    D --> E["7 URL query or fragment: code, access_token, refresh_token, id_token, key"] --> F["8 URL userinfo"] --> G["9 40+ hex"]
    G --> H["ya29. / 1// / AIza"] --> I["~ for HOME"]
```

### Global Constraints (round 2)

- Round 1's constraints stand: one function body in three copies (template first, then `containers.sh --stamp` and `--force`), POSIX ERE only with every keyword in `[Aa]` classes, `#` as the delimiter, and no `\b`, `I` flag or `\s`. The three nine-line blocks must be byte-identical; `redact_text` is the one change outside them and only in `scripts/review.sh`.
- **Invariants:** none configured.
- **Documentation moved:** `docs/review-engine.md` (the redaction sentence and the limits sentence), `docs/troubleshooting.md` (the tracking-comment entry, the unusable-output entry), `changelog.d/433.md`. No wiki module, no diagram on those pages changes.
- **Footprint:** the same eleven files as round 1 (the plan file included); nothing new. **Overlap:** #403 shares `docs/troubleshooting.md` and `templates/containers.manifest`; QC's Q1 and Q2 were answered *proceed and coordinate*, recorded in `sequenced:`.
- No task needs the shared environment; none runs on the engineer's host.

### Task 5 — Failing rows first (tests only)

**Files:** `tests/review.test.sh`, `tests/track.test.sh`.

- [ ] In `run_unusable_output_redacts_every_credential_form`, replace round 1's two `json-unquoted` lines with a valid-JSON row and an unquoted one:
  `row json-quoted '{"a":{"password":"hunter2xyz"},"b":1}' hunter2xyz`, then the exact-line assert `{"a":{"password":"<redacted>"},"b":1}` (same shape as the existing `-kept` asserts); and `row json-unquoted '{"a":{"password":hunter2xyz},"b":1}' hunter2xyz` with no exact-line assert (Q6's over-redaction is not pinned).
- [ ] Add rows, each `row <name> '<stderr line>' <secret>...` with the exact-line assert named in brackets where one is given:
  - `dq-tail` `'"password":"ab,cd;ef&gh"'` secrets `cd;ef` `ab,cd` [`"password":"<redacted>"`]
  - `dq-spaces` `'password: "my long pass" next'` secret `long pass` [`password: "<redacted>" next`]
  - `sq-spaces` `"PASSWORD='a b c' x"` secret `a b c` [`PASSWORD='<redacted>' x`]
  - `dq-unclosed` `'password: "unclosed value here'` secret `unclosed` [`password: "<redacted>`]
  - `unquoted-tail` `'password=p@ss;word'` secrets `;word` `p@ss` [`password=<redacted>`]
  - `escaped-secret` `'{"response":"{\"client_secret\":\"GOCSPX-ZZ\"}"}'` secret `GOCSPX` [`{"response":"{\"client_secret\":\"<redacted>\"}"}`]
  - `escaped-two-fields` `'{"response":"{\"client_secret\":\"GOCSPX-ZZ\",\"other\":\"keep\",\"password\":\"hunter2\",\"x\":1}"}'` secrets `GOCSPX` `hunter2` [`{"response":"{\"client_secret\":\"<redacted>\",\"other\":\"keep\",\"password\":\"<redacted>\",\"x\":1}"}`] — the `\"other\":\"keep\"` field must survive
  - `escaped-unclosed` `'\"password\":\"unclosed'` secret `unclosed` [`\"password\":\"<redacted>`]
  - `escaped-cookie` `'{\"cookie\":\"SID=abc\",\"a\":1}'` secret `SID=abc` [`{\"cookie\":\"<redacted>`]
  - `url-fragment` `'https://x/cb#access_token=AbCdEf&token_type=Bearer'` secret `AbCdEf` [`https://x/cb#access_token=<redacted>&token_type=Bearer`]
  - `oauth-url-with-key` `'https://accounts.google.com/o/oauth2/auth?key=AAA&login_hint=alice@example.com&client_secret_hint=zz'` secrets `alice` `AAA` `zz` [`https://accounts.google.com/o/oauth2/auth?<redacted>`] (the F1 regression: it fails today with `?<redacted><redacted>&login_hint=…`)
  Mind how the existing `row` and `unusable_case` helpers write and read a line (a backslash, a `{`); if a helper rewrites the line, quote it the way the existing `auth-json` row does.
- [ ] Add `'password=""'` and `"password=''"` to the unchanged-lines loop.
- [ ] `tests/track.test.sh`, `cause_redacts_every_credential_form`: add `redact_row` rows `dq-tail` (`'gh: "password":"ab,cd;ef&gh"'` → `'"password":"<redacted>"'`, secrets `cd;ef`), `unquoted-tail` (`'gh: password=p@ss;word'` → `'password=<redacted>'`, secrets `;word`), `escaped-secret` (the escaped line above, in `redact_row`'s form), `url-fragment`.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test` fails, the output names the new rows (`dq-tail`, `unquoted-tail`, `escaped-secret`, `url-fragment`, `oauth-url-with-key` and the rest) as not redacted or not kept, and the only other failure is `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127 against 15), which also fails on the merge base.

### Task 6 — The rules, the `redact_text` order, the comment, the stamp

**Files:** `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `scripts/review.sh`.

- [ ] In the template's `redact_credentials`, replace round 1's three added lines with the nine lines of "Rule text" above; update the comment above the function to match the rules: a `Cookie` or `Set-Cookie` line needs a colon (a quote or backslash may come before it) and is redacted to its end; a value after a keyword is redacted up to its closing quote when it opens with one (a quote that never closes: to the end of the line), otherwise up to a space, quote or `&`, also in the JSON-escaped form; the URL query or fragment forms.
- [ ] Copy the function (comment and body) byte for byte into `scripts/review.sh`; replace `redact_text` and its comment there as shown.
- [ ] `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. `git diff --stat` lists the template, the manifest, `.devcontainer/codeo-track.sh` and `scripts/review.sh` only.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test template-manifest containers` leaves only the known unrelated failure. Then, as in round 1, delete each of the nine lines in turn from `scripts/review.sh` (back it up with `cp`, restore with `cp`, and check `git diff`), run `bash tests/run.sh review.test`, and expect a failure in the rows of that line each time (`escaped-*` rows for the two escaped lines, `dq-*` for the double-quoted, `sq-spaces` for the single-quoted, `unquoted-tail`/`password`/`api-key` for the unquoted, `cookie`/`escaped-cookie`, `url-*`); then move the OAuth-URL `sed` back behind `redact_credentials` and expect `oauth-url-with-key` to fail.

### Task 7 — Documentation and the changelog

**Files:** `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`, `changelog.d/433.md`.

- [ ] `tests/review-docs.test.sh`, `diagnostics`: first assert, in the "When agy does not run" section, `'closing quote'` and `'fragment'` and `'JSON-escaped'`, and in the unusable-output entry of `docs/troubleshooting.md`, `'fragment'`; run `bash tests/run.sh review-docs` and see the new asserts fail.
- [ ] `docs/review-engine.md`, "The exit-14 line and its log": the redaction sentence names the value rule as: the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key` and `secret_access_key` (so `x-api-key`, `client_secret` and `AWS_SECRET_ACCESS_KEY` too) when `=` or `:` follows, up to the closing quote when it opens with a quote and otherwise up to a space, quote or `&`, in plain and in JSON-escaped text; the rest of a `Cookie:` or `Set-Cookie:` line; the value of `code`, `access_token`, `refresh_token`, `id_token` and `key` in a URL query or fragment; and it says the OAuth sign-in URL's whole query is replaced. The limits sentence says: a bare `key`, a `code` outside a URL, a `Cookie` without a colon and a value that is unquoted and holds a space are not covered; an unquoted value takes everything up to the next space, quote or `&`, so `,`, `;`, `}` and `)` after it are redacted with it; a `Cookie` line is redacted to its end, JSON on that line included.
- [ ] `docs/troubleshooting.md`: the tracking-comment entry (line 41) says the first line of `gh`'s answer is redacted with the shared credential rules, which are GitHub tokens, `Authorization`, `Bearer` and `token` values, URL passwords, 40 or more hex digits and the forms the exit-14 log lists for keys, passwords, secrets, cookies and URL-query or fragment tokens; it names no Google form and no home-directory rewrite there. The unusable-output entry's parenthesis says "among others" and links to the full list.
- [ ] `changelog.d/433.md`: the bullet names every keyword (`api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key`, `secret_access_key`), the quoted and JSON-escaped forms, the URL query or fragment, and ends `(#433)`; a second bullet says the Google OAuth sign-in URL is redacted ahead of the shared rules, so a `key` or `code` parameter in it no longer exposes the rest of the query. The header line stays.
- [ ] **Proof of done.** `bash tests/run.sh review-docs changelog links` exits 0 and `bash tools/changelog.sh cat | grep -F '(#433)'` prints both bullets.

### Task 8 — Whole suite and shellcheck

- [ ] **Proof of done.** `shellcheck -S warning scripts/review.sh .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/review.test.sh tests/track.test.sh tests/review-docs.test.sh` exits 0, `bash scripts/containers.sh --check` exits 0, and `bash tests/run.sh` leaves only `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, which fails the same way on the merge base `6d7dad7`.

### What QC findings round 2 answers

| Finding | Where |
|---|---|
| F1 OAuth regression (blocking) | `redact_text` reorder, Task 6; row `oauth-url-with-key`, Task 5 |
| F2 quoted values leak (blocking) | Q5, Q6; rules 6 and the unquoted rule, Task 6; rows `dq-*`, `sq-spaces`, `unquoted-tail`, Task 5 |
| F3 troubleshooting wording (blocking) | Task 7 |
| F4 JSON-escaped (non-blocking) | Q7; escaped rules, Task 6; `escaped-*` rows |
| F5 lost parenthesis | accepted with Q6; stated in the plan and the docs |
| F6 `Cookie` to end of line | kept (Q3); stated in the docs |
| F7 URL fragment | Q8; `[?&#]` anchor; row `url-fragment` |
| F8 comment, changelog | Tasks 6 and 7 |
| F9 partial list | Task 7 |

## Round 3 — answering QC round 3

### Decisions (my calls; no question was needed)

- **F11, a value quoted differently from its name (blocking).** After the keyword, every value rule accepts an optional quote of either kind, plain or escaped (`\\?["']?`), instead of the one quote that matches the value's. `"password": 'SECRETVAL'` gives `"password": '<redacted>'`; `'password': "SECRETVAL"` gives `'password': "<redacted>"`; `{'api_key': "SECRETVAL"}` gives `{'api_key': "<redacted>"}`.
- **F12, a value that opens with an escaped quote (blocking).** The same change lets the escaped-value rules fire when the name has no quote after it: `{"cmd":"export PASSWORD=\"abc def\""}` gives `{"cmd":"export PASSWORD=\"<redacted>\""}`, and `password=\"abc\" next` gives `password=\"<redacted>\" next`. The unquoted rule no longer takes a lone backslash before a quote: its first character is anything but a space, quote, `&` or backslash, or a backslash followed by anything but `"`.
- **F13, an escaped quote inside a plain double-quoted value (taken in; it costs one character class).** The plain double-quoted value is `([^"\\]|\\.)+`, so `\"` inside it does not end it: `"password":"a\"b" "x":1` gives `"password":"<redacted>" "x":1`, and `"password":"abc\\" "u":"v"` keeps `"u":"v"`.
- **F14, more than one level of JSON escaping (documented, not covered).** `{\\\"password\\\":\\\"SECRETVAL\\\"}` stays unchanged. Covering every depth needs a back-reference in the pattern, which POSIX ERE does not promise. The docs say "one level of JSON escaping" and list deeper escaping among the limits.
- **F15, a short JSON `access_token` (out of scope).** It is the old `token` rule's 20-character floor, outside this diff; recorded in the dossier as later work for `/codeo:issue`.
- **Options rejected:** one rule per name-quote/value-quote pair (eight more lines for the same effect); a back-reference to match the opening quote (not portable ERE); making the unquoted rule accept a leading quote (it would then eat the closing quote and what follows).

### Rule text (replaces round 2's nine lines)

Nine lines again, in the same order, between the `token` rule and the `://` rule. As they must stand in the single-quoted program:

```
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]\\?["'"'"']? *: *\\?["'"'"']?)[^ ].*#\1\2<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*\\")([^\\]|\\[^"])+\\"#\1<redacted>\\"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*\\")([^\\]|\\[^"])+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*")([^"\\]|\\.)+"#\1<redacted>"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*")([^"\\]|\\.)+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*'"'"')[^'"'"']+'"'"'#\1<redacted>'"'"'#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*'"'"')[^'"'"']+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[ ]*[=:][ ]*)(\\[^"]|[^ "'"'"'&\\])[^ "'"'"'&]*#\1<redacted>#g
        s#([?&#]([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>]*#\1<redacted>#g
```

Changes from round 2: every value rule's head is now `((keywords)\\?["']?[ ]*[=:][ ]*`; the plain double-quoted value is `([^"\\]|\\.)+`; the unquoted value is `(\\[^"]|[^ "'&\\])[^ "'&]*`. The `Cookie` and URL lines are unchanged. `redact_text` is unchanged. I ran these nine lines with GNU `sed` on 20 lines (the F11-F13 shapes above, the two-escaped-fields line, empty `""`/`''`, the unclosed forms, the six issue forms, the stay-lines), and then ran the real `tests/review.test.sh` and `tests/track.test.sh` in a scratch worktree with all three copies changed: the only failure was the known unrelated case. One visible difference: `password=\abc def` now redacts `\abc` as before, and a value that is only a backslash before a quote is left to the escaped rule.

### Global Constraints (round 3)

- Rounds 1 and 2's constraints stand: one function body in three byte-identical copies (template first, then `containers.sh --stamp` and `--force`; the stamp goes 17 → 18), POSIX ERE only, `[Aa]` classes, `#` delimiter.
- **Invariants:** none configured. **Documentation moved:** `docs/review-engine.md` (the redaction and limits sentences), `changelog.d/433.md`; `docs/troubleshooting.md` needs no change (it links to the list). No wiki module.
- **Footprint:** the same eleven files. **Overlap:** #473 shares `scripts/review.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh` (answered *proceed and coordinate*: `implement.md` Q1, `qc.md` Q3); #403 has merged.
- No task needs the shared environment; none runs on the engineer's host.

### Task 9 — Failing rows first (tests only)

**Files:** `tests/review.test.sh`, `tests/track.test.sh`.

- [ ] In `run_unusable_output_redacts_every_credential_form`, add rows in the existing `row <name> '<line>' <secret>...` shape, each followed by its exact-line `-kept` assert (in brackets):
  - `mixed-dq-sq` `"password": 'SECRETVAL'` secret `SECRETVAL` [`"password": '<redacted>'`]
  - `mixed-sq-dq` `'password': "SECRETVAL"` secret `SECRETVAL` [`'password': "<redacted>"`]
  - `mixed-dict` `{'api_key': "SECRETVAL"}` secret `SECRETVAL` [`{'api_key': "<redacted>"}`]
  - `mixed-two` `"password":'abc1' and secret="def2"` secrets `abc1` `def2` [`"password":'<redacted>' and secret="<redacted>"`]
  - `escaped-after-eq` `{"cmd":"export PASSWORD=\"abc def\""}` secret `abc def` [`{"cmd":"export PASSWORD=\"<redacted>\""}`]
  - `escaped-after-eq-tail` `password=\"abc\" next` secret `abc` [`password=\"<redacted>\" next`]
  - `dq-inner-escape` `"password":"a\"bcd" "x":1` secret `bcd` [`"password":"<redacted>" "x":1`]
  - `dq-escaped-backslash` `"password":"abc\\" "u":"v"` secret `abc` [`"password":"<redacted>" "u":"v"`]
  Quote each line so the bytes reach the stub unchanged (the helpers write with `printf '%s'`).
- [ ] Add no row for text escaped more than once (F14): that limit is documented in Task 11, not pinned by a test.
- [ ] `tests/track.test.sh`, `cause_redacts_every_credential_form`: `redact_row` rows `mixed-dq-sq` (`'gh: "password": '"'"'SECRETVAL'"'"''` → `"password": '<redacted>'`), `escaped-after-eq` (`'gh: password=\"abc\" next'` → `password=\"<redacted>\" next`), `dq-inner-escape`.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test` fails, naming every new row as not redacted or not kept; the only other failure is `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`.

### Task 10 — The rules in all three copies, the comment, the stamp

**Files:** `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `scripts/review.sh`.

- [ ] In the template's `redact_credentials`, replace round 2's nine lines with the nine above, byte for byte. Update the comment: the name may be followed by a quote of either kind, plain or escaped, whatever quotes the value; a `\"` inside a double-quoted value does not end it; one level of JSON escaping.
- [ ] Copy the function (comment and body) byte for byte into `scripts/review.sh`. `bash scripts/containers.sh --stamp`, then `--force`. `git diff --stat` lists those four files only.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test template-manifest containers` leaves only the known unrelated failure; `bash scripts/containers.sh --check` exits 0; the three function bodies are identical (`diff` of the sed-extracted bodies). Then, with `scripts/review.sh` backed up by `cp` and restored after: put round 2's head `"?` back in the double-quoted line and see `mixed-sq-dq` fail; put `[^"]+` back as its value and see `dq-inner-escape` fail; put round 2's unquoted line back and see `escaped-after-eq-tail` fail. `git diff -- scripts/review.sh` is empty afterwards.

### Task 11 — Documentation and the changelog

**Files:** `docs/review-engine.md`, `tests/review-docs.test.sh`, `changelog.d/433.md`.

- [ ] `tests/review-docs.test.sh`, `diagnostics`: first assert `'one level'` in the "When agy does not run" section; run `bash tests/run.sh review-docs` and see it fail.
- [ ] `docs/review-engine.md`, "The exit-14 line and its log": the value sentence says the name may be quoted or not, in either quote, independently of the value; a quoted value is redacted up to its closing quote, an escaped quote inside it included; "in plain text and in one level of JSON escaping". The limits sentence adds: text escaped more than once is not covered.
- [ ] `changelog.d/433.md`: the first bullet says "one level of JSON escaping" and "whatever quotes the name". Both bullets still end `(#433)`.
- [ ] **Proof of done.** `bash tests/run.sh review-docs changelog links` exits 0.

### Task 12 — Whole suite and shellcheck

- [ ] **Proof of done.** `shellcheck -S warning` on the six changed scripts and tests exits 0, `bash scripts/containers.sh --check` exits 0, and `bash tests/run.sh` leaves only `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`.

### What QC round 3's findings get

| Finding | Where |
|---|---|
| F11 mixed quotes (blocking) | head `\\?["']?`, Task 10; rows `mixed-*`, Task 9 |
| F12 escaped quote first (blocking) | same head plus the unquoted line, Task 10; rows `escaped-after-eq*` |
| F13 escaped quote inside a value | `([^"\\]|\\.)+`, Task 10; rows `dq-inner-escape`, `dq-escaped-backslash` |
| F14 deeper escaping | documented, Task 11 |
| F15 short JSON `access_token` | out of scope; later work via `/codeo:issue` |

## Round 4 — answering QC round 4

### Decisions (my calls; no question was needed)

- **F16, an escaped quote inside a JSON-escaped value (blocking): fix the rule, not the sentence.** The issue says a missed credential is worse than over-redaction, and round 3's sentence is what a reader expects. In one level of JSON escaping an inner quote is written `\\\"` and an inner backslash `\\\\`. The escaped rules' value becomes a list of tokens: `\\\"`, `\\\\`, two backslashes and a non-backslash (an inner `\n`), one backslash and a character that is neither `"` nor a backslash, or any non-backslash. The value still ends at the first `\"` that is not part of such a token. `{\"password\":\"a\\\"b LEAK56\"}` gives `{\"password\":\"<redacted>\"}`.
- **F17, a tab, `=>` or `==` between name and value (taken in; it is the same head).** The separator is `[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*`: any whitespace, one or more of `=` and `:`, an optional `>`. An unquoted value's first character is no longer whitespace, `=`, `:` or `>`, so the rule cannot take a piece of the separator as the value. `password:<TAB>"LEAK40 x"` gives `password:<TAB>"<redacted>"`; `"password" => "LEAK43"` gives `"password" => "<redacted>"`; `password=='LEAK35'` gives `password=='<redacted>'`.
- **An escaped single quote first (recorded in rounds 2-4; taken in, one optional backslash).** The single-quoted rules accept `\'` as the opening quote: `PASSWORD=\'abc def\'` gives `PASSWORD=\'<redacted>'`. An escaped quote inside a single-quoted value still ends it, and the docs keep saying so.
- **F18, the lost separator (docs only).** The limits sentence says the `,`, `;`, `}` or `)` after an unquoted value goes with it, so `"password": null, "api_key"` loses its comma.
- **Not covered, documented:** text escaped more than once (F14). **Out of scope:** the short JSON `access_token` (F15).
- **Options rejected:** narrowing the sentence and listing F16 as a limit (leaves a leak the rule can close in one class); a back-reference; treating every `\"` after an even run of backslashes as closing (ERE cannot count).

### Rule text (replaces round 3's nine lines)

Nine lines, same order, same place. As they must stand in the single-quoted program:

```
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]\\?["'"'"']? *: *\\?["'"'"']?)[^ ].*#\1\2<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*\\")(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+\\"#\1<redacted>\\"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*\\")(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*")([^"\\]|\\.)+"#\1<redacted>"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*")([^"\\]|\\.)+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*\\?'"'"')[^'"'"']+'"'"'#\1<redacted>'"'"'#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*\\?'"'"')[^'"'"']+$#\1<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy])\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)(\\[^"'"'"']|[^[:space:]"'"'"'&=:>\\])[^ "'"'"'&]*#\1<redacted>#g
        s#([?&#]([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>]*#\1<redacted>#g
```

Changes from round 3: the separator in the eight heads' common part (the `Cookie` line is unchanged); the escaped rules' value class (lines 2 and 3); `\\?` before the opening `'` (lines 6 and 7); the unquoted line's first character (line 8). The URL line and `redact_text` are unchanged. `[[:space:]]` is POSIX and works in GNU and BSD `sed -E`. Verified: I ran these nine lines and round 3's side by side on 171 lines (every `row` and `redact_row` line in the two test files plus 60 adversarial lines); they differ on 14 lines, each one a leak closed or a separator kept, and on no line does round 4 leave unredacted what round 3 redacted. Then I ran the real `tests/review.test.sh` and `tests/track.test.sh` in a scratch worktree with all three copies changed: the only failure was the known unrelated case.

### Global Constraints (round 4)

- Earlier rounds' constraints stand: one function body in three byte-identical copies (template first, then `containers.sh --stamp` and `--force`; the stamp goes 18 → 19), POSIX ERE only, `[Aa]` classes, `#` delimiter. The comment line `# Copied byte for byte from .devcontainer/codeo-track.sh …` above the function in `scripts/review.sh` stays.
- **Invariants:** none configured. **Documentation moved:** `docs/review-engine.md` (the value and limits sentences), `changelog.d/433.md` only if its bullet contradicts; `docs/troubleshooting.md` needs no change. No wiki module.
- **Footprint:** the same eleven files. **Overlap:** #473 as before (answered *proceed and coordinate*).
- No task needs the shared environment; none runs on the engineer's host.

### Task 13 — Failing rows first (tests only)

**Files:** `tests/review.test.sh`, `tests/track.test.sh`.

- [ ] In `run_unusable_output_redacts_every_credential_form`, add rows in the existing shape, each followed by its exact-line `-kept` assert (in brackets). Write each line so the bytes below reach the stub (single-quoted where it holds backslashes; `$'\t'` spliced in for the tab):
  - `escaped-inner-quote` `{\"password\":\"a\\\"b LEAK56\"}` secret `LEAK56` [`{\"password\":\"<redacted>\"}`]
  - `escaped-inner-quote-json` `{"response":"{\"password\":\"p\\\"q LEAK57 more\",\"x\":1}"}` secret `LEAK57` [`{"response":"{\"password\":\"<redacted>\",\"x\":1}"}`]
  - `escaped-inner-backslash` `{\"password\":\"abc\\\\\",\"u\":\"v\"}` secret `abc` [`{\"password\":\"<redacted>\",\"u\":\"v\"}`] (a guard: it passes today and must keep passing)
  - `tab-separator` `password:<TAB>"LEAK40 x"` secret `LEAK40` [`password:<TAB>"<redacted>"`]
  - `arrow-separator` `"password" => "LEAK43"` secret `LEAK43` [`"password" => "<redacted>"`]
  - `double-equals` `password=='LEAK35'` secret `LEAK35` [`password=='<redacted>'`]
  - `colon-equals` `password: =LEAK36` secret `LEAK36` [`password: =<redacted>`] (the secret is already redacted today; the exact line fails until Task 14, because today the `=` goes with it)
  - `escaped-sq-first` `PASSWORD=\'abc def\'` secret `def` [`PASSWORD=\'<redacted>'`]
- [ ] `tests/track.test.sh`, `cause_redacts_every_credential_form`: `redact_row` rows `escaped-inner-quote` (`'gh: {\"password\":\"a\\\"b LEAK56\"}'` → `{\"password\":\"<redacted>\"}`), `arrow-separator`, `escaped-sq-first`.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test` fails, naming `escaped-inner-quote`, `escaped-inner-quote-json`, `tab-separator`, `arrow-separator`, `double-equals` and `escaped-sq-first` (and the three track rows) as not redacted or not kept; `colon-equals` fails only its exact-line assert; the guard row `escaped-inner-backslash` passes; the only other failure is `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`.

### Task 14 — The rules in all three copies, the comment, the stamp

**Files:** `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `scripts/review.sh`.

- [ ] In the template's `redact_credentials`, replace round 3's nine lines with the nine above, taken from this plan's code block programmatically, byte for byte. Update the comment: whitespace, one or more of `=` and `:` and an optional `>` may stand between name and value; in one level of JSON escaping an escaped quote or backslash inside the value does not end it; a single-quoted value may open with `\'`.
- [ ] Copy the function (comment and body) byte for byte into `scripts/review.sh`, keeping the `# Copied byte for byte …` line above it. `bash scripts/containers.sh --stamp`, then `--force`. `git diff --stat` lists those four files only.
- [ ] **Proof of done.** `bash tests/run.sh review.test track.test template-manifest containers` leaves only the known unrelated failure; `bash scripts/containers.sh --check` exits 0; the three function bodies are identical. Then, on a scratch copy of the function (never the repository files): put round 3's value class `([^\\]|\\[^"])+` back in line 2 and see `escaped-inner-quote` leak; put round 3's separator `[ ]*[=:][ ]*` back in line 4 and see `arrow-separator` leak; remove `\\?` before `'` in line 6 and see `escaped-sq-first` leak.

### Task 15 — Documentation

**Files:** `docs/review-engine.md`, `tests/review-docs.test.sh`, `changelog.d/433.md`.

- [ ] `tests/review-docs.test.sh`, `diagnostics`: first add `'=>'` to the asserts on the "When agy does not run" section; run `bash tests/run.sh review-docs` and see it fail.
- [ ] `docs/review-engine.md`, "The exit-14 line and its log": the value sentence says whitespace, `=`, `:`, `==` or `=>` may separate name and value; the double-quoted sentence stays (it is now true in one level of JSON escaping too); a single-quoted value may open with an escaped quote. The limits sentence says the `,`, `;`, `}` or `)` after an unquoted value is redacted with it, so a following separator is lost; it keeps "text that is JSON-escaped more than once" and "an escaped quote inside a single-quoted value ends it". Present tense, no issue number.
- [ ] `changelog.d/433.md`: leave it unless a bullet contradicts the rules; both bullets end `(#433)`.
- [ ] **Proof of done.** `bash tests/run.sh review-docs changelog links` exits 0.

### Task 16 — Whole suite and shellcheck

- [ ] **Proof of done.** `shellcheck -S warning` on the six changed scripts and tests exits 0, `bash scripts/containers.sh --check` exits 0, and `bash tests/run.sh` leaves only `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`.

### What QC round 4's findings get

| Finding | Where |
|---|---|
| F16 escaped inner quote in escaped JSON (blocking) | lines 2-3's value class, Task 14; rows `escaped-inner-*`, Task 13 |
| F17 tab, `=>`, `==` | the separator, Task 14; rows `tab-separator`, `arrow-separator`, `double-equals`, `colon-equals` |
| F18 lost separator | the limits sentence, Task 15 |
| escaped single quote first | lines 6-7, Task 14; row `escaped-sq-first` |
| F14, F15 | documented limit; out of scope |

## Footprint

```
files:      scripts/review.sh, .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/review.test.sh, tests/track.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, docs/plans/2026-12-17-redact-generic-credential-forms-433.md, changelog.d/433.md
wiki:       none
exclusive:  none
sequenced:  beside #403 — docs/troubleshooting.md, disjoint entries (qc.md Q1); beside #403 — templates/containers.manifest, restamped by whichever merges second (qc.md Q2); beside #473 — scripts/review.sh, docs/review-engine.md, docs/troubleshooting.md, tests/review-docs.test.sh, disjoint functions and paragraphs (implement.md Q1, qc.md Q3)
```

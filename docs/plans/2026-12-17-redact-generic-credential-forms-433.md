# Redact generic credential forms in the shared credential redaction — Implementation Plan (#433)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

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

## Footprint

```
files:      scripts/review.sh, .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/review.test.sh, tests/track.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, docs/plans/2026-12-17-redact-generic-credential-forms-433.md, changelog.d/433.md
wiki:       none
exclusive:  none
sequenced:  none
```

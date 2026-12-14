# Close the remaining gaps in the tracker's credential redaction — Implementation Plan (#387)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Rounds.** Tasks 1 and 2 are done (round 1: commits `f3e349a`, `123d1e4`, `63454b2`). Task 3 is round 2, written after QC's round 1 (`.codeo/387/qc.md`, findings F1 to F5). Only Task 3 is open.

**Goal:** The ` (gh: <cause>)` text that `codeo-track.sh` prints never carries a credential in the four shapes #371 left open (a JSON-quoted or space-before-colon `Authorization` header, a quoted value after `token`, a URL password holding `/`), leaves the credential-free line `authorization: required for this endpoint` as it is, and the two pages that describe the redaction say what the code does.

**Architecture:** The six `sed -E` rules in `gh_cause` (`.devcontainer/codeo-track.sh`, lines 200-222) move into a function of their own, `redact_credentials`, that reads standard input and writes standard output and does nothing else. `gh_cause` calls it between the control-character clean-up and the cut at 200 characters, in the order it has today. Three of the six rules change (the `Authorization` rule, the `token` rule, the URL rule); the other three stay byte for byte. #373 copies the one function into `scripts/review.sh`.

```mermaid
flowchart LR
    A[first line of gh stderr] --> B[tab to space, control chars dropped, one leading 'gh: ' dropped]
    B --> C["redact_credentials (stdin to stdout, six rules)"]
    C --> D[cut to 200 characters]
    B -->|unredacted line| E{write and 403/404?}
    D --> F["(gh: CAUSE)"]
    E -->|yes| G[append the fine-grained token hint]
    G --> F
```

**Tech Stack:** Bash 3.2-portable shell; `sed -E` with only POSIX ERE (GNU and BSD `sed`; no `\b`, no `I` flag); the repository's shell suite (`tests/track.test.sh` with its stub `gh`).

**Spec:** none — a bug fix; the reasoning is in this document and in `.codeo/387/plan.md` (Q1-Q5).

**Decisions.**

- **Rule 3, the `Authorization` header (Q1, the engineer's choice).** The name may be followed by a quote and spaces before the colon (`"Authorization":`, `Authorization :`), and a quote may follow the colon. Everything after it to the end of the line is still redacted, a `Bearer`, `Basic` or `token` scheme word kept, as today. The one exemption is a line whose tail after the colon is three or more words of lowercase letters only, optionally followed by ` (HTTP nnn)`: a header value is a single word, a scheme and a word, or holds a digit, a capital or punctuation, so it never has that shape. Where a rule cannot tell, it redacts. **Accepted limit:** a credential that is three or more all-lowercase words separated by spaces is printed as it is. The exemption applies only when the line holds no earlier `au` (any case) before the header name, so a line with a second `Authorization:` before the prose is redacted whole.
- **Rule 4, the value after `token` (my call).** The separators after `token` (spaces, `=`, `:`) gain `"` and `'`, so `token "abc…"` and `{"token":"abc…"}` are redacted and the quote is kept. The value's first character class and the 20-character floor are unchanged, so a path after `token:` and the words of `Resource not accessible by personal access token (HTTP 403)` stay.
- **Rule 5, the URL userinfo (Q2, the engineer's choice).** From `://`: a run of characters other than `/`, `@` and space; then optionally a `:` and a run of characters other than `@` and space; then `@`. So a `/` is allowed only after a `:`. `https://user:pa/ss@github.com/x` is redacted; `https://github.com/x/y?q=a@b.com` is unchanged. **Accepted over-redaction, on the safe side:** `https://github.com:443/x?q=a@b.com` becomes `https://<redacted>@b.com`, and so does `https://github.com?q=a@b.com` as today. Rejected: everything up to the last `@` (hides every URL with an `@` in its path), and a numeric-port exemption (leaks `https://user:443/x@host`).
- **One shared piece of code (Q5, the engineer's choice; the issue's last requirement).** `redact_credentials` holds the rules and nothing else, so #373 copies one block. #387 merges first.
- **`marker-cut-long` (Q3, the engineer's choice).** The fixture #371 left (`$pad` plus 15 `x`, then the 40-hex secret) already reaches the cut, so it is kept. The new assertion `marker-cut-long` proves the printed cause is exactly 200 characters, and the task shows it can fail by shortening the fixture in a scratch copy.
- **Redact, then cut (unchanged).** The cut at 200 characters stays after the redaction.
- **Rules 1, 2 and 6, the order, the hint and the cut are not touched** (the GitHub prefixes, `Bearer <word>` in any letter case, 40 or more hex digits).
- **`templates/containers.manifest` is shared with #367 (Q4, the engineer's choice: proceed and coordinate).** The manifest has one line per file; this plan changes the `codeo-track.sh` line (revision 10 to 11, new hash), #367 changes other lines. If a merge conflicts there, the second to merge re-runs `bash scripts/containers.sh --stamp`.
- **Round 2: rule 5 runs to the last `@` again (QC F1).** Round 1's rule kept `@` out of both runs, so it stopped at the first `@` and printed what followed: `https://me@corp.com:hunter2@github.com/o/r.git` showed `hunter2`, which the code before this issue redacted. Now: from `://`, a run with no `/` or space, then optionally a `:` and a run with no space, then `@`, the longest match. Without a `:` before the first `/` that is the last `@` before that `/` (the rule before this issue); with one, the last `@` before the next space, so a password may hold `/` or `@`. Q2's answer stands (a `/` only after a `:`). **Accepted over-redaction:** a URL with a `:` before its first `/` and any later `@` loses everything up to that `@` (`https://github.com:443/x?q=a@b.com`, and `https://user:pa/ss@github.com/x?q=a@b.com` becomes `https://<redacted>@b.com`).
- **Round 2: the prose exemption needs the name once on the line (QC F2, F3).** Round 1's guard tried to say "no `au` earlier on the line" with a two-characters-at-a-time prefix class; a letter `a` glued before the name slipped through it and `metaAuthorization: s3cr3tvalue authorization: required for this endpoint` was printed whole. The prefix class is dropped. A line on which the name `authorization` (any letter case) occurs twice is always redacted from the first header; a line with the name once is exempt when its tail is the three-or-more-lowercase-words shape. What comes before the name does not matter, because rule 3 only ever redacts what follows it, so `unauthorized: authorization: required for this endpoint` is kept and the pages' sentence becomes true.
- **Round 2: a lowercase scheme word is not prose (QC F4).** A tail that starts `bearer `, `basic ` or `token ` is redacted, scheme word kept, so `authorization: basic secret word here` no longer passes as a sentence. The accepted limit from Q1 narrows to: three or more all-lowercase words whose first is not one of those three.
- **Round 2: the single-quote branch gets fixtures (QC F5).** `token='…'` and `Authorization: '…'` rows are added. Not taken: `authorization="…"` with `=` for the colon (outside the issue's table; left for `/codeo:triage`), and the `)` assumption of `marker-cut-long` (true for its fixture).
- **Round 2: three branch commands, POSIX labels.** The two "always redact" conditions and the exemption are three address lines with `b header` / `b rest` and the labels `:header` and `:rest` around rule 3, in place of one long `/re/!s`. Labels and `b` are POSIX `sed`; each label is on its own line (BSD `sed` reads a label to the end of the line).

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **The program, in this order, inside `redact_credentials`** (verified with GNU `sed -E` on the 28 existing rows of `cause_redacts_every_credential_form`, with `auth-prose` changed as below, and on the new rows):

  | # | Rule | Replacement |
  |---|---|---|
  | 1 | `(ghp_\|gho_\|ghu_\|ghs_\|ghr_\|github_pat_)[A-Za-z0-9_]*` | `<redacted>` (unchanged) |
  | 2 | `([Bb][Ee][Aa][Rr][Ee][Rr]) +[^ ]+` | `\1 <redacted>` (unchanged) |
  | 3 | `([Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]["']? *: *["']?)(([Bb][Ee][Aa][Rr][Ee][Rr]\|[Bb][Aa][Ss][Ii][Cc]\|[Tt][Oo][Kk][Ee][Nn]) +)?[^ ].*`, skipped by the branch lines below (round 2) | `\1\2<redacted>` (no `g`: the tail is eaten) |
  | 4 | `([Tt][Oo][Kk][Ee][Nn])([ =:"']+)[A-Za-z0-9_+-][A-Za-z0-9_.~+/=-]{19,}` | `\1\2<redacted>` (global) |
  | 5 | `://[^/ ]*(:[^ ]*)?@` (round 2; round 1 was `://[^/@ ]*(:[^@ ]*)?@`) | `://<redacted>@` (global) |
  | 6 | `[0-9A-Fa-f]{40,}` | `<redacted>` (unchanged) |

  Round 2: rule 3 is preceded by three lines and followed by a label, with `NAME` standing for `[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]`:

  ```
  /NAME.*NAME/b header
  /NAME ?: ?(bearer|basic|token) /b header
  /NAME ?: ?([a-z]+ +){2,}[a-z]+( \(HTTP [0-9]{3}\))?$/b rest
  :header
  <rule 3>
  :rest
  ```

  A line with the name twice, or with a lowercase scheme word first, goes to rule 3; a line whose tail is prose skips it; every other line falls through into rule 3. Rules 4 and 5 use `#` as the delimiter because both hold `/`; `-` stays last in rule 4's bracket expressions. The marker `<redacted>` holds no character a later rule matches, so the rules do not undo each other. Inside the single-quoted program a literal `'` is written `'"'"'`. The whole program was run with GNU `sed -E` on the 28 rows that predate this issue, round 1's rows and round 2's rows: all pass.
- **Nothing else changes.** First line only, tab to space, other control characters dropped, one leading `gh: ` dropped, the cut at 200 after the redaction, the hint matched on the unredacted line, the message formats and exit codes. A cause with no credential is byte for byte today's, apart from the exemption in rule 3 (which keeps more) and rule 6.
- **Bash 3.2 and macOS.** POSIX ERE only; no `${v,,}`, `mapfile` or `declare -A`.
- **Two copies.** `.devcontainer/codeo-track.sh` and `templates/containers/.devcontainer/codeo-track.sh` differ only in the `@REPO_SLUG@` / `@CODENAME@` placeholder lines. The template is edited, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (revision 10 → 11 in round 1, 11 → 12 in round 2; manifest rewritten) and `bash scripts/containers.sh --force` (this repository's copy).
- **Out of scope:** other environments' secrets (cloud keys, npm tokens); `review.sh` and its copy of the rules (#373); `redact_stream` and `redact_url` in the launcher scripts.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. No wiki module: no wiki page changes. No exclusive resource: nothing under `skills/**`.
- **Documentation moved by the change** (Task 2): `.devcontainer/README.md` (the tracker paragraph, line 732), `docs/home-checkout.md` (line 160) and the changelog fragment `changelog.d/387.md`. `docs/troubleshooting.md` says only "with credentials replaced by `<redacted>`", which stays true. No diagram changes.
- **Proof of done** is a command of the `shell` suite. The suite has no single-test filter; `bash tests/run.sh <pattern>` runs the test files whose name contains the pattern, and `bash tests/run.sh` is the whole suite.

## Review Focus

Each is pinned by a row or an assertion in Task 1.

1. `authorization: required for this endpoint`, with and without ` (HTTP 401)`, keeps its words, and the same words after `HTTP 403: ` keep the hint.
2. A line with a credentialed `Authorization:` before a prose `authorization:` is still redacted from the first.
3. A header with a one-word value, a scheme and a word, or a digit or capital in it (`Authorization: s3cr3tvalue`, `Authorization: abcdefXYZ rejected`, `authorization: basic hunter`, the `Digest` and `Negotiate` rows) is still redacted.
4. A URL with an `@` after a `/` (`https://github.com/x/y?q=a@b.com`) keeps its host and path.
5. `could not read token: /home/alice/…` and `Resource not accessible by personal access token (HTTP 403)` keep their words.
6. The cut at 200 characters still cannot leave the head of a secret (`marker-cut`, `marker-cut-secret`, `marker-cut-long`).

Round 2, each pinned by a row in Task 3:

7. A URL whose user or password holds an `@` (`https://me@corp.com:hunter2@github.com/o/r.git`, `https://user:p@ss@github.com/x`) shows nothing between `://` and the host.
8. A header name with a letter glued before it, followed by a prose `authorization:` (`metaAuthorization: s3cr3tvalue authorization: …`), is redacted from the first.
9. Prose after the name once on the line is kept whatever precedes it (`unauthorized: authorization: required for this endpoint`).
10. `authorization: basic secret word here` and `authorization: token abc def ghi` do not pass as prose.
11. Two URLs on one line are judged apart: the space between them ends the first match.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-track.sh` | add `redact_credentials`; `gh_cause` calls it; rules 3, 4 and 5 change; the comment above `gh_cause` names the forms |
| `.devcontainer/codeo-track.sh` | refreshed from the template by `containers.sh --force` |
| `templates/containers.manifest` | the `codeo-track.sh` line re-stamped by `containers.sh --stamp` (10 → 11, then 11 → 12 in round 2) |
| `tests/track.test.sh` | `auth-prose` row changed; 11 rows added; `marker-cut-long` added (round 1). Round 2: 11 rows added |
| `.devcontainer/README.md`, `docs/home-checkout.md` | the redaction sentence |
| `changelog.d/387.md` | new fragment (round 2: its revision reads 12) |

---

### Task 1: `redact_credentials` closes the four shapes (failing tests first)

Runs in this checkout. Files: `tests/track.test.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`.

**Interfaces:**
- Produces: `redact_credentials` — reads standard input, writes it to standard output with each credential replaced by `<redacted>`; takes no arguments, reads no variable, writes nothing else. `gh_cause [write]` keeps its signature and output form, ` (gh: <cause>)` or nothing.

- [x] **Step 1: Write the failing rows.** In `cause_redacts_every_credential_form` of `tests/track.test.sh`, after the `bearer-tab` row, add these `redact_row <name> <line> <expected cause> <secrets…>` rows, and change the existing `auth-prose` row to expect the line unchanged (`'authorization: required for this endpoint'`, with `'<redacted>'` as its must-not-appear):

  | Name | First line in `errtext` | Expected cause | Must not appear |
  |---|---|---|---|
  | `auth-json` | `"Authorization":"Basic dXNlcjpwdw=="` | `"Authorization":"Basic <redacted>` | `dXNlcjpwdw` |
  | `auth-space-colon` | `Authorization : Basic dXNlcjpwdw==` | `Authorization : Basic <redacted>` | `dXNlcjpwdw` |
  | `token-quoted` | `token "abcdefghijklmnopqrstuvwxyz0123"` | `token "<redacted>"` | `abcdefghij` |
  | `token-json` | `{"token":"abcdefghijklmnopqrstuvwxyz0123"}` | `{"token":"<redacted>"}` | `abcdefghij` |
  | `url-slash` | `https://user:pa/ss@github.com/x` | `https://<redacted>@github.com/x` | `pa/ss`, `user:` |
  | `url-port-query` | `see https://github.com:443/x?q=a@b.com` | `see https://<redacted>@b.com` | `github.com:443` |
  | `url-query-kept` | `see https://github.com/x/y?q=a@b.com now` | `see https://github.com/x/y?q=a@b.com now` | `<redacted>` |
  | `auth-prose-http` | `authorization: required for this endpoint (HTTP 401)` | `authorization: required for this endpoint (HTTP 401)` | `<redacted>` |
  | `auth-prose-hinted` | `gh: HTTP 403: authorization: required for this endpoint` | `HTTP 403: authorization: required for this endpoint; a fine-grained token needs Issues: Read and write` | `<redacted>` |
  | `auth-prose-after-secret` | `authorization: abc authorization: required for this endpoint` | `authorization: <redacted>` | `abc` |
  | `auth-hawk` | `authorization: hawk abcdef` | `authorization: <redacted>` | `abcdef` |

  (`redact_row` asserts the output holds `(gh: <expected>)`, so each "Expected cause" is the whole cause, from its first character to the closing parenthesis; for the two header rows that eat the tail of the line it ends at `<redacted>`.)
- [x] **Step 2: Add the `marker-cut-long` assertion** in `cause_cut_never_splits_a_secret`, after `marker-cut-secret`: with `c=${out#*'(gh: '}` and `c=${c%%')'*}`, `assert_eq marker-cut-long 200 "${#c}"`.
- [x] **Step 3: Run, expect failure.** `bash tests/run.sh track` — expected FAIL in `cause_redacts_every_credential_form` on exactly these rows: `auth-prose`, `auth-json`, `auth-space-colon`, `token-quoted`, `token-json`, `url-slash`, `url-port-query`, `auth-prose-http`, `auth-prose-hinted`. (`url-query-kept`, `auth-prose-after-secret` and `auth-hawk` pass before the change; they guard the new rules. `marker-cut-long` passes; Step 8 shows it can fail.)
- [x] **Step 4: Implement `redact_credentials` in the template.** In `templates/containers/.devcontainer/codeo-track.sh`, above `gh_cause`, add `redact_credentials() { sed -E '…'; }` holding the six rules of Global Constraints, in that order, as one single-quoted program, and replace the `sed -E` program inside `gh_cause` by `c=$(printf '%s' "$raw" | redact_credentials)`. Leave every other line of `gh_cause` as it is. Rewrite the comment above `gh_cause` to name the forms as the code now redacts them (the same list the pages carry, Task 2), and put one line above `redact_credentials` saying it is the one place the rules live.
- [x] **Step 5: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Line 2 of both copies now reads `# codeo-template: 11`.
- [x] **Step 6: Run, expect green.** `bash tests/run.sh track`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check`, and `shellcheck .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/track.test.sh` (no new finding against `main`).
- [x] **Step 7: Prove `marker-cut-long` and `marker-cut-secret` can fail**, in scratch copies, nothing committed: (a) in a copy of `tests/track.test.sh`, shorten the `marker-cut` fixture's 15 trailing `x` to 5 (the line is then too short to reach the cut) and run it; expected: `marker-cut-long` and `marker-cut` FAIL. (b) In a copy of the script, redact the cut line instead (pass `${raw:0:200}` to `redact_credentials` and delete the later `c=${c:0:200}`); expected: `marker-cut-secret` FAILs. Write both results in `implement.md`.
- [x] **Step 8: Commit** the tests and the change together (the suite stays green on every commit): `fix: redact the remaining credential shapes from the tracker's cause line (#387)`.

**Proof of done:** `bash tests/run.sh track` exits 0 with the rows and the assertion above in `tests/track.test.sh`; `bash scripts/containers.sh --check` exits 0; `diff .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh` prints only the placeholder lines it prints on `main`; `grep -c '^redact_credentials()' .devcontainer/codeo-track.sh` prints `1`.

### Task 2: Documentation, changelog fragment and the whole suite

Runs in this checkout. Files: `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/387.md`.

**Interfaces:** Consumes the behaviour of Task 1.

- [x] **Step 1: The two pages.** In `.devcontainer/README.md` (line 732) and `docs/home-checkout.md` (line 160) replace the parenthesis that lists what is redacted, with the same text in both, saying: a GitHub token (by its `ghp_`-style or `github_pat_` prefix); the word after `Bearer`; everything after `Authorization:` to the end of the line, with a `Bearer`, `Basic` or `token` scheme word kept, whether the header name is quoted (`"Authorization":`) or has spaces before the colon, except a value that is three or more words of lowercase letters (optionally followed by ` (HTTP nnn)`), which reads as a sentence and is kept; 20 or more token characters after `token`, with a quote allowed between them, unless they start like a file path (`/`, `.` or `~`); everything between `://` and the next `@` of a URL when no `/` comes before a `:` in it, which is the user and the password even when the password holds a `/`, and which can also be a host, port and path when an `@` comes later in the same URL (`https://host:443/x?q=a@b.com` loses its host); and any run of 40 or more hex digits, so a commit SHA in the message is hidden too. Say plainly that a credential written as three or more lowercase words is not recognised. Keep the rest of each sentence (the cut at 200 characters, the 403/404 hint) as it is.
- [x] **Step 2: Fragment** `changelog.d/387.md` (`CONTRIBUTING.md`: one file per issue, never `CHANGELOG.md`): header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files; codeo-track.sh template revision 11`, a blank line, then one bullet: `- The tracker's cause line now also redacts a quoted or space-before-colon Authorization header, a quoted value after "token" and a URL password that holds a "/", and keeps a credential-free line such as "authorization: required for this endpoint" as it is (#387).`
- [x] **Step 3: Whole suite.** `bash tests/run.sh`.
- [x] **Step 4: Commit** `docs: say which credential shapes the tracker's cause line redacts (#387)`.

**Proof of done:** `bash tests/run.sh` exits 0; `grep -c "three or more words of lowercase letters" .devcontainer/README.md docs/home-checkout.md` prints `1` for each file; `bash tools/changelog.sh cat` prints the #387 bullet.

### Task 3 (round 2): the URL rule to the last `@`, the exemption by "name once", fixtures and pages

Runs in this checkout. Files: `tests/track.test.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/387.md`.

**Interfaces:** `redact_credentials` keeps its contract (standard input to standard output, no arguments, no variables). `gh_cause` is not touched.

- [ ] **Step 1: Write the failing rows.** In `cause_redacts_every_credential_form` of `tests/track.test.sh`, after the `auth-hawk` row, add (each "Expected cause" is the whole cause, as in Task 1):

  | Name | First line in `errtext` | Expected cause | Must not appear |
  |---|---|---|---|
  | `url-user-at` | `https://me@corp.com:hunter2@github.com/o/r.git` | `https://<redacted>@github.com/o/r.git` | `hunter2`, `corp.com` |
  | `url-pw-at` | `https://user:p@ss@github.com/x` | `https://<redacted>@github.com/x` | `p@ss`, `ss@` |
  | `url-two` | `a https://u:p@h/x and https://github.com/x?q=a@b.com` | `a https://<redacted>@h/x and https://github.com/x?q=a@b.com` | `u:p` |
  | `auth-glued` | `metaAuthorization: s3cr3tvalue authorization: required for this endpoint` | `metaAuthorization: <redacted>` | `s3cr3tvalue` |
  | `auth-glued-a` | `aAuthorization: s3cr3tvalue authorization: required for this endpoint` | `aAuthorization: <redacted>` | `s3cr3tvalue` |
  | `auth-prose-prefixed` | `unauthorized: authorization: required for this endpoint` | `unauthorized: authorization: required for this endpoint` | `<redacted>` |
  | `auth-prose-twice` | `authorization header missing; authorization: required for this endpoint` | `authorization header missing; authorization: <redacted>` | `required for` |
  | `auth-scheme-lower` | `authorization: basic secret word here` | `authorization: basic <redacted>` | `secret word` |
  | `auth-scheme-token` | `authorization: token abc def ghi` | `authorization: token <redacted>` | `abc def` |
  | `token-single` | `token='abcdefghijklmnopqrstuvwxyz0123'` | `token='<redacted>'` | `abcdefghij` |
  | `auth-single` | `Authorization: 'abc123secret'` | `Authorization: '<redacted>` | `abc123secret` |

- [ ] **Step 2: Run, expect failure.** `bash tests/run.sh track` — expected FAIL on exactly these rows: `url-user-at`, `url-pw-at`, `auth-glued`, `auth-glued-a`, `auth-prose-prefixed`, `auth-scheme-lower`, `auth-scheme-token`. (`url-two`, `auth-prose-twice`, `token-single` and `auth-single` pass before the change; they guard it.)
- [ ] **Step 3: Implement in the template.** In `redact_credentials` of `templates/containers/.devcontainer/codeo-track.sh`: replace the single `/…/!s/…/…/` line of rule 3 by the three branch lines, `:header`, the plain `s/…/…/` of rule 3 and `:rest`, exactly as the block under the rule table gives them; replace rule 5 by `s#://[^/ ]*(:[^ ]*)?@#://<redacted>@#g`. Rules 1, 2, 4 and 6 stay byte for byte. Rewrite the comment above `redact_credentials` to match: the exemption applies when the name occurs once on the line and its tail is three or more lowercase words whose first is not `bearer`, `basic` or `token`; the URL rule runs to the last `@` before the first `/`, or before the next space when a `:` comes first.
- [ ] **Step 4: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Line 2 of both copies now reads `# codeo-template: 12`.
- [ ] **Step 5: The two pages.** In `.devcontainer/README.md` (line 732) and `docs/home-checkout.md` (line 160), the same text in both, still one line each, rewrite two clauses of the parenthesis and nothing else. The exemption: a value is kept when the name `Authorization` occurs once on the line, unquoted and with at most one space on either side of the colon, and what follows to the end of the line is three or more words of lowercase letters (optionally followed by ` (HTTP nnn)`) whose first word is not `bearer`, `basic` or `token`; a line with the name twice, or a quoted name, is always redacted; a credential written as three or more such lowercase words is not recognised. The URL: everything from `://` up to the last `@` before the first `/` or space; when a `:` comes before that `/`, up to the last `@` before the next space, so a password may hold a `/` or an `@`, and a URL with a port and a later `@` also loses its host, port and path (`https://host:443/x?q=a@b.com`). Keep the phrase `three or more words of lowercase letters`.
- [ ] **Step 6: The fragment.** In `changelog.d/387.md` change `template revision 11` to `template revision 12`; the bullet stays.
- [ ] **Step 7: Run, expect green.** `bash tests/run.sh track`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check`, `shellcheck .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/track.test.sh` (no new finding against `main`), then the whole suite, `bash tests/run.sh`. If `wiki-fingerprint.test.sh` fails on its `fast:` timing assertion while the machine is busy, run `bash tests/run.sh wiki-fingerprint` alone and report both results (QC F6: seen once under load, not reproduced alone).
- [ ] **Step 8: Commit** the tests, the code and the pages together: `fix: redact a URL credential that holds "@", and exempt Authorization prose only when the name occurs once (#387)`.

**Proof of done:** `bash tests/run.sh track` exits 0 with the eleven rows above in `tests/track.test.sh`; `bash scripts/containers.sh --check` exits 0; `sed -n 2p .devcontainer/codeo-track.sh` prints `# codeo-template: 12`; `grep -c "three or more words of lowercase letters" .devcontainer/README.md docs/home-checkout.md` prints `1` for each file; `grep -c "revision 12" changelog.d/387.md` prints `1`; `bash tests/run.sh` exits 0.

## Self-review

- **Spec coverage.** Criterion 1 (each table input; the prose line unchanged): rows `auth-json`, `auth-space-colon`, `token-quoted`, `url-slash`, `auth-prose`. Criterion 2 (existing cases pass): Task 1 Step 6. Criterion 3 (a fixture per new shape fails before): Step 3 names the nine rows. Criterion 4 (pages): Task 2 Step 1. Criterion 5 (`marker-cut-long`): Step 2 and Step 7. Key requirements: userinfo width decided and documented (Decisions, Task 2); one shared piece of code (`redact_credentials`).
- **Round 2 coverage.** QC F1: rows `url-user-at`, `url-pw-at`, `url-two`, rule 5. F2: `auth-glued`, `auth-glued-a`, `auth-prose-twice`, the `NAME.*NAME` branch. F3 (criterion 4): `auth-prose-prefixed` and Task 3 Step 5. F4: `auth-scheme-lower`, `auth-scheme-token`. F5: `token-single`, `auth-single`; the `=` form is left to triage. F6 is not this change's (Step 7 says how to report it).
- **Known limit, written in the pages:** three or more lowercase words after `Authorization:` are printed. Chosen by the engineer in Q1.

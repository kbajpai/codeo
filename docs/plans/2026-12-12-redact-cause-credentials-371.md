# Redact every credential form from the tracker's cause line — Implementation Plan (#371)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Rounds.** Tasks 1 and 2 are done (round 1: commits `59900b2`, `a45dea4`). Task 3 is done (round 2: commit `a01a7c8`). Task 4 is round 3, written after QC's round 2 (`.codeo/371/qc.md`, findings F5 to F8). Only Task 4 is open.

**Goal:** The ` (gh: <cause>)` text that `codeo-track.sh` prints never carries a credential in any of these forms: a GitHub-prefixed token, the value of an `Authorization:` header or after `Bearer`, a long value after `token`, the `user:pass@` of a URL, or a bare run of 40 or more hex digits. Everything else in the line stays as it is today.

**Architecture:** `gh_cause` (`.devcontainer/codeo-track.sh`, line 203) already works in the right order: it takes the first line of `gh`'s stderr, drops control characters and one leading `gh: `, redacts with one `sed -E`, cuts to 200 characters, and matches the 403/404 hint on the unredacted line. Only the `sed` program changes: two rules become six (round 2 widens rule 3 and narrows rule 4; the count and the order stay). The order of the steps does not change, and that order is what settles the issue's open question: the redaction sees the whole first line, so the cut can only ever split a `<redacted>` marker, never a secret.

```mermaid
flowchart LR
    A[first line of gh stderr] --> B[drop control chars and one leading 'gh: ']
    B --> C[redact: six sed rules on the whole line]
    C --> D[cut to 200 characters]
    B -->|unredacted line| E{write and 403/404?}
    D --> F["(gh: CAUSE)"]
    E -->|yes| G[append the fine-grained token hint]
    G --> F
```

**Tech Stack:** Bash 3.2-portable shell, `sed -E` with only POSIX ERE (works on GNU and BSD `sed`; no `\b`, no `I` flag), the repository's shell suite (`tests/track.test.sh` with its stub `gh`).

**Spec:** none — a bug fix; the reasoning is in this document and in `.codeo/371/plan.md` (Q1).

**Decisions.**

- **The `token <x>` rule is narrow (Q1, the engineer's choice).** A plain `token <word>` rule turns `gh`'s own "Resource not accessible by personal access token (HTTP 403)" into "token <redacted> 403)", which is why #336 dropped it. So: the value after `Authorization: <scheme>` is always redacted, and elsewhere what follows `token` (any letter case, so `GH_TOKEN=` too) and a run of spaces, `=` or `:` is redacted only when it is 20 or more characters of `A-Z a-z 0-9 _ . ~ + / = -`. Rejected: any word after `token` (damages "token authentication failed"); the header only (lets `the token glpat-… was refused` through). Accepted limit: a value shorter than 20 characters after a bare `token`, outside a header, passes through.
- **Redact, then cut (the issue's open question).** The redaction runs on the whole first line and the cut at 200 comes after it, as the code already does. Rejected: cutting first, which can leave the head of a secret that no longer matches its rule.
- **40 or more hex digits, not exactly 40.** A longer run (a 64-digit SHA-256) is replaced whole; a rule for exactly 40 would leave its last 24 digits. Commit SHAs are hidden too (the issue accepts this).
- **A URL keeps its scheme, host and path.** `https://user:pw@github.com/x` becomes `https://<redacted>@github.com/x`. A user with no password (`https://TOKEN@host`) is redacted as well, since a token is often passed that way. The launcher's `redact_stream` drops the userinfo without a marker; this script keeps the marker because the issue's first criterion asks for `<redacted>` in the secret's place. The two helpers stay separate (other scripts are out of scope).
- **Round 2: the `Authorization:` rule covers a value with no scheme (Q2, the engineer's choice; QC F1).** Round 1's rule 3 needed a scheme word, so `Authorization: s3cr3tvalue` passed through while the pages said the header's value is redacted. Now the word after `Authorization:` is always redacted; when that word is `Bearer`, `Basic` or `token` it is kept as the scheme and the word after it is redacted. Rejected: narrowing the pages only (leaves a known leak in a redaction fix); redacting the rest of the line (loses the scheme and the text after the value, and changes round 1's rows). Accepted costs: prose after the header loses one word (`authorization: required for this endpoint` reads `authorization: <redacted> for this endpoint`, pinned by a test; round 1 gave `required <redacted> this endpoint`); a scheme outside the three (`Digest …`) has its scheme word redacted and its parameters left.
- **Round 2: a file path after `token` is left alone (QC F2).** Rule 4's value may not start with `/`, `.` or `~`, so `could not read token: /home/alice/.config/gh/hosts.yml` is unchanged. A value that holds `/` further in (standard base64) is still redacted whole. Accepted limit: a base64 value whose first character is `/`.
- **Round 2: rule 5 still stops at `/` (QC F4, not taken).** Letting the userinfo run past `/` would redact credential-free URLs with `@` in the path (`https://registry.npmjs.org/@scope/pkg`). Git requires a `/` in a password to be percent-encoded, so the unencoded form is not one it produces.
- **Round 3: after `Authorization:`, everything to the end of the line is redacted (Q3, the engineer's choice; QC round 2 F6).** Round 2's rule knew three schemes and treated any other scheme word as the value, so `Authorization: Negotiate YIIsecret` printed the credential. A scheme-less value and an unknown scheme cannot be told apart by the first word. Now `Bearer`, `Basic` or `token`, in any letter case, is kept as the scheme, and everything after it (or after `Authorization:` when there is no such scheme) becomes one `<redacted>`. The header's name is matched in any letter case too. Rejected: the next two words (a third, such as a `Digest` parameter, passes); the whole header with the scheme word (loses the keyword the issue asks to keep). Accepted costs: text after the value is lost (`… token <redacted> rejected` reads `… token <redacted>`), and prose after the header is lost (`authorization: required for this endpoint` reads `authorization: <redacted>`); the 403/404 hint is not affected, since it is matched on the unredacted line.
- **Round 3: `Bearer` in any letter case (QC F5).** Rule 2 matches `BEARER abc` as well, like the scheme words of rule 3.
- **Round 3: a tab counts as a space (QC F7).** The control characters were dropped before the redaction, so a tab between `token` or `Bearer` and its value vanished and the value matched no rule. A tab is now turned into a space first; the other control characters are dropped as before.
- **Round 3: a URL's user is redacted with or without a password (QC F8, wording only).** `ssh://git@host` reads `ssh://<redacted>@host`; that stays, because a token is often passed as the user. The pages say "the user, and the password when there is one".
- **Keywords stay.** `Bearer abc` now reads `Bearer <redacted>` (today the keyword is replaced too); the issue asks that `Bearer` and `token` be kept.

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **The rules, in this order, in one `sed -E` program:**

  | # | Rule | Replacement |
  |---|---|---|
  | 1 | `(ghp_\|gho_\|ghu_\|ghs_\|ghr_\|github_pat_)[A-Za-z0-9_]*` | `<redacted>` (unchanged) |
  | 2 | `([Bb][Ee][Aa][Rr][Ee][Rr]) +[^ ]+` | `\1 <redacted>` (round 3: any letter case) |
  | 3 | `([Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]: *)(([Bb][Ee][Aa][Rr][Ee][Rr]\|[Bb][Aa][Ss][Ii][Cc]\|[Tt][Oo][Kk][Ee][Nn]) +)?[^ ].*` | `\1\2<redacted>` (round 3; rounds 1 and 2 redacted one word) |
  | 4 | `([Tt][Oo][Kk][Ee][Nn])([ =:]+)[A-Za-z0-9_+-][A-Za-z0-9_.~+/=-]{19,}` | `\1\2<redacted>` (round 2; round 1 was one class, `{20,}`) |
  | 5 | `://[^/ ]*@` | `://<redacted>@` |
  | 6 | `[0-9A-Fa-f]{40,}` | `<redacted>` |

  Every rule is global (`g`). Rules 4 and 5 use `#` as the `sed` delimiter, because both hold `/`; in rule 4's bracket expressions `-` stays last. In rule 3 an unmatched optional group leaves `\2` empty. The marker `<redacted>` holds no character that a later rule matches, so the rules do not undo each other.
- **Nothing else changes.** The first line only, control characters dropped, one leading `gh: ` dropped, a tab turned into a space before that (round 3), the cut at 200 characters after the redaction, the hint matched on the unredacted line, the message formats and the exit codes are as they are. A cause with no credential is byte for byte today's, apart from rule 6; the existing cases in `tests/track.test.sh` must pass unedited.
- **Bash 3.2 and macOS.** POSIX ERE only in the `sed` program; no `${v,,}`, `mapfile` or `declare -A`.
- **Two copies.** `.devcontainer/codeo-track.sh` and `templates/containers/.devcontainer/codeo-track.sh` differ only in the `@REPO_SLUG@` / `@CODENAME@` placeholder lines. The template is edited, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (revision 7 → 8 in round 1, 8 → 9 in round 2, 9 → 10 in round 3; manifest rewritten) and `bash scripts/containers.sh --force` (this repository's copy refreshed), as `CONTRIBUTING.md` says.
- **Out of scope:** the cause in other scripts, `gh`'s stderr elsewhere, `redact_stream` / `redact_url`, and keeping commit SHAs readable.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. There is no wiki module: no wiki page changes.
- **Documentation moved by the change** (Task 2): `.devcontainer/README.md` (the tracker paragraph, line 711), `docs/home-checkout.md` (line 160) and the changelog fragment `changelog.d/371.md`. `docs/troubleshooting.md` says only "with credentials replaced by `<redacted>`", which stays true, so it does not change. No diagram changes.
- **Proof of done** is a command of the `shell` suite. The suite has no single-test filter; `bash tests/run.sh <pattern>` runs the test files whose name contains the pattern, and `bash tests/run.sh` is the whole suite.

## Review Focus

Each of these is pinned by a row or a case in Task 1.

1. `gh`'s most common refusal, "Resource not accessible by personal access token (HTTP 403)", must stay whole and keep its hint (the existing case, unedited).
2. Prose after `token` ("token authentication failed for alice") must stay readable.
3. A secret near character 200 must not survive in part after the cut.
4. A line that holds both a credential and `HTTP 403` must be redacted and still get the hint.
5. A hex run longer than 40 digits must not leave a tail.

Round 2, each pinned by a row in Task 3:

6. An `Authorization:` header with no scheme word (`Authorization: s3cr3tvalue`) must not show its value.
7. A file path after `token:` must stay readable.
8. A cut that lands inside the `<redacted>` marker must leave the marker's head, never the head of the secret.

Round 3, each pinned by a row in Task 4:

9. An `Authorization:` header with a scheme the rule does not know (`Negotiate`, `NTLM`, `Digest`) must not show its credential or its parameters.
10. A scheme or a header name in another letter case (`BEARER`, `AUTHORIZATION:`) must be handled like the usual spelling.
11. A tab between the keyword and the value must not let the value through.
12. A redacted header line that also holds `HTTP 403` must still get the hint.

## File Structure

| Path | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-track.sh` | the `sed` program in `gh_cause`, its comment, stamp 7 → 8, then 8 → 9 in round 2 and 9 → 10 in round 3 |
| `.devcontainer/codeo-track.sh` | the same, refreshed by `containers.sh --force` |
| `templates/containers.manifest` | rewritten by `containers.sh --stamp` |
| `tests/track.test.sh` | two new cases; round 2 adds rows to the first and replaces the second's last two assertions; round 3 changes three rows and adds nine |
| `.devcontainer/README.md`, `docs/home-checkout.md` | which forms are redacted |
| `changelog.d/371.md` | the changelog fragment (rounds 2 and 3: the revision it names) |

---

### Task 1: `gh_cause` redacts all six forms (failing tests first)

Runs in this checkout. Files: `tests/track.test.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`.

**Interfaces:** `gh_cause [write]` keeps its signature and output form, ` (gh: <cause>)` or nothing.

- [x] **Step 1: Write the failing case `cause_redacts_every_credential_form`** in `tests/track.test.sh`, after the case `failed_update_404_gets_the_hint`. For each row: `cause_fixture`, write the first line to `$state/errtext`, `run add 336 container codeo-alice-337`, then `assert_has` that `$out` holds `(gh: <expected>)` exactly, and `assert_not` each secret.

  | First line in `errtext` | Expected cause | Must not appear |
  |---|---|---|
  | `gh: bad credentials ghp_abcDEF123456` | `bad credentials <redacted>` | `ghp_abcDEF123456` |
  | `gh: github_pat_11ABCDEFG_xyz refused` | `<redacted> refused` | `github_pat_11ABCDEFG_xyz` |
  | `Authorization: Bearer abc123` | `Authorization: Bearer <redacted>` | `abc123` |
  | `curl: Authorization: token 0123456789abcdef0123456789abcdef01234567 rejected` | `curl: Authorization: token <redacted> rejected` | `0123456789abcdef` |
  | `Authorization: Basic dXNlcjpwYXNz` | `Authorization: Basic <redacted>` | `dXNlcjpwYXNz` |
  | `gh: 0123456789abcdef0123456789abcdef01234567 is not valid` | `<redacted> is not valid` | `0123456789abcdef` |
  | `gh: sha256 e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855 mismatch` | `sha256 <redacted> mismatch` | `e3b0c442`, `7852b855` |
  | `fatal: unable to access https://user:s3cretpw@github.com/x/y.git/` | `fatal: unable to access https://<redacted>@github.com/x/y.git/` | `s3cretpw`, `user:` |
  | `fatal: unable to access https://ghx0TOKENonly@github.com/x/y.git/` | `fatal: unable to access https://<redacted>@github.com/x/y.git/` | `ghx0TOKENonly` |
  | `gh: the token glpat-AbCdEfGhIjKlMnOpQrSt was refused` | `the token <redacted> was refused` | `glpat-AbCdEf` |
  | `gh: GH_TOKEN=AbCdEfGhIjKlMnOpQrStUv is invalid` | `GH_TOKEN=<redacted> is invalid` | `AbCdEfGhIjKl` |

  Then, in the same case:
  - **Unchanged prose.** `gh: token authentication failed for alice (HTTP 401)` → `$out` holds `(gh: token authentication failed for alice (HTTP 401))`, and no `<redacted>`.
  - **Redacted and hinted.** `gh: HTTP 403: token 0123456789abcdef0123456789abcdef01234567 refused` → `$out` holds `(gh: HTTP 403: token <redacted> refused; a fine-grained token needs Issues: Read and write)`.
- [x] **Step 2: Write the failing case `cause_cut_never_splits_a_secret`** after it. With `pad` as 180 `x` characters and the secret `0123456789abcdef0123456789abcdef01234567`:
  - `gh: <pad> <secret> tail` (the secret spans character 200 of the unredacted line) → `$out` holds `<pad> <redacted> tail` and not `0123456789`.
  - `gh: <pad>xxxxxxxxxxxxxxx <secret>` (15 more `x`; the secret starts after character 195, so the cut lands inside the marker) → `$out` does not hold `0123456789`, and does not hold 201 `x` in a row.
  - The existing 500-`x` line assertions (`cut-200`, `over-long`, `second-line`) stay as they are in `failed_update_names_its_cause`.
- [x] **Step 3: Run, expect failure.** `bash tests/run.sh track` — expected: FAIL in `cause_redacts_every_credential_form` on the `token`, `Basic`, hex, URL and `GH_TOKEN` rows and on `Authorization: Bearer <redacted>` (today the keyword is replaced), and in `cause_cut_never_splits_a_secret` on `0123456789`.
- [x] **Step 4: Implement in the template.** In `templates/containers/.devcontainer/codeo-track.sh`, replace the `sed -E` program in `gh_cause` with the six rules of Global Constraints, in that order, as one single-quoted program (use `#` as the delimiter for rule 5; inside rule 4's bracket expression keep `-` last). Leave every other line of `gh_cause` as it is. Extend the comment above `gh_cause` by one sentence naming the forms: GitHub token prefixes, `Bearer` and `Authorization:` values, 20 or more token characters after `token`, the userinfo of a URL, 40 or more hex digits.
- [x] **Step 5: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Line 2 of both copies now reads `# codeo-template: 8`.
- [x] **Step 6: Run, expect green.** `bash tests/run.sh track`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check`, and `shellcheck .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/track.test.sh` (no new finding against `main`).
- [x] **Step 7: Commit** the tests and the change together (the suite stays green on every commit): `fix: redact token values, URL credentials and bare hex from the tracker's cause (#371)`.

**Proof of done:** `bash tests/run.sh track` exits 0 with both new cases in `tests/track.test.sh`; `bash scripts/containers.sh --check` exits 0; `diff .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh` prints only the five `@REPO_SLUG@` / `@CODENAME@` placeholder lines it prints on `main`.

### Task 2: Documentation, changelog fragment and the whole suite

Runs in this checkout. Files: `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/371.md`.

- [x] **Step 1: The two pages.** In `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160), in the sentence "the first line of `gh`'s message with credentials replaced by `<redacted>` and cut at 200 characters", add after `<redacted>` what counts as a credential: a GitHub token (by its `ghp_`-style or `github_pat_` prefix), the value of an `Authorization:` header or after `Bearer`, 20 or more token characters after `token`, the `user:password@` of a URL, and any run of 40 or more hex digits, so a commit SHA in the message is hidden too. Keep the rest of the sentence and the same wording in both pages.
- [x] **Step 2: Fragment** `changelog.d/371.md` (`CONTRIBUTING.md`: one file per issue, never `CHANGELOG.md`): header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files; codeo-track.sh template revision 8`, a blank line, then one bullet: `- The tracker's cause line also redacts the value of an Authorization header, a long value after "token", the user and password of a URL and any run of 40 or more hex digits, so a commit SHA quoted by gh is hidden too (#371).`
- [x] **Step 3: Whole suite.** `bash tests/run.sh`.
- [x] **Step 4: Commit** `docs: say which credential forms the tracker's cause line redacts (#371)`.

**Proof of done:** `bash tests/run.sh` exits 0; `grep -c "40 or more hex digits" .devcontainer/README.md docs/home-checkout.md` prints a count of at least 1 for each file; `bash tools/changelog.sh cat` prints the #371 bullet.

### Task 3 (round 2): the `Authorization:` rule without a scheme, paths after `token`, the cut test

Runs in this checkout. Files: `tests/track.test.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/371.md`.

**Interfaces:** `gh_cause [write]` keeps its signature and output form. The helper `redact_row <name> <first line> <expected cause> <secret>...` of the case `cause_redacts_every_credential_form` is used as it is.

- [x] **Step 1: Add the rows** to `cause_redacts_every_credential_form` in `tests/track.test.sh`, after the `env-token` row and before the `prose` block:

  ```bash
  redact_row auth-bare 'Authorization: s3cr3tvalue' 'Authorization: <redacted>' s3cr3tvalue
  redact_row auth-bare-tail 'gh: Authorization: abcdefXYZ rejected' 'Authorization: <redacted> rejected' abcdefXYZ
  redact_row auth-nospace 'Authorization:s3cr3t' 'Authorization:<redacted>' s3cr3t
  redact_row auth-lower 'authorization: bearer abc123' 'authorization: bearer <redacted>' abc123
  redact_row auth-prose 'gh: authorization: required for this endpoint' 'authorization: <redacted> for this endpoint'
  redact_row token-b64 'gh: token=abcd+efgh/ijkl+mnop/qrst== refused' 'token=<redacted> refused' 'abcd+efgh' 'mnop/qrst'
  redact_row path-abs 'gh: could not read token: /home/alice/.config/gh/hosts.yml' 'could not read token: /home/alice/.config/gh/hosts.yml' '<redacted>'
  redact_row path-home 'gh: could not read token: ~/.config/gh/hosts.yml' 'could not read token: ~/.config/gh/hosts.yml' '<redacted>'
  ```

  In the last two rows the "secret" is the marker itself: the line must come out whole, with no `<redacted>` in it.
- [x] **Step 2: Make the second cut assertion bite** (QC F3). In `cause_cut_never_splits_a_secret`, keep the fixture line (`gh: ${pad}xxxxxxxxxxxxxxx $hex40`: 195 `x`, a space, the secret, so the redacted line is 206 characters and the cut leaves `<red`). Replace the two assertions `marker-cut-secret` and `marker-cut-long` with:

  ```bash
  assert_has marker-cut 'x <red)' "$out"
  assert_not marker-cut-secret 'x 0123' "$out"
  ```

  A redact-after-cut order would print `x 0123)` and fail both. The `span-200` assertions stay as they are.
- [x] **Step 3: Run, expect failure.** `bash tests/run.sh track` — expected: FAIL on `auth-bare`, `auth-bare-tail`, `auth-nospace`, `auth-prose`, `path-abs` and `path-home` (and their `-secret` lines), nothing else. `auth-lower`, `token-b64` and `marker-cut` pass before the change: they pin behaviour the change must keep.
- [x] **Step 4: Implement in the template.** In `templates/containers/.devcontainer/codeo-track.sh`, in the `sed -E` program of `gh_cause`, replace the lines of rules 3 and 4 with the round 2 forms of Global Constraints:

  ```
  s/([Aa]uthorization: *)(([Bb]earer|[Bb]asic|[Tt]oken) +)?[^ ]+/\1\2<redacted>/g
  s#([Tt][Oo][Kk][Ee][Nn])([ =:]+)[A-Za-z0-9_+-][A-Za-z0-9_.~+/=-]{19,}#\1\2<redacted>#g
  ```

  Rules 1, 2, 5 and 6 and every other line of `gh_cause` stay as they are. Rewrite the comment above `gh_cause` so that no line of it is longer than 120 columns and it names the forms as they now are: GitHub token prefixes; the word after `Bearer`; the word after `Authorization:`, or after its `Bearer`, `Basic` or `token` scheme; 20 or more token characters after `token` that do not start like a path; the userinfo of a URL; 40 or more hex digits.
- [x] **Step 5: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Line 2 of both copies now reads `# codeo-template: 9`.
- [x] **Step 6: The two pages.** In `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160), inside the parentheses after `<redacted>`, replace

  > the value of an `Authorization:` header or after `Bearer`; 20 or more token characters after `token`;

  with

  > the value of an `Authorization:` header, which is the word after the header or after its `Bearer`, `Basic` or `token` scheme; the word after `Bearer`; 20 or more token characters after `token`, unless they start like a file path (`/`, `.` or `~`);

  The rest of the sentence stays, and the wording is the same in both pages. Present tense, no issue number.
- [x] **Step 7: Fragment.** In `changelog.d/371.md`, the `Safe to bump mid-workflow:` line names `codeo-track.sh template revision 9`. The bullet stays as it is (it is true of the widened rule).
- [x] **Step 8: Run, expect green.** `bash tests/run.sh track`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check`, `shellcheck .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/track.test.sh` (no new finding against `main`), then the whole suite, `bash tests/run.sh` (about 25 minutes).
- [x] **Step 9: Commit** everything together: `fix: redact an Authorization value with no scheme, leave paths after "token" alone (#371)`.

**Proof of done:** `bash tests/run.sh` exits 0 with the eight new rows and `marker-cut` in `tests/track.test.sh`; `bash scripts/containers.sh --check` exits 0; `sed -n 2p .devcontainer/codeo-track.sh` prints `# codeo-template: 9`; `grep -c "word after the header" .devcontainer/README.md docs/home-checkout.md` prints 1 for each file; `diff .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh` prints only the five `@REPO_SLUG@` / `@CODENAME@` placeholder lines.

### Task 4 (round 3): the whole `Authorization:` header, letter case, the tab

Runs in this checkout. Files: `tests/track.test.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/371.md`.

**Interfaces:** `gh_cause [write]` keeps its signature and output form. The helper `redact_row <name> <first line> <expected cause> <secret>...` is used as it is; `run add` is a write, so a row whose line holds `HTTP 403` expects the hint inside the parentheses.

- [ ] **Step 1: Change three rows** of `cause_redacts_every_credential_form` in `tests/track.test.sh` to what the header rule now gives (only the expected cause changes):

  ```bash
  redact_row auth-token "curl: Authorization: token $hex40 rejected" 'curl: Authorization: token <redacted>' 0123456789abcdef
  redact_row auth-bare-tail 'gh: Authorization: abcdefXYZ rejected' 'Authorization: <redacted>' abcdefXYZ
  redact_row auth-prose 'gh: authorization: required for this endpoint' 'authorization: <redacted>'
  ```
- [ ] **Step 2: Add nine rows** after the `path-home` row and before the `prose` block:

  ```bash
  redact_row auth-upper 'Authorization: BEARER abc123secret' 'Authorization: BEARER <redacted>' abc123secret
  redact_row auth-negotiate 'Authorization: Negotiate YIIsecretblob123' 'Authorization: <redacted>' YIIsecretblob123
  redact_row auth-ntlm-tail 'gh: Authorization: NTLM TlRMTVNTUAABsecret (HTTP 401)' 'Authorization: <redacted>' TlRMTVNTUAABsecret
  redact_row auth-digest 'Authorization: Digest username="alice", response="6629fae4"' 'Authorization: <redacted>' alice 6629fae4
  redact_row auth-name-upper 'AUTHORIZATION: Negotiate YIIsecretblob123' 'AUTHORIZATION: <redacted>' YIIsecretblob123
  redact_row auth-hinted 'gh: HTTP 403: Authorization: Negotiate YIIsecretblob123' 'HTTP 403: Authorization: <redacted>; a fine-grained token needs Issues: Read and write' YIIsecretblob123
  redact_row bearer-upper 'gh: BEARER abc123secret was refused' 'BEARER <redacted> was refused' abc123secret
  redact_row token-tab "$(printf 'gh: the token\tglpat-AbCdEfGhIjKlMnOpQrSt was refused')" 'the token <redacted> was refused' glpat-AbCdEf
  redact_row bearer-tab "$(printf 'gh: Bearer\tabc123secret')" 'Bearer <redacted>' abc123secret
  ```

  The two `printf` rows put a real tab between the keyword and the value.
- [ ] **Step 3: Run, expect failure.** `bash tests/run.sh track` — expected: FAIL on the three changed rows and the nine new ones (and their `-secret` lines where the secret shows), nothing else.
- [ ] **Step 4: Implement in the template.** In `templates/containers/.devcontainer/codeo-track.sh`, in `gh_cause`:
  - the line that reads the first line becomes `raw=$(head -n 1 "$err_file" 2>/dev/null | tr '\t' ' ' | tr -d '\000-\037')`;
  - in the `sed -E` program, the lines of rules 2 and 3 become

    ```
    s/([Bb][Ee][Aa][Rr][Ee][Rr]) +[^ ]+/\1 <redacted>/g
    s/([Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]: *)(([Bb][Ee][Aa][Rr][Ee][Rr]|[Bb][Aa][Ss][Ii][Cc]|[Tt][Oo][Kk][Ee][Nn]) +)?[^ ].*/\1\2<redacted>/g
    ```

  Rules 1, 4, 5 and 6 and every other line of `gh_cause` stay as they are. Rewrite the comment above `gh_cause` (no line over 120 columns) to say: a tab counts as a space; the word after `Bearer`; everything after `Authorization:` to the end of the line, a `Bearer`, `Basic` or `token` scheme kept; keywords in any letter case; the other forms as they are.
- [ ] **Step 5: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Line 2 of both copies now reads `# codeo-template: 10`.
- [ ] **Step 6: The two pages.** In `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160), inside the parentheses after `<redacted>`, replace

  > the value of an `Authorization:` header, which is the word after the header or after its `Bearer`, `Basic` or `token` scheme; the word after `Bearer`;

  with

  > everything after `Authorization:` to the end of the line, with a `Bearer`, `Basic` or `token` scheme word kept; the word after `Bearer`;

  and replace

  > the `user:password@` of a URL;

  with

  > the user, and the password when there is one, before the `@` of a URL;

  The rest of the sentence stays, and the wording is the same in both pages. Present tense, no issue number.
- [ ] **Step 7: Fragment.** In `changelog.d/371.md`, the `Safe to bump mid-workflow:` line names `codeo-track.sh template revision 10`. The bullet stays as it is.
- [ ] **Step 8: Run, expect green.** `bash tests/run.sh track`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check`, `shellcheck .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/track.test.sh` (no new finding against `main`), then the whole suite, `bash tests/run.sh`.
- [ ] **Step 9: Commit** everything together: `fix: redact the whole Authorization header, keywords in any letter case, a tab before the value (#371)`.

**Proof of done:** `bash tests/run.sh` exits 0 with the three changed and nine new rows in `tests/track.test.sh`; `bash scripts/containers.sh --check` exits 0; `sed -n 2p .devcontainer/codeo-track.sh` prints `# codeo-template: 10`; `grep -c "to the end of the line" .devcontainer/README.md docs/home-checkout.md` prints 1 for each file; `diff .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh` prints only the `@REPO_SLUG@` / `@CODENAME@` placeholder lines (six of them).

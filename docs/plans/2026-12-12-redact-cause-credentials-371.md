# Redact every credential form from the tracker's cause line — Implementation Plan (#371)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The ` (gh: <cause>)` text that `codeo-track.sh` prints never carries a credential in any of these forms: a GitHub-prefixed token, the value of an `Authorization:` header or after `Bearer`, a long value after `token`, the `user:pass@` of a URL, or a bare run of 40 or more hex digits. Everything else in the line stays as it is today.

**Architecture:** `gh_cause` (`.devcontainer/codeo-track.sh`, line 203) already works in the right order: it takes the first line of `gh`'s stderr, drops control characters and one leading `gh: `, redacts with one `sed -E`, cuts to 200 characters, and matches the 403/404 hint on the unredacted line. Only the `sed` program changes: two rules become six. The order of the steps does not change, and that order is what settles the issue's open question: the redaction sees the whole first line, so the cut can only ever split a `<redacted>` marker, never a secret.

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
- **Keywords stay.** `Bearer abc` now reads `Bearer <redacted>` (today the keyword is replaced too); the issue asks that `Bearer` and `token` be kept.

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **The rules, in this order, in one `sed -E` program:**

  | # | Rule | Replacement |
  |---|---|---|
  | 1 | `(ghp_\|gho_\|ghu_\|ghs_\|ghr_\|github_pat_)[A-Za-z0-9_]*` | `<redacted>` (unchanged) |
  | 2 | `([Bb]earer) +[^ ]+` | `\1 <redacted>` |
  | 3 | `([Aa]uthorization: *[A-Za-z]+) +[^ ]+` | `\1 <redacted>` |
  | 4 | `([Tt][Oo][Kk][Ee][Nn])([ =:]+)[A-Za-z0-9_.~+/=-]{20,}` | `\1\2<redacted>` |
  | 5 | `://[^/ ]*@` | `://<redacted>@` |
  | 6 | `[0-9A-Fa-f]{40,}` | `<redacted>` |

  Every rule is global (`g`). The marker `<redacted>` holds no character that a later rule matches, so the rules do not undo each other.
- **Nothing else changes.** The first line only, control characters dropped, one leading `gh: ` dropped, the cut at 200 characters after the redaction, the hint matched on the unredacted line, the message formats and the exit codes are as they are. A cause with no credential is byte for byte today's, apart from rule 6; the existing cases in `tests/track.test.sh` must pass unedited.
- **Bash 3.2 and macOS.** POSIX ERE only in the `sed` program; no `${v,,}`, `mapfile` or `declare -A`.
- **Two copies.** `.devcontainer/codeo-track.sh` and `templates/containers/.devcontainer/codeo-track.sh` differ only in the `@REPO_SLUG@` / `@CODENAME@` placeholder lines. The template is edited, then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (revision 7 → 8, manifest rewritten) and `bash scripts/containers.sh --force` (this repository's copy refreshed), as `CONTRIBUTING.md` says.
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

## File Structure

| Path | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-track.sh` | the `sed` program in `gh_cause`, its comment, stamp 7 → 8 |
| `.devcontainer/codeo-track.sh` | the same, refreshed by `containers.sh --force` |
| `templates/containers.manifest` | rewritten by `containers.sh --stamp` |
| `tests/track.test.sh` | two new cases |
| `.devcontainer/README.md`, `docs/home-checkout.md` | which forms are redacted |
| `changelog.d/371.md` | the changelog fragment |

---

### Task 1: `gh_cause` redacts all six forms (failing tests first)

Runs in this checkout. Files: `tests/track.test.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`, `templates/containers.manifest`.

**Interfaces:** `gh_cause [write]` keeps its signature and output form, ` (gh: <cause>)` or nothing.

- [ ] **Step 1: Write the failing case `cause_redacts_every_credential_form`** in `tests/track.test.sh`, after the case `failed_update_404_gets_the_hint`. For each row: `cause_fixture`, write the first line to `$state/errtext`, `run add 336 container codeo-alice-337`, then `assert_has` that `$out` holds `(gh: <expected>)` exactly, and `assert_not` each secret.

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
- [ ] **Step 2: Write the failing case `cause_cut_never_splits_a_secret`** after it. With `pad` as 180 `x` characters and the secret `0123456789abcdef0123456789abcdef01234567`:
  - `gh: <pad> <secret> tail` (the secret spans character 200 of the unredacted line) → `$out` holds `<pad> <redacted> tail` and not `0123456789`.
  - `gh: <pad>xxxxxxxxxxxxxxx <secret>` (15 more `x`; the secret starts after character 195, so the cut lands inside the marker) → `$out` does not hold `0123456789`, and does not hold 201 `x` in a row.
  - The existing 500-`x` line assertions (`cut-200`, `over-long`, `second-line`) stay as they are in `failed_update_names_its_cause`.
- [ ] **Step 3: Run, expect failure.** `bash tests/run.sh track` — expected: FAIL in `cause_redacts_every_credential_form` on the `token`, `Basic`, hex, URL and `GH_TOKEN` rows and on `Authorization: Bearer <redacted>` (today the keyword is replaced), and in `cause_cut_never_splits_a_secret` on `0123456789`.
- [ ] **Step 4: Implement in the template.** In `templates/containers/.devcontainer/codeo-track.sh`, replace the `sed -E` program in `gh_cause` with the six rules of Global Constraints, in that order, as one single-quoted program (use `#` as the delimiter for rule 5; inside rule 4's bracket expression keep `-` last). Leave every other line of `gh_cause` as it is. Extend the comment above `gh_cause` by one sentence naming the forms: GitHub token prefixes, `Bearer` and `Authorization:` values, 20 or more token characters after `token`, the userinfo of a URL, 40 or more hex digits.
- [ ] **Step 5: Stamp and refresh.** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`. Line 2 of both copies now reads `# codeo-template: 8`.
- [ ] **Step 6: Run, expect green.** `bash tests/run.sh track`, `bash tests/run.sh template-manifest`, `bash tests/run.sh containers`, `bash scripts/containers.sh --check`, and `shellcheck .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh tests/track.test.sh` (no new finding against `main`).
- [ ] **Step 7: Commit** the tests and the change together (the suite stays green on every commit): `fix: redact token values, URL credentials and bare hex from the tracker's cause (#371)`.

**Proof of done:** `bash tests/run.sh track` exits 0 with both new cases in `tests/track.test.sh`; `bash scripts/containers.sh --check` exits 0; `diff .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh` prints only the five `@REPO_SLUG@` / `@CODENAME@` placeholder lines it prints on `main`.

### Task 2: Documentation, changelog fragment and the whole suite

Runs in this checkout. Files: `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/371.md`.

- [ ] **Step 1: The two pages.** In `.devcontainer/README.md` (line 711) and `docs/home-checkout.md` (line 160), in the sentence "the first line of `gh`'s message with credentials replaced by `<redacted>` and cut at 200 characters", add after `<redacted>` what counts as a credential: a GitHub token (by its `ghp_`-style or `github_pat_` prefix), the value of an `Authorization:` header or after `Bearer`, 20 or more token characters after `token`, the `user:password@` of a URL, and any run of 40 or more hex digits, so a commit SHA in the message is hidden too. Keep the rest of the sentence and the same wording in both pages.
- [ ] **Step 2: Fragment** `changelog.d/371.md` (`CONTRIBUTING.md`: one file per issue, never `CHANGELOG.md`): header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files; codeo-track.sh template revision 8`, a blank line, then one bullet: `- The tracker's cause line also redacts the value of an Authorization header, a long value after "token", the user and password of a URL and any run of 40 or more hex digits, so a commit SHA quoted by gh is hidden too (#371).`
- [ ] **Step 3: Whole suite.** `bash tests/run.sh`.
- [ ] **Step 4: Commit** `docs: say which credential forms the tracker's cause line redacts (#371)`.

**Proof of done:** `bash tests/run.sh` exits 0; `grep -c "40 or more hex digits" .devcontainer/README.md docs/home-checkout.md` prints a count of at least 1 for each file; `bash tools/changelog.sh cat` prints the #371 bullet.

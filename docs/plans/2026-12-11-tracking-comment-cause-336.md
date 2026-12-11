# Name the cause when the tracking comment cannot be read or written — Implementation Plan (#336)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When `codeo-track.sh` cannot read or write the issue's tracking comment, its one `track:` line names the cause `gh` gave, and still names the rows to add by hand; a resumed `/codeo:init #N` against an existing comment leaves the new image, container and volume rows in it.

**Architecture:** Every `gh api` call in `codeo-track.sh` ends in `2>/dev/null`, so a refusal is reported as "could not update" with nothing behind it. #336's cause was exactly such a refusal: the Linux host's fine-grained token could list and read the comments of the public repository but had no *Issues: Read and write*, so each `PATCH` answered 403 (Q1). The edit logic is not at fault. The fix is one wrapper, `gh_call`, that sends `gh`'s stderr to a scratch file instead of discarding it and clears the file on success; every failure message then appends ` (gh: <first line, redacted>)` when the file holds a cause. A 403 or 404 on a write adds the permission a fine-grained token needs. No exit code, no row format and no message without a cause changes.

```mermaid
flowchart TD
    A[gh_call gh api ...] -->|stderr| E[(scratch err file)]
    A -->|success| C[err file cleared]
    A -->|failure| F[fail_record / confirm refusal]
    E --> G[cause: first line, token text removed, 200 chars]
    G --> F
    F --> H["track: could not update tracking comment ID on #N (gh: CAUSE); add this row by hand: ROW"]
```

**Tech Stack:** Bash 3.2-portable shell (no `jq`, no associative arrays), `gh api`, the repository's shell test suite (`tests/track.test.sh` with its stub `gh`).

**Spec:** none — a bug fix; the reasoning is in this Architecture paragraph and in `.codeo/336/plan.md` (Q1-Q4).

**Decisions (from the dossier).** Q1: the cause was the host token (changed since). Q2: the verbatim read-failure line is lost; it stays unexplained and the new cause text explains the next one. Q3: every call, with the 403/404 hint. Q4: fake-`gh` tests only; no live resume task. Rejected: reporting only the failed update (leaves the read line blind), and a live host run (the token has since been fixed, so it would prove nothing about this change).

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **Compatibility of messages.** With an empty cause the lines are byte-for-byte today's (the existing tests assert them exactly). With a cause, it is inserted in the same place in every failure: right after the clause that names the failed step and before the first `;`, as ` (gh: <cause>)`. `confirm`'s refusal reads `track: could not read the tracking comment for #<n> (gh: <cause>); not going on` with a cause and is unchanged without one.
- **One `track:` line, same exit codes** (add/mark 0 or 3, confirm 0 or 1, holder 0 or 3, override 0 or 3, usage 2). A failed record still never fails a creation or a removal.
- **Redaction.** The cause never carries a credential: `ghp_…`, `gho_…`, `ghu_…`, `ghs_…`, `ghr_…`, `github_pat_…`, `Bearer <x>` and `token <x>` are replaced by `<redacted>`; control characters are dropped; only the first line is kept; it is cut at 200 characters.
- **Bash 3.2 and macOS.** No `${v,,}`, `mapfile`, `declare -A`; `sed -E` only for the redaction.
- **A cause is never stale.** `gh_call` truncates the scratch file on every successful call, so a later non-`gh` failure (a malformed table, say) cannot print the cause of an earlier call.
- **Two copies.** `.devcontainer/codeo-track.sh` and `templates/containers/.devcontainer/codeo-track.sh` differ only in the `@REPO_SLUG@` / `@CODENAME@` placeholders; both get every edit, and the template revision stamp (`# codeo-template: 6`, line 2) rises to 7 in both with `bash scripts/containers.sh --stamp`.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. There is no wiki module: no wiki page changes.
- **Documentation moved by the change** (tasks 5-6): `.devcontainer/README.md` (the tracker section, line 711), `docs/home-checkout.md` (line 160), `docs/troubleshooting.md` (a new entry for the token symptom), and the changelog fragment `changelog.d/336.md`. No diagram in those pages changes.
- **Proof of done** for every task is a command of the `shell` suite: the suite's whole `test` command is `bash tests/run.sh`, and its optional pattern argument runs only the test files whose name contains it (`bash tests/run.sh track` runs `tests/track.test.sh` and `tests/track-holder.test.sh`); the full `bash tests/run.sh` closes Task 6.

## File Structure

| Path | Change |
|---|---|
| `.devcontainer/codeo-track.sh` | `gh_call`, `gh_cause`, causes in every failure message |
| `templates/containers/.devcontainer/codeo-track.sh` | the same edits, stamp 6 → 7 |
| `templates/containers.manifest` | rewritten by `containers.sh --stamp` |
| `tests/track.test.sh` | stub gains `errtext` and `failpatch`; new cases |
| `.devcontainer/README.md`, `docs/home-checkout.md`, `docs/troubleshooting.md` | what the line now says and what to do about a 403 |
| `changelog.d/336.md` | the changelog fragment |

---

### Task 1: The stub can fail with a reason, and the resume case is pinned

Runs in this checkout. Files: `tests/track.test.sh`.

The stub's failures exit 1 in silence, which is why no test could see a cause. Teach it two things, then pin the resume (criterion 1) so the later tasks cannot break it.

- [ ] **Step 1: Stub knobs.** In the stub's header comment and body add: `$state/errtext` (when present, a failing call prints its content on stderr before exiting 1: apply it at the `[[ -f $GH_STATE/fail ]]`, `failread`, `failbody`, `faildelete`, `failverify` exits and the new `failpatch` one), and `$state/failpatch` (a `PATCH` exits 1; a `POST` still works).
- [ ] **Step 2: Resume case.** Add a case "resume after a lost container": `list_333` holds `7 OWNER`; `body_7` is a tracking comment whose table has a `branch` row with no host and `image`, `container` and `volume` rows named `codeo-alice-333` on host `studio` with status `removed` (the shape of #333's comment). With `CODEO_TRACK_HOST=box1`, run `add 333 image codeo-dev:codeo-alice-333`, `add 333 container codeo-alice-333`, `add 333 volume codeo-alice-333`. Assert each exits 0, `body 7` holds three `| … | box1 | active |` rows, the four old rows are unchanged, and `calls` shows only `PATCH repos/acme/widgets/issues/comments/7` (no `POST`).
- [ ] **Step 3: Run it.** `bash tests/run.sh track` — expected: passes now. This case is a regression guard for criterion 1, not a failing test: the edit path was never at fault (Q1), so it is green before and after the fix.
- [ ] **Step 4: Commit** `test: pin the resumed add against an existing tracking comment (#336)`.

**Proof of done:** `bash tests/run.sh track` prints `ok` for `track.test.sh` and exits 0, with the new case named in `bash tests/track.test.sh` output as passing.

### Task 2: A failed update names its cause (failing tests first)

Runs in this checkout. Files: `tests/track.test.sh`.

- [ ] **Step 1: Write the failing cases**, all with `$state/errtext` set to `gh: Resource not accessible by personal access token (HTTP 403)` and `$state/failpatch` present, on an existing comment `7`:
  - `add 336 container codeo-alice-336` → exit 3; the output is one line starting `track: could not update tracking comment 7 on #336 (gh: Resource not accessible by personal access token (HTTP 403))`, containing `a fine-grained token needs Issues: Read and write`, and ending with `add this row by hand: | container | \`codeo-alice-336\` | box1 | active | 2026-11-22T10:00:00Z | |`.
  - `mark 336 container codeo-alice-336 removed` fails the same way and still names `set container \`codeo-alice-336\` to removed`.
  - Redaction: `errtext` = `gh: bad credentials ghp_abcdefghijklmnopqrstuvwxyz0123456789 and github_pat_11ABCDEFG_xyz and Bearer abc123` → the output holds `<redacted>` three times and none of the three secrets.
  - Length and lines: a 500-character first line is cut to 200; a second `errtext` line is not printed.
  - A 500 (not 403/404) on the update: cause printed, no token hint.
- [ ] **Step 2: Run, expect failure.** `bash tests/run.sh track` — expected: FAIL, `want [(gh: Resource not accessible…` missing from the output.
- [ ] **Step 3: Commit the red test** only together with Task 3 (the suite must stay green on every commit); keep it staged.

**Proof of done:** `bash tests/run.sh track` fails with the missing-cause assertions named above, before Task 3.

### Task 3: `gh_call`, `gh_cause`, and a cause in the update, create and delete messages

Runs in this checkout. Files: `.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo-track.sh`.

- [ ] **Step 1: The wrapper.** After `new_tmp`, create the scratch file once (`err_file`, registered in `tmp_files`) and add:

```bash
# gh_call <gh args...>: run gh with its stderr kept in $err_file (cleared on success), so a failure can name its cause.
gh_call() {
    local rc
    gh "$@" 2>"$err_file"; rc=$?
    [[ $rc -eq 0 ]] && : >"$err_file"
    return $rc
}

# gh_cause [write]: print ` (gh: <cause>)` for the last failed gh_call, or nothing. The first line only, control
# characters dropped, credentials replaced, at most 200 characters. With `write`, a 403 or 404 adds what a
# fine-grained token needs.
gh_cause() {
    local c
    c=$(head -n 1 "$err_file" 2>/dev/null | tr -d '\000-\037' | sed -E 's/(gh[pousr]_|github_pat_)[A-Za-z0-9_]*/<redacted>/g; s/([Bb]earer|[Tt]oken) +[^ ]+/\1 <redacted>/g')
    [[ -n $c ]] || return 0
    c=${c:0:200}
    if [[ ${1:-} == write && $(head -n 1 "$err_file") =~ (HTTP\ 40[34]|Resource\ not\ accessible) ]]; then
        c="$c; a fine-grained token needs Issues: Read and write"
    fi
    printf ' (gh: %s)' "$c"
}
```
  Both helpers are defined before `find_comment`. The redaction rules leave the keyword (`Bearer`, `token`) and drop its value; the hint is matched on the unredacted first line and sits inside the parentheses.
- [ ] **Step 2: Use it in `save`.** Replace the `gh api -X POST …`, both `gh api -X PATCH …` and both `gh api -X DELETE …` with `gh_call api …` (the redirects `2>/dev/null` go), and add `$(gh_cause write)` to the `could not create…`, `could not update…`, `could not delete the duplicate…` and the `the created comment … could not be deleted` messages, each right after the noun phrase and before `;`. Do the same to `cmd_override`'s `gh api user` call (`could not read your GitHub login (gh api user failed)` keeps its words and gains the cause).
- [ ] **Step 3: Run, expect green.** `bash tests/run.sh track`.
- [ ] **Step 4: Commit** the Task 2 tests and this change together: `fix: name the cause when the tracking comment cannot be updated (#336)`.

**Proof of done:** `bash tests/run.sh track` exits 0 and `bash tests/track.test.sh` ends `all cases passed`.

### Task 4: A cause on every read as well (failing tests first, then code)

Runs in this checkout. Files: `tests/track.test.sh`, both `codeo-track.sh` copies.

- [ ] **Step 1: Failing cases**, with `errtext` set to `gh: HTTP 401: Bad credentials` and the relevant stub knob:
  - `fail` (everything fails) on `add`: `track: could not read the comments of #336 (gh: HTTP 401: Bad credentials); add this row by hand: …`, exit 3.
  - `failbody` on `add`: `could not read tracking comment 7 on #336 (gh: …); …`.
  - `failverify` after a `PATCH`: `could not verify tracking comment 7 on #336 after updating it (gh: …); …`.
  - `confirm 336 --yes` with `failread`: `track: could not read the tracking comment for #336 (gh: HTTP 401: Bad credentials); not going on`, exit 1, and the same without `errtext` equal to today's line (the existing assertions at the old line numbers keep passing).
  - `holder 336` with `fail`: `track: could not read the comments of #336 (gh: …); see the tracking comment of #336 by hand`, exit 3.
  - A malformed table after a successful read prints no `(gh:` at all (the cause is not stale), even with `errtext` set.
- [ ] **Step 2: Run, expect failure.** `bash tests/run.sh track` — expected: FAIL on the missing `(gh:` text in each.
- [ ] **Step 3: Implement.** In `find_comment` and `read_body` use `gh_call api …` (drop their `2>/dev/null`); add `$(gh_cause)` to the messages in `load` (`could not read the comments of #…`, `could not read tracking comment …`), `verify_write`, `save`'s two `could not read tracking comment` lines and the `could not verify the tracking comment … after creating it` line, and `cmd_confirm`'s refusal (build the line with the cause inserted before `; not going on`). `cmd_confirm`'s compound `if` already reaches the refusal only on a failure; compute the cause there.
- [ ] **Step 4: Run, expect green.** `bash tests/run.sh track`.
- [ ] **Step 5: Both copies identical but for placeholders, and the stamp.** Apply the same diff to `templates/containers/.devcontainer/codeo-track.sh`, change line 2 of both to `# codeo-template: 7`, run `bash scripts/containers.sh --stamp`, then `diff .devcontainer/codeo-track.sh templates/containers/.devcontainer/codeo-track.sh`.
- [ ] **Step 6: Commit** `fix: name the cause on every failed read of the tracking comment (#336)`.

**Proof of done:** `bash tests/run.sh track` and `bash tests/run.sh template-manifest` exit 0; the `diff` in Step 5 prints only the placeholder lines it prints today (`@REPO_SLUG@`, `@CODENAME@`) and nothing else.

### Task 5: Documentation — what the line says and what to do about it

Runs in this checkout. Files: `.devcontainer/README.md`, `docs/home-checkout.md`, `docs/troubleshooting.md`.

- [ ] **Step 1: README and home-checkout.** In the tracker paragraphs (`.devcontainer/README.md` line 711, `docs/home-checkout.md` line 160), after the sentence "the tracker prints one `track:` line naming the row to add by hand", add: the line ends the failed step with `(gh: <what gh answered>)`, the first line of `gh`'s message with credentials removed; a refused write adds `a fine-grained token needs Issues: Read and write`; with no `gh` message the line is as before.
- [ ] **Step 2: Troubleshooting.** Add an entry in the file's symptom/cause/fix form, near the existing `serve: failed: track: …` text (line 30): **Symptom:** `track: could not update tracking comment <id> on #<N> (gh: Resource not accessible by personal access token (HTTP 403))` and the container starts without its rows in the comment. **Cause:** a fine-grained token that can read the repository but not write issue comments (a public repository can be read with no permission at all). **Fix:** give the token *Issues: Read and write* on the repository, or sign in with a classic token (`gh auth login`, `--insecure-storage` on a host reached over ssh), then add the rows the line printed by hand.
- [ ] **Step 3: Check.** The links in the three files still resolve: `bash tests/run.sh links`, and the documentation tests pass: `bash tests/run.sh docs`.
- [ ] **Step 4: Commit** `docs: say what the tracker prints when gh refuses (#336)`.

**Proof of done:** `bash tests/run.sh links` and `bash tests/run.sh docs` exit 0 (the suite's link and documentation tests), and `grep -c "Issues: Read and write" .devcontainer/README.md docs/home-checkout.md docs/troubleshooting.md` prints a count of at least 1 for each file.

### Task 6: Changelog fragment and the whole suite

Runs in this checkout. Files: `changelog.d/336.md`.

- [ ] **Step 1: Fragment** (`CONTRIBUTING.md` — one file per issue, never `CHANGELOG.md`): header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files; codeo-track.sh template revision 7`, a blank line, then one bullet: `- The tracker names what gh answered when it cannot read or write an issue's tracking comment, so a token that cannot write comments is told apart from a missing comment (#336).`
- [ ] **Step 2: Whole suite.** `bash tests/run.sh`.
- [ ] **Step 3: Commit** `docs: changelog fragment for #336`.

**Proof of done:** `bash tests/run.sh` exits 0, and `bash tools/changelog.sh cat` prints the #336 bullet.

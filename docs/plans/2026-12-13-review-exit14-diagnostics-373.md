# review.sh exit 14: surface the cause and keep a redacted diagnostic log — Implementation Plan (#373)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When `agy` exits 0 without a usable answer, `scripts/review.sh` (exit 14) says why in its one `codeo: agy not run:` line (agy's denied actions, or its stderr diagnostic when the response is empty) and keeps a redacted, size-bounded log of agy's stdout and stderr whose path the same line carries, so the failure can be diagnosed without re-running agy.

**Architecture:** Three new functions in `scripts/review.sh`. `redact_credentials` (stdin to stdout) is `codeo-track.sh`'s function of that name as #387 left it, copied verbatim; `redact_text` (stdin to stdout) pipes through it, then applies four Google credential forms and the home directory written as `~`. `unusable_detail <stdout-file> <stderr-file>` builds the cause text from `.denied_actions` and, when `.response` is empty, the first stderr line; it redacts, flattens, then cuts at 300 characters (redact before cut, so a cut never leaves half a secret). `write_unusable_log` writes the log (redacted, each stream cut at 65536 bytes) to a `mktemp` file in `${TMPDIR:-/tmp}` and prints its path. `run` appends `; log: <path>` only for cause `unusable output`; `cleanup` is untouched, so the log outlives the run and no other ending creates one.

```mermaid
flowchart TD
    A["agy exits"] --> V{"rc 0 and valid answer?"}
    V -->|yes| OK["print findings, exit 0<br/>no log"]
    V -->|no| C["agy_failure_cause"]
    C -->|"not installed / not signed in / timed out / agy error"| O["one line, exit 10-13<br/>no log"]
    C -->|unusable output| D["unusable_detail<br/>denied_actions + stderr line<br/>redact_text, flatten, cut 300"]
    D --> L["write_unusable_log<br/>redact_text, cut 65536 per stream<br/>mktemp in TMPDIR, mode 600"]
    L --> E["codeo: agy not run: unusable output — detail; log: path<br/>exit 14"]
    L -->|cannot write| N["... ; log: not kept (why)<br/>exit 14"]
```

**Sequencing (Q4).** #387 merged on 2026-12-14 (PR #419, `b830b4c`) and this branch contains it. It moved the rules out of `gh_cause` into a standalone function `redact_credentials` in `.devcontainer/codeo-track.sh` (a `sed -E` script with `b header` / `:header` / `:rest` branch labels), so Task 1 copies that whole function, not rule lines. The parity test reads the file, so a later change to the rules fails it rather than drifting.

**Tech Stack:** Bash, `jq`, `sed -E` (the forms the repository already uses), the `shell` suite (`tests/review.test.sh`, `tests/review-docs.test.sh`), the agy stub `tests/fixtures/agy/stub-agy.sh`, `shellcheck`.

**Spec:** none — the issue (#373) is the specification and the reasoning is in this header and `.codeo/373/plan.md`. The standing reference pages, `docs/review-engine.md` and `docs/troubleshooting.md`, are updated by Task 3.

**Decisions** (Q1-Q3 answered by the engineer, all option (a); the rest are the plan's calls, open at the gate).

| Choice | Decision | Rejected, and why |
|---|---|---|
| Where the log lives (Q1) | `mktemp "${TMPDIR:-/tmp}/codeo-agy-unusable.XXXXXX"`, mode 600, outside the repository, never removed by codeo | A 7-day prune (`review.sh` deleting files it did not make); a fixed `.codeo/agy-unusable.log` (agy's raw answer inside the checkout, needs an ignore rule) |
| Redaction (Q2, Q4) | `redact_credentials` as #387 left it, copied verbatim into `review.sh`, plus `ya29.`, `1//`, `AIza` and the query string of an `accounts.google.com/o/oauth2` URL, plus `$HOME` written as `~` (skipped when `HOME` is empty or `/`); a parity test keeps the copied rules identical to `codeo-track.sh`'s | The #371 rules alone (a Google token would reach the log); every absolute path cut to its base name (the log would stop being usable) |
| Where the path goes (Q3) | `; log: <path>` inside the single `codeo: agy not run:` line; no skill text changes | A second stderr line (a skill that shows only the `agy not run` line drops it); editing seven skills (seven `skill:<name>` leases) |
| Which endings keep a log | Only exit 14 | Exits 10-13 and 15 already carry agy's own message or need none; the issue scopes the log to exit 14 and forbids logs on success |
| Order of redact and cut | Redact the whole text, then cut (300 characters in the line, 65536 bytes per stream in the log) | Cut then redact: a secret straddling the cut survives as a partial token (the question #371 left open) |
| When stderr is quoted | Only when stdout has no non-empty `.response` string (an empty response, or stdout that is not JSON); first non-empty stderr line | Always quoting it (a verbose stderr on a response that did answer would bury the denied action) |
| Denied actions shown | `<display_name> (<action>)`, at most 5, then `and N more`; a field that is missing or not a string falls back to the other, then to `?` | Printing the raw JSON (unbounded, unredacted) |
| Log cannot be written | The run still exits 14; the line ends `; log: not kept (<why>)` | Failing the run differently: the cause is still agy's, and the engineer needs it |
| Stub | One new variable, `AGY_STUB_STDERR` (a file printed to stderr by every print run); stdout comes from the existing `reply` mode | A new stub mode per scenario: five modes for what one variable and a reply file express |

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **`run` keeps its contract:** the same exit codes, the same stdout, the same manifest lines and totals, the same guards, the same scratch isolation and `cleanup`. The only visible changes are the text after the dash on exit 14 and the log file that exit leaves.
- **No credential in the line or the log.** Every byte of agy's output that reaches the stderr line or the log passes through `redact_text` first. Nothing is written to the log before it is redacted, and nothing unredacted is kept in a variable that is later printed.
- **Successful runs and every ending other than exit 14 leave nothing behind** in `${TMPDIR:-/tmp}`: Task 2 proves it for exits 0, 10, 11, 12, 13 and 15.
- **Sequenced after #387 (Q4).** Satisfied: #387 is merged and this branch was brought up to date with `main` at `b830b4c` before implementation.
- **#371/#387's copy stays one text.** `.devcontainer/codeo-track.sh` and its template copy are not edited (a managed template: editing it would re-stamp the manifest); the parity test in Task 1 fails if `review.sh`'s `redact_credentials` drifts from either.
- **Out of scope** (from the issue): why agy tries a shell command (#372, merged), and logging on successful runs. Also not changed: `agy_failure_cause`'s classification, the skills' text, `cleanup`.
- **Suite stays green on every commit:** a failing test is committed together with the code that makes it pass.
- **Environment.** No shared environment is configured: no task needs a lease, and every task is proved in this checkout. No task runs on the engineer's host. There is no wiki module: no wiki page changes. agy is not called: the stub replays every case, and nothing goes to Google.
- **Documentation moved by the change** (Task 3): `docs/review-engine.md` (the exit table and the paragraph under it, Privacy), `docs/troubleshooting.md` (the unusable-output entry), and the fragment `changelog.d/373.md`.
- **Proof of done** for every task is a command of the `shell` suite, whose `test` command is `bash tests/run.sh` (no `filter`); its optional pattern argument runs only the test files whose name contains it (`bash tests/run.sh review` runs `review.test.sh`, `review-docs.test.sh` and `review-wiki.test.sh`). The full `bash tests/run.sh` and `shellcheck` close Task 3.

## Review Focus

Inputs the criteria imply but do not spell out; each has its assertion in the task named.

- A secret **straddling the cut**: a token that begins before character 300 of the line (or byte 65536 of a stream) and ends after it leaves no fragment, because redaction runs before the cut (Task 1 for the line, Task 2 for the log).
- **`HOME` empty, `/`, or a prefix of another directory** (`HOME=/home/dev`, text `/home/dev2/x`): bare slashes and neighbours are not rewritten (Task 1).
- **Stdout that is not JSON** (the `garbage` stub) with a stderr diagnostic: no `jq` failure, the stderr line is still surfaced (Task 1).
- **Odd `denied_actions`** (not an array, an entry that is not an object, a null `display_name`, more than 5 entries): no crash, the line stays one line (Task 1).
- **A log that cannot be written**: exit stays 14 and the line says `not kept` (Task 2). **Huge stdout** (100000 bytes): the log stays bounded and says how much was cut (Task 2).

## File Structure

| Path | Change |
|---|---|
| `scripts/review.sh` | `redact_text`, `unusable_detail`, `write_unusable_log` beside `agy_failure_detail`; `agy_failure_detail` and `run` call them |
| `tests/fixtures/agy/stub-agy.sh` | `AGY_STUB_STDERR`, documented in its header comment |
| `tests/review.test.sh` | eleven new cases on the `for c in …` line (Tasks 1-2) |
| `tests/review-docs.test.sh` | a `diagnostics` pin, in the header comment and the `for c in` line |
| `docs/review-engine.md`, `docs/troubleshooting.md` | the exit-14 log and the auto-denied tool behaviour |
| `changelog.d/373.md` | new fragment |
| `docs/plans/2026-12-13-review-exit14-diagnostics-373.md` | this plan |

### Task 1: The cause in the line, redacted

**Files:**
- Modify: `scripts/review.sh` (add `redact_text` and `unusable_detail` beside `agy_failure_detail`; the `unusable output` branch of `agy_failure_detail` calls `unusable_detail`)
- Modify: `tests/fixtures/agy/stub-agy.sh`
- Test: `tests/review.test.sh`

**Interfaces:**
- Produces: `redact_text` (stdin to stdout, line by line); `unusable_detail <stdout-file> <stderr-file>` prints the text after the dash for cause `unusable output` (never empty); `AGY_STUB_STDERR=<file>` makes every print run of the stub write that file to stderr. Task 2 consumes all three.

- [ ] **Step 1: Stub.** In `tests/fixtures/agy/stub-agy.sh`, after the `usage` early exit and before the `case`, add: when `AGY_STUB_STDERR` is set, `cat "$AGY_STUB_STDERR" >&2`. Add its line to the header comment in the form of the others. No test of its own: Steps 2-3 use it.

- [ ] **Step 2: Write the failing tests** in `tests/review.test.sh` (each uses `agy_repo`, `run_split`, `AGY_STUB_MODE=reply AGY_STUB_REPLY=<file>`, `AGY_STUB_STDERR=<file>`; the reply is built with `jq -n`):
  - `run_unusable_output_names_the_denied_actions`: reply `{"status":"SUCCESS","response":"","denied_actions":[{"action":"command","display_name":"Bash"}]}`, stderr `jetski: no output produced — a tool required the "command" permission that headless mode cannot prompt for, so it was auto-denied`. Assert exit 14, one line, `$err` starts `codeo: agy not run: unusable output — agy denied: Bash (command); jetski: no output produced`, and the generic sentence `agy answered, but not with the expected document` is absent. A second reply with six denied actions lists five and ends `and 1 more`.
  - `run_unusable_output_quotes_the_stderr_diagnostic_when_the_response_is_empty`: (a) a non-empty `"response":"x"` with no denied action and stderr text: the line holds the generic sentence and not the stderr text; (b) empty response, no denied action, empty stderr: the generic sentence, unchanged; (c) stdout `this is not json` with stderr text: the stderr text is in the line; (d) the line, minus its prefix, is at most 300 characters.
  - `run_unusable_output_redacts_every_credential_form`: for each of these stderr first lines assert the secret part is absent and `<redacted>` present: `gh: bad credentials ghp_abcDEF123456`, `github_pat_11ABCDEFG0abcdefghij_klmnop`, `Authorization: Bearer abc123`, `curl: Authorization: token 0123456789abcdef0123456789abcdef01234567 rejected`, `gh: 0123456789abcdef0123456789abcdef01234567 is not valid`, `fatal: unable to access https://user:s3cretpw@github.com/x/y.git/`, `error ya29.a0AfH6SMBxyz-_123456789`, `refresh 1//0gAbCdEfGhIjKlMnOpQrStUv-wxyz`, `key AIzaSyA1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q`, `visit https://accounts.google.com/o/oauth2/auth?client_id=abc&state=s3cret to sign in` (the host and path stay, the query goes). Also each shape #387's tests pin for `gh_cause` (JSON-quoted `"Authorization":"Basic …"`, `Authorization : Basic …`, a quoted `token "…"` value, a URL password holding `/`), read from `tests/` once #387 has merged, since agy's stdout is JSON. A line with no credential (`jetski: no output produced`, `authorization: required for this endpoint`) is unchanged.
  - `run_unusable_output_redacts_before_it_cuts`: a stderr line of 285 `x` characters followed by `ghp_` and 30 token characters: the line holds no `ghp_` and no run of the token characters.
  - `run_unusable_output_rewrites_only_the_home_directory`: with `HOME=<dir>` exported to the run, stderr `cannot read <dir>/.gemini/x and <dir>2/y`: the line holds `~/.gemini/x` and `<dir>2/y`. With `HOME=/` and with `HOME=` unset-to-empty, stderr `see /tmp/x`: unchanged.
  - `run_unusable_output_survives_odd_denied_actions`: replies whose `denied_actions` is a string, is `[1,null,"x"]`, is `[{"action":null,"display_name":null}]`, or `[{"display_name":"Bash"}]`: exit 14, one line, no `jq:` text in `$err`; the last prints `Bash`, the third `?`.
  - `review_redaction_keeps_the_codeo_track_rules`: take the body of `redact_credentials` in `.devcontainer/codeo-track.sh` (from its `redact_credentials() {` line to the closing `}` at column 0, comments above it excluded) and assert it is byte-identical to the same function in `scripts/review.sh`; assert the template copy `templates/containers/.devcontainer/codeo-track.sh` holds the same body.

- [ ] **Step 3: Run them to see them fail.**
  Run: `bash tests/run.sh review`
  Expected: FAIL — `run_unusable_output_names_the_denied_actions` reports the line `codeo: agy not run: unusable output — agy answered, but not with the expected document …`; the parity test fails with "no such function".

- [ ] **Step 4: Implement `redact_credentials` and `redact_text`.** First copy `redact_credentials()` character for character from `.devcontainer/codeo-track.sh` (a comment above it names the source and the parity test). Then `redact_text()`, stdin to stdout: `redact_credentials`, piped into one `sed -E` script of these four rules, in this order and form:
  ```
  s/ya29\.[A-Za-z0-9_.-]+/<redacted>/g
  s#(^|[^A-Za-z0-9])1//[A-Za-z0-9_-]{20,}#\1<redacted>#g
  s/AIza[A-Za-z0-9_-]{20,}/<redacted>/g
  s#(accounts\.google\.com/o/oauth2/[A-Za-z0-9_/.-]*\?)[^ "<>]*#\1<redacted>#g
  ```
  Then the home rule in a final `sed`: only when `${HOME:-}` is neither empty nor `/`, with one trailing `/` removed and sed metacharacters escaped, `s#<home>([^A-Za-z0-9_.-]|$)#~\1#g`; otherwise `cat`. A comment above the function names `gh_cause` as the source of the copied lines and says the parity test keeps them in step.

- [ ] **Step 5: Implement `unusable_detail <stdout-file> <stderr-file>`.** From stdout, `jq` reads the denied actions (an array only; each entry rendered `<display_name> (<action>)`, a missing or non-string part replaced by the other, then `?`; first 5, then `and N more`) and whether `.response` is a non-empty string; every `jq` failure is swallowed (stdout may not be JSON). The text is `agy denied: <list>` when there are any; when the response is not a non-empty string it adds the first non-empty line of stderr, joined by `; `. With neither, the generic sentence `agy_failure_detail` prints today. The assembled text goes through `redact_text`, then the newline, CR and non-printable flattening `agy_failure_detail` already applies, then `${text:0:300}`. Change the `unusable output` branch of `agy_failure_detail` to `unusable_detail "$3" "$4"`.

- [ ] **Step 6: Run them to see them pass.**
  Run: `bash tests/run.sh review`
  Expected: `all cases passed`, exit 0.

- [ ] **Step 7: Commit** `tests/fixtures/agy/stub-agy.sh`, `scripts/review.sh`, `tests/review.test.sh` (subject `feat: review.sh names the cause of unusable output, redacted (#373)`).

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'run_unusable_output_redacts_before_it_cuts' tests/review.test.sh` prints `2`.

### Task 2: The redacted diagnostic log

**Files:**
- Modify: `scripts/review.sh` (add `write_unusable_log`; `run` appends `; log: …` for cause `unusable output`)
- Test: `tests/review.test.sh`

**Interfaces:**
- Consumes: `redact_text` and the line from `unusable_detail` (Task 1).
- Produces: `write_unusable_log <exit-code> <point> <detail> <stdout-file> <stderr-file>` prints either the path of a new file or `not kept (<why>)`, and always returns 0. The file is `${TMPDIR:-/tmp}/codeo-agy-unusable.XXXXXX` (from `mktemp`, so mode 600), and holds: a header line `codeo agy diagnostic log — <UTC date> — point <point> — agy exit <code>`; `cause: <detail>`; a line saying the text is redacted and each stream cut at 65536 bytes; `== stdout ==` and the redacted stdout; `== stderr ==` and the redacted stderr. A stream longer than 65536 bytes after redaction is cut there and followed by `[cut: <N> more bytes]`. `run`'s line ends `; log: <path>` or `; log: not kept (<why>)`.

- [ ] **Step 1: Write the failing tests** in `tests/review.test.sh` (each runs with `TMPDIR="$work/tmp"` made beforehand, so the files the run leaves can be counted with `find "$work/tmp" -name 'codeo-agy-unusable.*'`):
  - `run_unusable_output_keeps_a_redacted_log`: the denied reply of Task 1 with planted secrets on both streams (`ghp_…`, `Authorization: Bearer …`, a `ya29.` token inside a stdout field, `$HOME` paths). Assert exit 14; exactly one log file; `$err` ends `; log: <that path>`; the file's mode is `-rw-------` (`ls -l`); it holds `== stdout ==`, `== stderr ==`, `agy exit 0`, `point qc`, `denied_actions`, `<redacted>` and `~/`, and none of the planted secrets; the run's scratch directory is gone (the log is the only file left in `$work/tmp`).
  - `run_unusable_output_bounds_the_log`: stdout a reply file with a 100000-byte field and stderr of 100000 bytes: the log is at most 140000 bytes and holds `[cut: ` twice; a secret that begins 10 bytes before byte 65536 of stdout leaves no `ghp_` in the log.
  - `run_unusable_output_without_a_writable_log_still_exits_14`: a stand-in agy script (as `run_scratch_removed_after_success_failure_and_sigterm` makes its sleeper) that runs `chmod 555 "$TMPDIR"` and prints a reply with no structured output; assert exit 14 and `$err` ending `; log: not kept (`; restore the mode so the scratch can be removed. Skipped with a note when `id -u` is 0 (root can write anywhere).
  - `run_other_endings_leave_no_log`: with `TMPDIR` set to an empty directory, runs with the stub in modes `ok`, `not-signed-in`, `timeout`, `error`, `status-error`, a missing agy command, and a dossier-headed input (exit 15) each leave `find "$work/tmp" -mindepth 1` empty.
  - The 300-character assertion in `run_unusable_output_quotes_the_stderr_diagnostic_when_the_response_is_empty` (Task 1, (d)) now measures the line up to `; log: `; change it here, in the same commit.

- [ ] **Step 2: Run them to see them fail.**
  Run: `bash tests/run.sh review`
  Expected: FAIL — no `codeo-agy-unusable.*` file exists after the exit-14 runs.

- [ ] **Step 3: Implement `write_unusable_log`** with the signature and content under Interfaces. Create the file with `mktemp` and fill it from a group of commands whose failure is caught: on any failure remove the half-written file and print `not kept (<first line of the error, flattened>)`. Redact each stream with `redact_text < file` before it is cut (`head -c 65536`); the cut count is the redacted size minus 65536.

- [ ] **Step 4: In `run`**, after `detail=$(agy_failure_detail …)`: when `$cause` is `unusable output`, set `detail="$detail; log: $(write_unusable_log "$rc" "$point" "$detail" "$out_file" "$err_file")"`. `cleanup` is not changed.

- [ ] **Step 5: Run them to see them pass.**
  Run: `bash tests/run.sh review`
  Expected: `all cases passed`, exit 0.

- [ ] **Step 6: Commit** `scripts/review.sh`, `tests/review.test.sh` (subject `feat: review.sh keeps a redacted diagnostic log on exit 14 (#373)`).

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'run_other_endings_leave_no_log' tests/review.test.sh` prints `2`.

### Task 3: The pages say what the line and the log hold

**Files:**
- Modify: `docs/review-engine.md`, `docs/troubleshooting.md`
- Create: `changelog.d/373.md`
- Test: `tests/review-docs.test.sh`

**Interfaces:**
- Consumes: the behaviour of Tasks 1-2.

- [ ] **Step 1: Write the failing pins** in `tests/review-docs.test.sh`, as a new function `diagnostics` called from the final `for c in` line, with a header-comment line (`diagnostics  review-engine.md and troubleshooting.md document the exit-14 line, its log and the auto-denied tool`). It asserts: in `docs/review-engine.md`'s `## When agy does not run` section, the strings `denied_actions`, `codeo-agy-unusable.`, `65536`, `log: <path>` and `redacted` are present, and `exit 14` is named as the only ending that keeps a log; in the `**agy did not run: unusable output.**` entry of `docs/troubleshooting.md`, `codeo-agy-unusable.`, `denied` and `auto-denied` are present; in review-engine.md's `## Privacy` section, the words `never sent` (or the page's own wording for it, fixed in Step 3) say the log stays on the machine.

- [ ] **Step 2: Run to see it fail.**
  Run: `bash tests/run.sh review-docs`
  Expected: FAIL naming `diagnostics`.

- [ ] **Step 3: Write the documentation.**
  - `docs/review-engine.md`, `## When agy does not run`: the table row for 14 gains the line's new content; a paragraph after the table (a bold lead-in, no new heading, so the Contents list is unchanged) says: on exit 14 the line after the dash names agy's denied actions (`Bash (command)`) and, when agy's response is empty, the first line of its stderr; it ends `; log: <path>`, the path of a redacted copy of agy's stdout and stderr, in `${TMPDIR:-/tmp}` as `codeo-agy-unusable.XXXXXX`, mode 600, each stream cut at 65536 bytes; what is redacted (GitHub tokens, bearer and `Authorization:` values, `token` values, URL passwords, 40 or more hex digits, Google `ya29.`, `1//`, `AIza` and OAuth sign-in query strings, and the home directory as `~`); that no other ending and no successful run keeps a log; that codeo never deletes it. A sentence on the auto-denied tool: agy runs headless in plan mode and cannot ask permission, so a tool that needs it (a shell command) is denied without a prompt, the turn ends with no answer, and the denial is the `denied_actions` entry; the prompts forbid shell commands since #372, and the log shows what happened when one still occurs. `## Privacy` gains one sentence: the log is written only on this machine and is never sent anywhere.
  - `docs/troubleshooting.md`, the unusable-output entry: Symptom gains `; log: <path>` in the quoted line; Cause gains the auto-denied tool and the denied-actions text; Fix gains: open the log, look at `denied_actions` and the stderr section, and delete it when done (codeo does not).
  - `changelog.d/373.md`, in the form of `changelog.d/372.md` (`Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, then one bullet ending `(#373)`) saying that a review that fails with unusable output now names agy's denied actions or stderr and the path of a redacted log.

- [ ] **Step 4: Run to see it pass, then the whole suite and shellcheck.**
  Run: `bash tests/run.sh review-docs`
  Expected: `all cases passed`.
  Run: `bash tests/run.sh`
  Expected: `all cases passed`, exit 0.
  Run: `shellcheck scripts/review.sh tests/review.test.sh tests/review-docs.test.sh tests/fixtures/agy/stub-agy.sh`
  Expected: no output, exit 0.

- [ ] **Step 5: Commit** the two pages, the fragment and the test (subject `docs: the exit-14 line, its diagnostic log and the auto-denied tool (#373)`).

**Proof of done:** `bash tests/run.sh` prints `all cases passed` and exits 0, and the `shellcheck` command of Step 4 prints nothing and exits 0.

## Acceptance criteria → tasks

| Criterion | Task | Where it is proved |
|---|---|---|
| Denied actions (e.g. `Bash`) reported in the stderr message instead of only the generic sentence | 1 | `run_unusable_output_names_the_denied_actions` |
| On exit 14 a redacted diagnostic log is kept and its path printed on stderr | 2 | `run_unusable_output_keeps_a_redacted_log` |
| Tokens and secrets redacted in the log and in the stderr detail | 1, 2 | `run_unusable_output_redacts_every_credential_form`, `…redacts_before_it_cuts`, `…keeps_a_redacted_log`, `…bounds_the_log`, `review_redaction_keeps_the_codeo_track_rules` |
| Successful runs leave no log | 2 | `run_other_endings_leave_no_log` |
| `tests/review.test.sh` covers denied actions, the log and its path, redaction, no log on success | 1, 2 | the cases above |
| `docs/review-engine.md` and `docs/troubleshooting.md` document the log and auto-denied tool behaviour | 3 | `diagnostics` in `tests/review-docs.test.sh` |

## Documentation this change moves

`docs/review-engine.md` (the exit table and the paragraph under it, Privacy), `docs/troubleshooting.md` (unusable output), `changelog.d/373.md`. No flow, sequence or state machine of the system changes beyond the diagram in this plan's header, which is not repeated in the pages (the exit table already carries the behaviour). No wiki page.

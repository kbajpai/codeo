# `codeo serve add` sends the login, `authorize` records it — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A pool host with only `codeo`, `codeo update`, `sshd` and a container engine can be enrolled with `codeo serve add`, and the README, the man page, the `codeo serve` help and the tests say the same thing about it (#299).

**Architecture:** `codeo serve add` (`codeo-pool.sh`, on the home machine) reads the caller's GitHub login with `owner_raw`, checks it can go on a command line, and sends it as an optional fifth word of `codeo serve authorize <type> <blob> <name> [<login>]`. `cmd_authorize` (`codeo-serve.sh`, on the host) uses the login `serve.conf` records when there is one, records the sent login when there is none, and refuses, writing nothing, when the two differ or when neither exists. The `codeo` dispatcher validates the new word. The pages are corrected last.

**Tech Stack:** bash scripts, roff (the man page), Markdown, bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none; the issue (`.codeo/299/issue.md`) and the answers to Q1-Q5 in `.codeo/299/plan.md` are the design: Q1 (a) `add` sends the login, `authorize` records it; Q2 a differing recorded login is refused naming both; Q3-Q5 proceed beside #289, #292 and #293.

## Global Constraints

- **Managed files.** `codeo-serve.sh`, `codeo-pool.sh`, `codeo` and `codeo.1` are edited in `templates/containers/.devcontainer/` only. `bash scripts/containers.sh --force` renders this repository's own `.devcontainer/` copies (the tests read those). Tasks 1-4 run `--force` after their edit; the revision stamp is taken once, in Task 6 (`bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`; `CONTRIBUTING.md`). Until Task 6 `tests/template-manifest.test.sh` fails, so Tasks 1-5 are proved by their own test files and the whole suite is the proof of Task 6 only. `SHA256SUMS` is rewritten by `tools/release.sh prepare`, not here.
- **The login word.** A login sent to `authorize` matches `^[A-Za-z0-9][A-Za-z0-9._-]{0,38}$`. The same check is written three times, in `codeo-pool.sh` (`valid_login`), `codeo-serve.sh` (`valid_login`) and the `codeo` dispatcher (`serve_valid_login`), each with the comment "Keep in step with" the other two, as `valid_pool_name` is.
- **Messages, exactly.** No login recorded and none sent: `serve: no login recorded and none sent: run codeo serve add from the home machine, or codeo serve install here`. Different login: `serve: this host records the login <recorded> but the key belongs to <sent>: run codeo serve install here as <sent>, or codeo serve uninstall first`. Bad login word: `serve: bad login`. `request_login` and its message (`no login recorded: run codeo serve install`) stay as they are: `start`, `status`, `holds` and `check` share them.
- **Compatibility.** `authorize` with three words behaves as before (recorded login kept; none recorded now says the new message). A host whose `codeo` predates this change rejects the fifth word as a usage error, which `add` reports as `could not authorize the key on …`; `codeo update` there is the fix, as the pages already say.
- **The shared sentence.** The help, the man page and the README each carry, after stripping backticks and roff font escapes and collapsing whitespace: `add sends your GitHub login; authorize records it when the host has none and refuses when the host records another`. Task 6's test pins it in all three.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- No issue numbers and no "now", "no longer", "yet" or "still" wording in a sentence written into a page: the pages say what the system does. Changelog: the fragment `changelog.d/299.md`, never `CHANGELOG.md`, headline `Safe to bump mid-workflow: yes`.
- Documentation moved: `.devcontainer/README.md` (*What `add` needs* and *Other things to know*), `docs/setting-up.md` (the *More hosts* paragraph), `docs/quickstart.md` (the host-service paragraph), the man page and the `codeo serve` help. No wiki module is configured. The *why* stays in this plan and the issue.
- Out of scope: how pool hosts are enrolled beyond this case, and the other `authorize`/pool fixes in #291.
- Overlap, settled by Q3-Q5 (proceed and coordinate): #289 and #292 change the same `codeo` template, man page, manifest, README and `tests/codeo-command.test.sh`; #292 and #293 change `docs/setting-up.md`; #293 changes the manifest. The man page and stamp task is last. Whichever pull request merges second rebases, takes the other's text and runs the three Task 6 commands again.
- No shared environment is configured: no task carries a lease marker, and no task runs on the engineer's host. The `skill` exclusive resource is not touched.
- **Proof of done:** each task names its test file (the `shell` suite has no single-test filter; `bash tests/run.sh <pattern>` runs the files whose name contains the pattern). Task 6 ends with the whole suite: `bash tests/run.sh` exits 0 and ends with `all cases passed`.

## Review Focus

- A login that looks like a shell word (`a;b`, `$(x)`, `-x`, one with a space) reaching the remote command line: Tasks 1-3 each refuse it, and Task 2 proves `ssh` is not called.
- The old "bad" case `authorize ssh-ed25519 AAAA a b` becomes a valid five-word call (`b` is a login): Task 3 replaces it with `a b c` in `tests/codeo-command.test.sh`.
- A host that recorded one login being enrolled by another engineer: Task 1 proves nothing is written (no key line, `serve.conf` byte for byte).
- A host with no `serve.conf` at all: Task 1 proves `authorize` creates it with `owner=`, `name=` and the key line, and a later `check` reports the login.
- A re-run of `add` for the same host with the same login: Task 1 proves it changes nothing (`t_authorize_is_idempotent` stays green).

---

### Task 1: `authorize` takes and records the login

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_authorize`, near line 620; the dispatch `authorize)` arm near line 757; the help text lines 47 and 69-70)
- Test: `tests/serve.test.sh` (cases near lines 987-1005 and 1132-1145; the case list near line 1318)

**Interfaces:**
- Produces: `cmd_authorize <key-type> <key-blob> <name> [<login>]`; `valid_login <word>` (succeeds for `^[A-Za-z0-9][A-Za-z0-9._-]{0,38}$`). Output on success is unchanged: `serve: platform <p>`, `serve: hostkey <type> <blob>`, `serve: authorized <name>`.

- [ ] **Step 1: Failing tests** in `tests/serve.test.sh`, registered in the list beside `t_authorize_keeps_the_recorded_login`, all through `inst_reset` and `verb`:
  - Replace the second half of `t_authorize_keeps_the_recorded_login` (the `name=local` only case): `verb authorize ssh-ed25519 AAAAPOOLKEY1 box1` with `serve.conf` holding only `name=local` gives `rc == 1`, `err == "serve: no login recorded and none sent: run codeo serve add from the home machine, or codeo serve install here"`, `serve.conf` unchanged and no `authorized_keys`.
  - `t_authorize_records_the_sent_login`: no `serve.conf` at all; `verb authorize ssh-ed25519 AAAAPOOLKEY1 box1 alice` gives `rc == 0`, `out` the three unchanged lines, `serve.conf` has `owner=alice` and `name=box1`, `authorized_keys` has one line for the key.
  - `t_authorize_accepts_the_login_it_records`: `serve.conf` has `owner=alice`; the same call with `alice` gives `rc == 0` and `owner=alice` is unchanged.
  - `t_authorize_refuses_a_different_login`: `serve.conf` is `owner=alice\nname=local\n`; `verb authorize … box1 bob` gives `rc == 1`, `err == "serve: this host records the login alice but the key belongs to bob: run codeo serve install here as bob, or codeo serve uninstall first"`, `serve.conf` byte for byte as before, no `authorized_keys`.
  - Extend `t_authorize_rejects_bad_key_words_and_names` with the words `"ssh-ed25519 AAAA box1 -alice"`, `"ssh-ed25519 AAAA box1 a;b"`, `"ssh-ed25519 AAAA box1 al\$(x)"`, `"ssh-ed25519 AAAA box1 alice bob"` (each `rc != 0`; the existing nothing-written assertion stays).
- [ ] **Step 2: Run** `bash tests/run.sh serve`. Expected: FAIL on the four new cases and the changed one (`'… box1 alice'` is a usage error today).
- [ ] **Step 3: Implement** in the template: `valid_login` beside `valid_pool_name`; the dispatch arm accepts `$# -eq 4 || $# -eq 5` and passes `"$5"` when given; `cmd_authorize` keeps its present checks and replaces `recorded=$(request_login) || exit 1` with: read `conf_value owner` (strip `\r`); when it is set and has whitespace or control characters, `die 'the login recorded in serve.conf is not usable: run codeo serve install'`; when it is set and a login was sent that is not equal, die with the different-login message; when it is set, use it; when it is not set and a login was sent, use that; when neither, die with the no-login message. `valid_login "$sent"` is checked with the other word checks (`die 'bad login'`), before `need_platform`. `write_conf` is called with the chosen login as before. Update the `authorize` help lines to say the optional `<login>` and the shared sentence's second half: records it when the host has none, refuses when the host records another.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`, then `bash tests/run.sh serve` exits 0.
- [ ] **Step 5: Commit** the template, its rendered copy and the test, staged by name: `fix: authorize records the login add sends (#299)`.

### Task 2: `codeo serve add` sends the login

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_add`, near lines 290-335; help line 48-50)
- Test: `tests/codeo-pool.test.sh` (cases at lines 131-142, 176-190; the list near line 537)

**Interfaces:**
- Consumes: Task 1's five-word `authorize`.
- Produces: `valid_login <word>` (same pattern, "Keep in step with codeo-serve.sh"); the remote command `codeo serve authorize <type> <blob> <name> <login>`.

- [ ] **Step 1: Failing tests.** In `t_add_runs_authorize_with_the_engineers_login` the expected remote command becomes `bash -lc 'codeo serve authorize ssh-ed25519 $pubkey_blob b tester'` (the gh stub answers `STUB_LOGIN`, which is `tester` in this file). New `t_add_refuses_a_login_that_cannot_be_sent`: with `STUB_LOGIN='a;b'` (and, in a loop, `-ab`, `a\$(x)`), `run_pool add b eng@10.0.0.5` gives `rc == 1`, `err` contains `cannot be sent to a pool host`, no `ssh` call in `$POOL_CALLS`, and `pool.conf` unchanged.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-pool`. Expected: FAIL on the remote command text and on the new case.
- [ ] **Step 3: Implement** `valid_login` beside `valid_user`; in `cmd_add`, directly before `need_docker`, `login=$(owner_raw) || exit 1` and `valid_login "$login" || die "the login $login cannot be sent to a pool host: letters, digits, . _ and - only, starting with a letter or digit"`; the remote word becomes `authorize $pk_type $pk_blob $name $login`. The `could not authorize the key` message gains `, updated with codeo update,` after `codeo` so a host with an older `codeo` is named.
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`; `grep -rn 'could not authorize the key' tests/ docs/ .devcontainer/README.md` and fix any assertion or page that pins the old wording in the same task; `bash tests/run.sh codeo-pool` exits 0.
- [ ] **Step 5: Commit** staged by name: `fix: serve add sends the caller's login to authorize (#299)`.

### Task 3: the `codeo` dispatcher passes the login

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`cmd_serve`, the `authorize)` arm near line 1327; a `serve_valid_login` beside `serve_valid_name` near line 1294; the `serve` help lines near 266 and 277)
- Test: `tests/codeo-command.test.sh` (lines 233-247 and 249-260), `tests/codeo-help.test.sh` (line 338)

**Interfaces:**
- Consumes: the login pattern of Global Constraints.
- Produces: `serve_valid_login <word>`; `codeo serve authorize <type> <blob> <name> [<login>]`.

- [ ] **Step 1: Failing tests.** In `t_serve_pool_verbs_run_scripts` add the line `"serve:authorize ssh-ed25519 AAAAC3Nz+/= a alice"` (exit 0 and `codeo-serve.sh authorize ssh-ed25519 AAAAC3Nz+/= a alice pwd=…` called). In `t_serve_pool_bad_arguments_are_usage_errors` replace `"authorize ssh-ed25519 AAAA a b"` with `"authorize ssh-ed25519 AAAA a b c"` and add `"authorize ssh-ed25519 AAAA a -b"`, `"authorize ssh-ed25519 AAAA a a;b"` (exit 2, `usage: `, no script run). In `tests/codeo-help.test.sh` the sentence at line 338 stays and a new assertion checks the help names `[<login>]` for `authorize`.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-command` and `bash tests/run.sh codeo-help`. Expected: FAIL (the five-word call is a usage error; no `[<login>]` in the help).
- [ ] **Step 3: Implement** `serve_valid_login`; the arm accepts four or five words, the fifth passing `serve_valid_login`. The help lists `authorize <type> <blob> <name> [<login>]` and carries the shared sentence in the `serve` description paragraph, next to `add enrols a host…`, and drops "(not codeo serve install)".
- [ ] **Step 4: Render and prove.** `bash scripts/containers.sh --force`; `bash tests/run.sh codeo-command` and `bash tests/run.sh codeo-help` exit 0.
- [ ] **Step 5: Commit** staged by name: `fix: the codeo command passes authorize's login word (#299)`.

### Task 4: the README says what `add` needs and what `authorize` records

**Files:**
- Modify: `.devcontainer/README.md` (*What `add` needs*, the second bullet near line 424; *Other things to know*, lines 489-490)

- [ ] **Step 1: Read** `cmd_authorize` as written in Task 1 and the two paragraphs, so each sentence is true to the code.
- [ ] **Step 2: Edit.** In *What `add` needs*: the second bullet keeps `codeo` installed and `codeo update` run, and gains the shared sentence and the two outcomes: a host with no recorded login takes yours, so `codeo serve install` is not needed there; a host that records another login refuses with `serve: this host records the login <recorded> but the key belongs to <sent>: …`, and the way out is `codeo serve install` there as that login or `codeo serve uninstall` first. Line 489 ("a machine that was only authorized") now says what `authorize` writes: the key line, and `serve.conf` with the sent login, `name` and `port`; line 490 says `authorize` records the login only when none is there and rewrites `name` and `port`, and keeps "a machine that is a pool host for another controller should not also run `install`". The sentence names no ticket.
- [ ] **Step 3: Proof.** `grep -c 'add sends your GitHub login' .devcontainer/README.md` after stripping backticks prints `1` (`tr -d '`' <.devcontainer/README.md | grep -c 'add sends your GitHub login; authorize records it when the host has none and refuses when the host records another'`); `bash tests/run.sh readme` exits 0.
- [ ] **Step 4: Commit** staged by name: `docs: the container README says what a pool host needs and what authorize records (#299)`.

### Task 5: the setup and quick start pages drop the `install` prerequisite

**Files:**
- Modify: `docs/setting-up.md` (the *More hosts* paragraph, line 104), `docs/quickstart.md` (the end of the host-service paragraph, line 168), Create: `changelog.d/299.md`

- [ ] **Step 1: Edit `docs/setting-up.md:104`.** The host needs `codeo` installed and `codeo update` run on it, `sshd` and a container engine, and your own SSH login to it must work without a prompt. Delete "a login recorded there by `codeo serve install` (which needs the home image; … `serve authorize` refuses without a recorded login)". Add: `add` sends your GitHub login and the host records it; a host that already records another login refuses and says which, and `codeo serve install` there as that login or `codeo serve uninstall` is the way out. In `docs/quickstart.md:168` replace "once the host has `codeo`, `codeo update` and `codeo serve install` run on it" with "once the host has `codeo` installed and `codeo update` run on it".
- [ ] **Step 2: Create `changelog.d/299.md`**: the line `Safe to bump mid-workflow: yes`, a blank line, then one bullet: `codeo serve add` sends your GitHub login to the pool host and `codeo serve authorize` records it when the host has none, so a pool host no longer needs `codeo serve install`; a host that records another login refuses and names both (#299).
- [ ] **Step 3: Proof.** `grep -rn 'install' docs/setting-up.md docs/quickstart.md | grep -c 'login recorded there'` prints `0`; `bash tests/run.sh quickstart` and `bash tests/run.sh changelog` exit 0.
- [ ] **Step 4: Commit** staged by name: `docs: a pool host needs no serve install (#299)`.

### Task 6: the man page, the shared sentence, the stamp

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1` (the `\fBadd\fR` and `\fBauthorize\fR` lines near 115 and 119)
- Test: `tests/codeo-help.test.sh` (new `t_serve_login_sentence_is_the_same_everywhere`, in its case list)

- [ ] **Step 1: Failing test.** `t_serve_login_sentence_is_the_same_everywhere` normalises three texts, deleting backticks and the roff escapes `\fB`, `\fR`, `\fI`, turning `\-` into `-` and collapsing whitespace: `codeo help serve` output, `templates/containers/.devcontainer/codeo.1` and `.devcontainer/README.md`. Each must contain `add sends your GitHub login; authorize records it when the host has none and refuses when the host records another`. The man page must also list `[\fIlogin\fR]` on the `authorize` entry, and must not contain `(not \fBcodeo serve install\fR)`.
- [ ] **Step 2: Run** `bash tests/run.sh codeo-help`. Expected: FAIL naming the man page.
- [ ] **Step 3: Edit the man page** at `\fBadd\fR` (replace "(not \fBcodeo serve install\fR)" with the shared sentence, its words in font escapes as the page's neighbours do) and at `\fBauthorize\fR \fItype\fR \fIblob\fR \fIname\fR` (add `[\fIlogin\fR]`).
- [ ] **Step 4: Embed, stamp, render.** In this order: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. After a rebase onto a branch that also stamped (#289, #292, #293), run the three again.
- [ ] **Step 5: Proof.** `bash tests/run.sh` exits 0 and ends with `all cases passed`; `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 6: Commit** staged by name: the template man page and `codeo`, the manifest, the rendered copies and the test: `docs: the man page and help say what authorize records (#299)`.

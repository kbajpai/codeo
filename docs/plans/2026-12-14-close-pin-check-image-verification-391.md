# Close the Pin-Check and Image-Verification Gaps Left by #344 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tools/pins.sh check` refuses every download shape the #344 reviews found it let through, and the dev container image checks the `claude` binary that ends up on `PATH`, with a test that fails when that check is dropped.

**Architecture:** `tools/pins.sh check` stops asking "does the text `sha256sum -c` appear anywhere in this instruction" and judges each `RUN` command by command: every download must be followed by its own check, a check counts only when it is a command, and a download piped on to a shell is refused through any chain. It also judges `ADD` and every `FROM`. The Claude `RUN` in the three Dockerfiles gains a second `sha256sum -c`, on the file `claude install` actually put on `PATH` (Q1 a). A new test file runs the `gh` fingerprint snippet for real and mutates the Claude and agy `RUN`s to prove the tests notice a dropped checksum (Q3 a). `check` stays a text lint, not a Dockerfile parser: its header says so.

**Tech Stack:** bash (4.3 or later, the repository's floor), Dockerfile text, `gpg`, `sha256sum`, `shellcheck`, `bash tests/run.sh`.

**Spec:** `.codeo/391/init.md` (`## Outcome`: the four acceptance criteria) and `.codeo/391/plan.md` Q1-Q7 with their answers; the findings it implements are `.codeo/done/344/qc.md` (M1-M6, N1-N6) and `.codeo/done/344/implement.md` (the deferred minors) on `origin/main`.

## Global Constraints

- **Invariants:** the project configures no invariants document, so there is no invariant to check the plan against.
- **Bash floor:** `tools/pins.sh` and the new test run under bash 4.3 (the macOS CI job checks that floor). The one 4.4-only construct in `pins.sh`, the empty `"${STAGED[@]}"` under `set -u`, is fixed in Task 3, so the header states 4.3, not 4.4. This replaces the `4.4` the dossier's Notes first assumed.
- **`check` stays offline and read-only**, prints nothing when all is well, one `pins: <path>: <what is wrong>` line per fault, exit 1 on a fault. No GNU-only options: bash builtins, `grep -E`, `awk`, `sed` without `-i` (tests may use `sed -i`, as `pins.test.sh` already does).
- **The three Dockerfiles stay identical outside the Project toolchain section** (`tests/example.test.sh` diffs them) and carry the same nine pin values. Every Dockerfile edit in this plan is made three times, byte for byte.
- **Existing dev containers** report an image mismatch until rebuilt, because the Dockerfile's hash changes; that is the same effect #344 had and needs no code.
- **Proof of done.** The suite `shell` has no per-case filter, so each task is proved by `bash tests/run.sh <pattern>`, which runs the one test file whose name holds the pattern; the last task runs the whole suite, `bash tests/run.sh`.
- **Documentation moved:** `docs/installing.md` (the unverified table and the key-rotation paragraph) and `changelog.d/391.md`. `docs/container-templates.md` moves no statement; only the test that reads it is scoped to its section. No wiki module.
- **Environment:** none is configured, so no task needs a lease. Task 8 runs on the engineer's host and comes last, so a failure there sends the change back to Task 4 only.
- **Out of scope** (from the issue): the example's own toolchain downloads, and the `home-guard.test.sh` flake (#363).

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Q1 how to verify what `claude install` leaves on `PATH` | Keep `claude install`; add a second `sha256sum -c` on `readlink -f "$(command -v claude)"`, with the same `${sum}` | (b) copy the checked binary into `~/.local/bin` ourselves: nothing unverified can land, but the layout would be ours to keep in step with Claude Code's updater |
| How `check` judges a `RUN` | Split into commands at `&&`, `||`, `;`, `\|` and judge them in order | A real Dockerfile or shell parser: no such tool is configured here, and the check is a lint; the header says what it cannot see (quoted `&&` or `\|`) |
| Executable proof for criterion 2 (Q3 a) | Run the `gh` snippet under `sh` against generated keyrings; mutate the Claude and agy `RUN` text and require the assertion to fail | (b) run the whole `RUN` under stubs: path rewriting around `rm -rf` is fragile |
| `{ agy install \|\| true; }` (Q4 a) | Keep, with a comment saying why | Drop `\|\| true`: a failing optional tool would fail every build |
| One pull request (Q7) | One | Two: the Dockerfiles, the checker and their tests must agree at every commit |

The new check on the installed Claude binary cannot be proved in this container (no Docker): Task 8 is the proof. If it fails there, because the installer writes a wrapper and not a byte-for-byte copy, the engineer and `/codeo:plan` revisit Q1 before anything ships.

```mermaid
flowchart TD
  A["curl the pinned binary to /tmp/claude"] --> B["sha256sum -c: the download"]
  B --> C["chmod +x, then /tmp/claude install VERSION"]
  C --> D["sha256sum -c: readlink -f of claude on PATH (new)"]
  D --> E["rm /tmp/claude, clear config, claude --version"]
```

## Review Focus

Failure modes the spec implies that no acceptance criterion names. Each has its test in the task that owns the code.

1. **The real Dockerfiles must keep passing.** The Claude and agy `RUN`s hold `case … esac` with `;;`, and the `gh` `RUN` holds an `awk` program containing `&&` inside single quotes; the command-by-command check must not fault them (Task 1: the existing "check passes on this repository" case, kept first).
2. **A URL is not a command.** `RUN echo https://e.test/curl/x` has `curl` as a path segment and must not be taken for a download (Task 1).
3. **`ADD` and `COPY` of local files, `FROM scratch` and `FROM <earlier stage>`** are legitimate and must pass (Task 2).
4. **A Dockerfile that lacks its final newline** must come out of `refresh` without one added (Task 3).
5. **A keyring that lists the same primary key twice** must pass the build as it passes `refresh` (Task 5).

---

### Task 1: `pins.sh check` judges each `RUN` command by command (M1, N2, `pipe_re`, path-qualified `curl`)

**Files:**
- Modify: `tools/pins.sh` (`check_instructions`, its `flush`, `run_re`, `pipe_re`)
- Test: `tests/pins.test.sh`

**Interfaces:**
- Produces: `check_run <rel> <start-line> <instruction>`, called by `check_instructions` for each joined `RUN` instruction (the whole instruction text is passed; non-`RUN` instructions are not). It prints faults through the existing `fault <rel> <message>` and uses these messages, which the tests assert: `line <n> downloads with curl or wget and the download is not checked (sha256sum -c, sha512sum -c or gpg --show-keys)` (existing text, kept), `line <n> starts a second download before the first is checked`, and `line <n> pipes curl or wget into a shell` (existing text, kept).
- Consumes: `fault`, the `apt_re` stripping of `apt-get install` argument lists (kept, so `curl` as a package name stays allowed).

The rules `check_run` applies, after stripping apt argument lists, to the instruction cut into pipelines at `&&`, `||`, `;` (and each pipeline cut into stages at `|`):
- A **download** is a stage whose command word is `curl` or `wget`, path-qualified or not (`/usr/bin/curl`), found where the existing `run_re` finds it today (after `then`, `if`, `env`, `sudo`, `xargs`, `sh -c "…"` and so on). A URL path segment such as `https://e.test/curl/x` is not a command word.
- A **check** is a stage whose command, after removing a leading `then`, `else`, `do`, `{`, `(`, `!`, an assignment prefix `NAME=` and a `"$(` or `$(`, is `sha256sum` or `sha512sum` with `-c`, or `gpg` with `--show-keys`. The same words inside `echo`, after `true`, or in any other command do not count.
- **Order:** a download while an earlier download is still unchecked is the "second download" fault; a download still unchecked at the end of the instruction is the "not checked" fault; a check clears the pending download.
- **Pipe to a shell:** a download stage followed, in the same pipeline, by any stage whose command word (after stripping `sudo`, `env` and its `NAME=` words, `exec`, `command`, `time`, `nice`) is `sh`, `bash`, `dash`, `zsh`, `ash` or `ksh`, path-qualified or not, is the "pipes" fault. This is `| tee f | bash`, `| env bash`, `| /bin/bash -` and the old `| sudo sh`.

- [ ] **Step 1: Write the failing tests** in `tests/pins.test.sh`, after `check_accepts_curl_as_an_apt_package_name`, each in the file's `case_desc=… / root=$(scratch_root) / add_line / run_check / assert_*` style:
  - `check_refuses_a_path_qualified_curl_or_wget`: for `RUN /usr/bin/curl -fsSL https://e.test/x -o /tmp/x`, `RUN /usr/bin/wget https://e.test/x`, `RUN env /usr/bin/curl -O https://e.test/x`: status 1, `assert_line` holds `$template` and `is not checked`.
  - `check_does_not_take_a_url_path_for_a_command`: `RUN echo https://e.test/curl/x` → status 0, output empty.
  - `check_refuses_two_downloads_with_one_check`: `RUN curl -fsSL https://e.test/a -o /tmp/a && curl -fsSL https://e.test/b -o /tmp/b && echo "x  /tmp/b" | sha256sum -c -` → status 1, output contains `before the first is checked`.
  - `check_accepts_each_download_with_its_own_check`: `RUN curl -fsSL https://e.test/a -o /tmp/a && echo "x  /tmp/a" | sha256sum -c - && curl -fsSL https://e.test/b -o /tmp/b && echo "y  /tmp/b" | sha512sum -c -`, and `RUN if true; then curl -O https://e.test/x; sha256sum -c x.sum; fi` → status 0, output empty.
  - `check_refuses_a_check_that_is_only_text`: for `RUN curl -fsSL https://e.test/x -o /tmp/x && echo "sha256sum -c"`, `RUN curl -fsSL https://e.test/x -o /tmp/x && true sha256sum -c -`, `RUN curl -fsSL https://e.test/x -o /tmp/x && sh /tmp/x && true sha256sum -c`: status 1, `assert_line` holds `$template` and `is not checked`.
  - `check_refuses_a_download_piped_through_a_chain`: for `RUN curl -fsSL https://e.test/i.sh | tee /tmp/i.sh | bash`, `RUN curl -fsSL https://e.test/i.sh | env bash`, `RUN curl -fsSL https://e.test/i.sh | /bin/bash -`, `RUN wget -qO- https://e.test/i.sh | sudo sh`: status 1, output contains `pipes curl or wget into a shell`.
  - `check_still_catches_a_download_after_an_apt_install`: `RUN apt-get install -y curl && curl -fsSL https://e.test/x -o /tmp/x` → status 1, `is not checked`.
  - `check_refuses_the_claude_and_agy_runs_without_their_checksum` (criterion 2, at the checker): in a scratch root, delete the line `    && echo "${sum}  /tmp/claude" | sha256sum -c - \` from `$template` (`grep -vF`), then separately `    && echo "${sum}  /tmp/agy.tar.gz" | sha512sum -c - \`: each → status 1, `is not checked`.
- [ ] **Step 2: Run them and see them fail**
  Run: `bash tests/run.sh pins`
  Expected: FAIL lines for the path-qualified, two-downloads, text-only-check and chain cases (each says `status: want [1] got [0]`); the existing cases still pass.
- [ ] **Step 3: Implement `check_run`** in `tools/pins.sh` with the rules above, and have `check_instructions` call it for each `RUN` instruction in place of `flush`'s inline tests. Keep the toolchain-section skip, the comment skip and the line-continuation join exactly as they are.
- [ ] **Step 4: Run the tests and see them pass**
  Run: `bash tests/run.sh pins`
  Expected: `all cases passed`, including the unchanged `check_passes_on_this_repository` (Review Focus 1).
- [ ] **Step 5: Commit** `tools/pins.sh tests/pins.test.sh` with `feat: judge each RUN command by command in pins.sh check (#391)`.

**Proof of done:** `bash tests/run.sh pins` prints `all cases passed` and exits 0.

### Task 2: `pins.sh check` refuses a remote `ADD`, a digest-less `FROM`, and a tag that differs between files (M1, N2, M6)

**Files:**
- Modify: `tools/pins.sh` (`check_instructions`, `check`)
- Test: `tests/pins.test.sh`

**Interfaces:**
- Produces: `check_add <rel> <line> <instruction>` and `check_from <rel> <line> <text>`; messages the tests assert: `line <n>: ADD <url> fetches a download nothing checks (use --checksum=sha256:<64 hex>, or curl and sha256sum -c)`, `line <n>: FROM <image> has no digest (@sha256:<64 hex> or @${NAME})`, and, from `check`, `the first FROM tag is [<tag>] but <template path> has [<tag>]`.
- Consumes: `fault`, `pin_files`.

Rules (Q5):
- **ADD:** an `ADD` instruction with a source starting `http://` or `https://` is a fault, unless its flags hold `--checksum=sha256:` followed by 64 lowercase hex digits. A local source, and `COPY` of any kind, never faults.
- **FROM:** every `FROM` line, **including those inside the Project toolchain section** (a later `FROM` replaces the checked base wherever it stands), must name `@sha256:<64 hex>` or `@${NAME}`, except `FROM scratch` and a `FROM` of a stage defined earlier in the file with `AS <name>` (flags such as `--platform=…` and a trailing `AS <name>` are ignored when reading the image). The first `FROM` keeps its stricter existing rule, `FROM ubuntu:<tag>@${UBUNTU_DIGEST}`.
- **Tag:** the tag in the first `FROM` is read per file; every file whose tag differs from the template's is a fault.
- ADD and the toolchain: the `ADD` rule applies outside the toolchain section only, like the download rules.

- [ ] **Step 1: Write the failing tests** in `tests/pins.test.sh`:
  - `check_refuses_a_remote_add`: `ADD https://e.test/x.tar.gz /tmp/`, `ADD --chown=dev:dev http://e.test/x /tmp/x` → status 1, output contains `ADD`.
  - `check_accepts_a_remote_add_with_a_checksum_and_local_adds`: `ADD --checksum=sha256:` plus 64 `a` plus ` https://e.test/x /tmp/x`, `ADD x.tar.gz /tmp/`, `COPY x /tmp/x` → status 0, output empty; `ADD --checksum=sha256:abc https://e.test/x /tmp/x` → status 1.
  - `check_refuses_a_second_from_without_a_digest`: lines `FROM alpine:3.20`, `FROM alpine:3.20 AS build`, `FROM --platform=linux/amd64 alpine`, each added with `add_line` and again with `inside` → status 1, output contains `has no digest`.
  - `check_accepts_a_second_from_with_a_digest_a_scratch_or_a_stage`: `FROM alpine:3.20@sha256:` plus 64 `b`, `FROM ubuntu:26.04@${UBUNTU_DIGEST} AS two`, `FROM scratch`; and the two lines `FROM alpine:3.20@sha256:<64 b> AS build` then `FROM build` (added in that order) → status 0, output empty.
  - `check_wants_the_same_ubuntu_tag_in_all_three_files`: `sed -i 's|^FROM ubuntu:[^@]*@|FROM ubuntu:24.04@|'` on the example only → status 1, `assert_line` holds `examples/csharp-angular/.devcontainer/Dockerfile` and `tag`.
- [ ] **Step 2: Run them and see them fail**
  Run: `bash tests/run.sh pins`
  Expected: FAIL for the five new cases (`status: want [1] got [0]` for the refusals, and any case that expects a pass failing only if the rules are wrong).
- [ ] **Step 3: Implement `check_add` and `check_from`**, call `check_from` for every `FROM` line before the toolchain skip (so it sees lines inside the section), call `check_add` for instructions outside it, and record each file's first-`FROM` tag in `check` for the comparison against the template's. Rewrite the header comment of `tools/pins.sh` so its `check` paragraph lists these rules and the rules from Task 1, and says what the lint cannot see (an `&&` or `|` inside quotes).
- [ ] **Step 4: Run the tests and see them pass**
  Run: `bash tests/run.sh pins`
  Expected: `all cases passed`.
- [ ] **Step 5: Commit** `tools/pins.sh tests/pins.test.sh` with `feat: refuse remote ADD, digest-less FROM and a differing tag in pins.sh check (#391)`.

**Proof of done:** `bash tests/run.sh pins` prints `all cases passed` and exits 0; `bash tools/pins.sh check` prints nothing and exits 0.

### Task 3: `pins.sh refresh` and header fixes (N5, N6, trap, trailing newline, changed-checksum note)

**Files:**
- Modify: `tools/pins.sh` (`fetch_ubuntu`, `stage_file`, `refresh`'s trap and note logic, the header comment)
- Test: `tests/pins.test.sh`

**Interfaces:**
- Consumes: `run_refresh`, `make_fixtures`, `set_tag`, `tree_sum`, `scratch_root` already in `tests/pins.test.sh`.

- [ ] **Step 1: Write the failing tests** (after `refresh_writes_nothing_when_any_fetch_fails`):
  - `refresh_asks_the_registry_for_both_manifest_list_types`: after the successful run in `refresh_rewrites_every_pin_in_all_three_files`, `curl_args` contains both `application/vnd.oci.image.index.v1+json` and `application/vnd.docker.distribution.manifest.list.v2+json` (N5).
  - `refresh_keeps_a_missing_final_newline` (Review Focus 4): in a scratch root, strip the final newline of the example's Dockerfile (`printf '%s' "$(<file)" > file`), `set_tag`, `run_refresh … --accept-key`, then the last byte of the example is not a newline (`last=$(tail -c1 "$f"; echo x); last=${last%x}`) while the template's still is, and `diff` of the two files with a trailing newline added to the first shows only pin lines.
  - `refresh_notes_a_checksum_that_moved_under_an_unmoved_version_in_any_file`: scratch root with the fixtures of `refresh_rewrites_every_pin_in_all_three_files`; set the example's `ARG CLAUDE_VERSION=9.9.9` (the fixture version) and leave its old `CLAUDE_SHA256_AMD64`; `run_refresh … --accept-key` → the `CLAUDE_SHA256_AMD64` line holds `CHANGED under the same version`. Today it does not, because the note is judged from the template's old version alone.
  - `refresh_trap_survives_an_empty_staged_list`: `grep -qF '${STAGED[@]+"${STAGED[@]}"}' "$pins"` (the form that expands safely under `set -u` on bash 4.3).
  - `pins_sh_header_states_its_floor_and_its_rules`: the header (the leading `#` block) contains `bash 4.3`, `ADD`, `FROM` and `second download`.
- [ ] **Step 2: Run them and see them fail**
  Run: `bash tests/run.sh pins`
  Expected: FAIL for all five new cases.
- [ ] **Step 3: Implement.** (a) `fetch_ubuntu` sends two `-H "Accept: …"` headers, the OCI index type and the Docker manifest-list type (the `.manifests` array test already fits both). (b) `stage_file` writes each line with a newline only when `read` saw one, so a final line without it is written without it. (c) The trap becomes `rm -f ${STAGED[@]+"${STAGED[@]}"}`. (d) The "CHANGED under the same version" note is added when, for any file whose value of that checksum differs, the same file's companion value (`CLAUDE_VERSION` for `CLAUDE_SHA256_*`, the `AGY_URL_*` of the same architecture for `AGY_SHA512_*`) already equals the new one. (e) The header says `Needs bash 4.3 or later` where it lists the tools.
- [ ] **Step 4: Run the tests and see them pass**
  Run: `bash tests/run.sh pins`
  Expected: `all cases passed`; `pins_sh_is_shellcheck_clean` is among them.
- [ ] **Step 5: Commit** `tools/pins.sh tests/pins.test.sh` with `fix: refresh keeps a final newline, accepts a manifest list and notes a moved checksum (#391)`.

**Proof of done:** `bash tests/run.sh pins` prints `all cases passed` and exits 0.

### Task 4: The Claude `RUN` checks the binary on `PATH` (N1), with the order tests and comments (M2, N4)

**Files:**
- Create: `tests/image-verify.test.sh`
- Modify: `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, `examples/csharp-angular/.devcontainer/Dockerfile` (the same edits in each)

**Interfaces:**
- Produces, in `tests/image-verify.test.sh`: `instructions <file>` (the Dockerfile with comments dropped and continuation lines joined, one line per instruction, as `tests/agy-image.test.sh` defines it), `claude_run <file>` (the joined instruction that holds `/tmp/claude install`), `claude_verified <instruction-text>` (returns 0 when the three order rules below hold, 1 otherwise, printing the rule that failed), and `agy_verified <instruction-text>`. The file loops over the three Dockerfiles at `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile` and `examples/csharp-angular/.devcontainer/Dockerfile`, prints `FAIL <case>: …` per failure, and ends `all cases passed` or exits 1, as `agy-image.test.sh` does.

`claude_verified` holds when, in the instruction: the first `sha256sum -c -` comes before `chmod +x /tmp/claude`, which comes before `/tmp/claude install`; a second `sha256sum -c -` comes after `/tmp/claude install` and before `claude --version`, and its `echo` holds `"${sum}  ` and `readlink -f "$(command -v claude)"`; and the first check's `echo` holds `"${sum}  /tmp/claude"`. `agy_verified` holds when `sha512sum -c -` comes before `tar -xzf`, which comes before `install -D`.

- [ ] **Step 1: Write the failing test file** with these cases, each run for all three Dockerfiles:
  - `claude_run_checks_the_download_then_the_installed_binary`: `claude_verified "$(claude_run "$f")"` returns 0.
  - `claude_verified_fails_when_the_checksum_is_dropped` (criterion 2): from the real instruction, build four mutated texts (the first `sha256sum -c -` segment removed; the second removed; every `${sum}` replaced by `x`; the first check moved after `chmod +x /tmp/claude`) and require `claude_verified` to return 1 for each. Build the mutations with bash parameter expansion on the instruction text.
  - `agy_run_checks_before_it_unpacks_or_installs`: `agy_verified` returns 0 on the real instruction and 1 when `sha512sum -c -` is removed or moved after `tar -xzf`.
  - `agy_install_failure_is_explained`: the comment block directly above the agy `RUN` (the contiguous `#` lines before its `ARG`s) contains `|| true` and `optional` (M2).
  - `header_comment_says_apt_is_signature_checked`: line 4 of each file contains `signature-checked` and `not version-pinned` (N4).
- [ ] **Step 2: Run it and see it fail**
  Run: `bash tests/run.sh image-verify`
  Expected: `FAIL claude_run_checks_the_download_then_the_installed_binary: …` (no second check yet) and `FAIL agy_install_failure_is_explained`, `FAIL header_comment_says_apt_is_signature_checked`, for each of the three files; the mutation and agy-order cases already pass.
- [ ] **Step 3: Edit the three Dockerfiles identically.** (a) In the Claude `RUN`, insert after `&& /tmp/claude install "${CLAUDE_VERSION}" \` the line `    && echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - \`. (b) Change the comment above the Claude block so it says the build checks the downloaded binary and then the installed one. (c) Above the agy `RUN`, add a comment: `agy install || true` is kept because agy is optional and the vendor's own installer ignores a failure of that step the same way; the `agy --version` on the last line fails the build when no usable binary exists. (d) Line 4 becomes: `# Every download outside the "Project toolchain" section is pinned and checked (apt packages are signature-checked, not version-pinned): the pins are the ARG lines (UBUNTU_DIGEST, GH_APT_FINGERPRINTS, ...). What you add there is yours to pin and check.`
- [ ] **Step 4: Run the tests and see them pass**
  Run: `bash tests/run.sh image-verify`, then `bash tests/run.sh example`, `bash tests/run.sh agy-image`, `bash tests/run.sh devcontainer` and `bash tools/pins.sh check`
  Expected: `all cases passed` from each test, and no output from `pins.sh check` (the new second check is a check, so Task 1's rules accept it).
- [ ] **Step 5: Commit** the new test and the three Dockerfiles with `feat: check the claude binary on PATH against CLAUDE_SHA256_* (#391)`.

**Proof of done:** `bash tests/run.sh image-verify` prints `all cases passed` and exits 0.

### Task 5: The `gh` fingerprint snippet runs for real, and sorts with `-u` (N3, M4, gh assertions)

**Files:**
- Modify: `tests/image-verify.test.sh`, the three Dockerfiles (one token), `tests/pins.test.sh` (one assertion)

**Interfaces:**
- Produces, in `tests/image-verify.test.sh`: `gh_snippet <dockerfile>`, which prints the shell text of the `gh` `RUN` from `fp="$(` through the end of the compare group (`exit 1; }; }`), with `/tmp/gh-keyring.gpg` replaced by `"$KEYRING"`; run as `GH_APT_FINGERPRINTS=<list> KEYRING=<file> sh -c "$(gh_snippet "$f")"`. A generated keyring comes from `gpg --batch --quick-gen-key` in a scratch `GNUPGHOME` (as `tests/pins.test.sh` does); `gpg` is already a dependency of that suite.

- [ ] **Step 1: Write the failing cases**, for all three Dockerfiles:
  - `gh_snippet_passes_when_the_keyring_matches`: keyring with key A, list = A's fingerprint → exit 0.
  - `gh_snippet_fails_on_an_extra_or_missing_fingerprint`: list = `A,B` (B not in the keyring) → exit 1 and stderr contains `gh keyring: fingerprints are`; keyring with keys A and B, list = A → exit 1.
  - `gh_snippet_fails_on_an_unreadable_keyring`: `KEYRING` names a file that does not exist → exit 1.
  - `gh_snippet_accepts_a_keyring_that_lists_a_key_twice` (M4, Review Focus 5): keyring = `cat keyA keyA`, list = A → exit 0.
  - `gh_run_removes_the_downloaded_keyring_after_installing_it`: in the joined `gh` instruction, `rm -f /tmp/gh-keyring.gpg` comes after `install -m 0644 /tmp/gh-keyring.gpg` (the existing test checks `gpg --show-keys` comes before the install; this one is the other half).
  - In `tests/pins.test.sh`, extend `the_fingerprint_pipeline_is_the_same_text_in_the_dockerfile_and_the_tool` so it also requires the text `LC_ALL=C sort -u | paste -sd,` in `tools/pins.sh` and in the template.
- [ ] **Step 2: Run them and see them fail**
  Run: `bash tests/run.sh image-verify` and `bash tests/run.sh pins`
  Expected: `FAIL gh_snippet_accepts_a_keyring_that_lists_a_key_twice` (the Dockerfile sorts without `-u`, so it computes `A,A`) and the extended `pins` case; the other new cases already pass.
- [ ] **Step 3: Change `LC_ALL=C sort |` to `LC_ALL=C sort -u |`** on the fingerprint line in all three Dockerfiles.
- [ ] **Step 4: Run the tests and see them pass**
  Run: `bash tests/run.sh image-verify`, `bash tests/run.sh pins`, `bash tests/run.sh devcontainer`, `bash tests/run.sh example`
  Expected: `all cases passed` from each.
- [ ] **Step 5: Commit** with `test: run the gh fingerprint snippet and sort it with -u (#391)`.

**Proof of done:** `bash tests/run.sh image-verify` and `bash tests/run.sh pins` each print `all cases passed`.

### Task 6: Documentation and changelog (M3, M5, N4 text, the seed-file test scope)

**Files:**
- Modify: `docs/installing.md`, `tests/pins.test.sh`
- Create: `changelog.d/391.md`

**Interfaces:**
- Consumes: `doc_section <file> <heading prefix>` in `tests/pins.test.sh`.

What `docs/installing.md` must say afterwards:
- In "What is downloaded and not verified": the "in a running container" row stops saying the `install` step "may fetch files itself". A new row, "Anything `claude install` or `agy install` fetches besides the binary, during the image build", says: the `claude` on `PATH` and the agy binary are the ones checked against their recorded checksums, and nothing else either installer fetches is checked. The phrase `update themselves` stays in the running-container row.
- In "What is pinned": the key-rotation paragraph says that a project's own Dockerfile is a seed file, so after a `gh` key rotation its `GH_APT_FINGERPRINTS` is copied from the template by hand; `refresh --accept-key` rewrites codeo's own three files only. The build-flow diagram gains the second Claude check (`claude install, then sha256sum -c on the installed binary`).

- [ ] **Step 1: Write the failing tests** in `tests/pins.test.sh`:
  - `installing_md_says_what_the_install_steps_fetch`: the table rows hold `claude install` and `agy install` and `image build`, and the running-container row does not hold `may fetch files itself`.
  - `installing_md_says_how_a_seed_dockerfile_gets_a_new_key`: the "What is pinned" section holds `GH_APT_FINGERPRINTS`, `seed` and `by hand`; its Mermaid block holds `installed binary`.
  - Change `container_templates_md_says_the_pins_are_a_seed_file` to read only `doc_section docs/container-templates.md "## Managed and seed files"`, still requiring `tools/pins.sh` and `seed` in it.
- [ ] **Step 2: Run them and see them fail**
  Run: `bash tests/run.sh pins`
  Expected: FAIL for the two new `installing_md_…` cases; the scoped seed case fails too if that section does not yet name `tools/pins.sh`, in which case add one sentence to it (a project's Dockerfile keeps its pins; `tools/pins.sh` checks codeo's own three files only).
- [ ] **Step 3: Edit `docs/installing.md` as above, and write `changelog.d/391.md`** in the format of `changelog.d/344.md` (the `Safe to bump mid-workflow: yes` line, a blank line, one bullet per change): the image checks the `claude` binary on `PATH`; `pins.sh check` refuses remote `ADD`, a digest-less `FROM`, a differing tag, a path-qualified download, several downloads under one check, a check that is only text and a download piped through `tee` or `env`; `refresh` accepts a manifest list and keeps a final newline. Each bullet ends `(#391)`.
- [ ] **Step 4: Run the tests and see them pass**
  Run: `bash tests/run.sh pins`, `bash tests/run.sh changelog`, `bash tests/run.sh links`
  Expected: `all cases passed` from each.
- [ ] **Step 5: Commit** with `docs: say what the install steps fetch and how a seed Dockerfile takes a new gh key (#391)`.

**Proof of done:** `bash tests/run.sh pins` and `bash tests/run.sh changelog` print `all cases passed`, and `bash tests/run.sh links` exits 0.

### Task 7: The whole suite

**Files:** none.

- [ ] **Step 1: Run everything**
  Run: `bash tools/pins.sh check`
  Expected: no output, exit 0.
  Run: `bash scripts/containers.sh --check`
  Expected: exit 0.
  Run: `shellcheck tools/pins.sh tests/image-verify.test.sh tests/pins.test.sh`
  Expected: no output, exit 0.
  Run: `bash tests/run.sh`
  Expected: `all cases passed`, exit 0, no `=== FAIL` line. A failure in `home-guard.test.sh` alone is #363's flake: rerun it alone with `bash tests/run.sh home-guard` and record both runs.
- [ ] **Step 2: Check that nothing stray is left**
  Run: `git status --short`
  Expected: only the files this plan names.

**Proof of done:** `bash tests/run.sh` exits 0 with `all cases passed`.

### Task 8: The engineer's Docker builds

Runs on: the engineer's host

**Files:** none.

This is the only proof that the second `sha256sum -c` of Task 4 passes on a real image, which is the part of N1 that no test here can show. The branch must be pushed first. The context is the branch's remote build context, so no checkout is needed; each command is one command, with no shell syntax, and runs unchanged in bash, PowerShell or cmd.

- [ ] **Step 1: A build must succeed.**
  Run: `docker build --no-cache -t codeo-verify-391 https://github.com/kbajpai/codeo.git#feat/391-close-pin-check-image-verification:.devcontainer`
  Expected: the build finishes, and the Claude step ends without `did NOT match`.
- [ ] **Step 2: The installed binary is the pinned one.**
  Run: `docker run --rm codeo-verify-391 sha256sum /home/dev/.local/share/claude/versions/2.1.346`
  Expected: the printed checksum equals the `ARG CLAUDE_SHA256_AMD64` value in `.devcontainer/Dockerfile` on an `amd64` host (`ARM64` on an arm64 host). If the path does not exist, report what `docker run --rm codeo-verify-391 ls /home/dev/.local/share/claude/versions` prints.
- [ ] **Step 3: A wrong pin must still fail the build.**
  Run: `docker build --no-cache --build-arg CLAUDE_SHA256_AMD64=0000000000000000000000000000000000000000000000000000000000000000 -t codeo-verify-391-bad https://github.com/kbajpai/codeo.git#feat/391-close-pin-check-image-verification:.devcontainer`
  Expected: the build fails at the first `sha256sum -c`, with `sha256sum: WARNING: 1 computed checksum did NOT match`, before `chmod` and `claude install`.
- [ ] **Step 4: Report** the three outcomes and the host's architecture. If Step 1 fails at the new check, do not change anything: the installer is not leaving a byte-for-byte copy, and Q1 goes back to the engineer.

**Proof of done:** Step 1 exits 0, Step 2 prints the pinned checksum, and Step 3 exits non-zero with the checksum message.

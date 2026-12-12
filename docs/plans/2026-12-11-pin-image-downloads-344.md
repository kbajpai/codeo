# Pin and Verify the Dev Container Image's Downloads Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every download the dev container image makes is pinned and checked, so a rebuild cannot take different bytes than the ones a maintainer recorded, and a release refreshes the pins with one command.

**Architecture:** The pins are `ARG` lines in the template Dockerfile (Q3 a): the base image's index digest, the `gh` apt keyring's set of primary-key fingerprints, and, for Claude Code and agy, a version or URL plus a checksum per architecture. The two installer scripts are no longer run (Q1 a): the Dockerfile downloads each pinned binary, checks it with `sha256sum -c` or `sha512sum -c`, and does what the script did afterwards. `tools/pins.sh` (Q4 a) has `check` (offline, run by the suite) and `refresh` (network, run by the engineer before `release.sh prepare`). A mismatch fails the build at the step that downloaded it.

**Tech Stack:** Dockerfile, bash, `curl`, `jq`, `gpg`, `sha256sum`/`sha512sum`, `bash tests/run.sh`, `shellcheck`.

**Spec:** `.codeo/344/init.md` (`## Outcome`: the three acceptance criteria); `.codeo/344/plan.md` Q1-Q6 and their answers; `docs/installing.md` ("What is downloaded and not verified"); `.codeo/done/290/plan.md` Q6 (the C9 promise).

```mermaid
flowchart TD
  subgraph build [docker build, every step fails on a mismatch]
    A["FROM ubuntu:26.04@digest"] --> B["gh keyring: fetch, compare fingerprints, then trust"]
    B --> C["Claude Code: fetch binary, sha256sum -c, claude install"]
    C --> D["agy: fetch archive, sha512sum -c, install"]
  end
  subgraph release [release worktree, before release.sh prepare]
    R1["pins.sh refresh"] --> R2["engineer reads the diff"]
    R2 --> R3["containers.sh --force, commit"]
  end
  R1 -. "rewrites the ARG lines in three Dockerfiles" .-> A
```

## Global Constraints

- **Invariants.** None configured (`.invariants` is unset), so no check is made.
- **Environment.** None configured (`environment.resource` is unset): no task carries `Needs lease:`, and everything the suite proves runs in this checkout. The exclusive resource `skill` is not touched: no path here falls under `skills/**` or `tests/*-skill.test.sh`, so the footprint lists `exclusive: none`.
- **Order.** Task 5 is the only task that runs on the engineer's host; it sits after the tasks the suite proves and before the documentation (Task 6), because what it observes about `claude install` can change one documentation row.
- **Shell.** The lock's `host` is `container`, so Task 5 is marked `Runs on: the engineer's host`. Every command in it is one `docker` command with no variable, substitution, quote, glob, `&&` or `./` path, so no shell question is needed and no command is labelled `Shell:`.
- **Proof form (a call, not the default).** The suite `shell` has no `filter`. Each task's proof is `bash tests/run.sh <pattern>`, `run.sh`'s own one-file form, which runs only the test files whose name contains the pattern and exits non-zero on any failure. The whole `bash tests/run.sh` is the last step of Task 6.
- **Pinned values (read 2026-12-11).** Task 1 and 2 write these; Task 4's last step re-reads all of them and corrects any that moved.
  - `UBUNTU_DIGEST=sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd` (the tag `26.04`'s multi-architecture index).
  - `GH_KEY_FINGERPRINTS=2C6106201985B60E6C7AC87323F3D4EA75716059,7F38BBB59D064DBCB3D84D725612B36462313325` (sorted, `LC_ALL=C`; the first key expired 2026-09 and is still in the keyring).
  - `CLAUDE_VERSION=2.1.345`; `CLAUDE_SHA256_AMD64=ae700e8ead0ca546017716bb07d708b13647de63e0cb9218eed14f3ec59139d6`; `CLAUDE_SHA256_ARM64=15c947b38f057fae24a172a02f236e5d08dab8377f2c7b152c41905f59975ac1`.
  - `AGY_URL_AMD64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.29-4984632496750592/linux-x64/cli_linux_x64.tar.gz`; `AGY_SHA512_AMD64=c1a8daa2fba8a7e03d2281c524bf48ff8f76d83d8f91b8dda24d9638b913eed3c98a83bc7b2d3e46ca285ce908bc363ac0d04332a37b53ffa24bab989f892c26`.
  - `AGY_URL_ARM64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.29-4984632496750592/linux-arm/cli_linux_arm64.tar.gz`; `AGY_SHA512_ARM64=040fbdca9f8baac95744e03d5861229745861d694ef59c5c52d24b9fc430e31f99f3a355debac8692dde8a9f260e2a85842c9611d0df4dc52cf92149b3ec1b3b`.
- **Three copies stay equal outside the toolchain section.** `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile` and `examples/csharp-angular/.devcontainer/Dockerfile` carry byte-identical text outside `# ---- Project toolchain` … `# ---- End project toolchain` (`tests/containers.test.sh` `codeos_dockerfile_equals_the_template_outside_the_toolchain_section`, `tests/example.test.sh` `the_dockerfile_extends_the_template_only_inside_its_section`). Every Dockerfile edit below is made in the template and copied to the other two.
- **The template names no Python** (`tests/containers.test.sh` greps the template Dockerfile for `python`, case-insensitively) and none of `dotnet|nodejs|npm|terraform|google-cloud|gcloud|postgresql|kubectl|docker.io|docker-ce` (`tests/devcontainer.test.sh`), comments included.
- **Plain bash** for `tools/pins.sh` and its test (`CONTRIBUTING.md`): no Python. `shellcheck` clean.
- **The Dockerfile is a seed file.** `containers.sh` writes it only when absent and `codeo update` never rewrites it, so a project that already has a Dockerfile keeps its own lines and receives the new pins only by copying them. No managed file changes, so no `containers.sh --stamp` and no `templates/containers.manifest` edit (#336 also edits that manifest; this plan does not touch it). `docs/container-templates.md` says this in Task 6.
- **Out of scope** (the issue): `codeo update`'s `SHA256SUMS` check and the sandbox image. **Not here (Q6 a):** the example's own toolchain downloads (`dotnet-install.sh`, NodeSource, Docker's apt key, kubectl, Playwright's Chrome) go to a new issue through `/codeo:issue`; `tools/pins.sh check` does not read a toolchain section.
- **What a pin proves.** A recorded checksum was read from the vendor over TLS when an engineer ran `refresh`; it stops a rebuild from changing, it does not prove who published the bytes. `docs/installing.md` says so in Task 6.
- **Documentation moved:** `docs/installing.md` (the section, Task 6), `docs/container-templates.md` (the seed-file sentence, Task 6), `docs/release-checklist.md` (the refresh step, Task 6). No wiki module is configured (`modules` is unset), so no wiki page changes. No page's flow changes except the new build flow, drawn as Mermaid in `docs/installing.md`.

## Review Focus

- **A vendor republishes different bytes at the same version or URL.** The build fails at that step with the tool's own mismatch line (intended); `refresh` then shows a changed checksum for an unchanged version, which the engineer reads before accepting it. Task 4 pins "unchanged version, changed checksum" as a printed `CHANGED` warning.
- **GitHub rotates the `gh` key between releases.** Every rebuild fails with `gh keyring: fingerprints are …, expected …` until the next `refresh --accept-key`. That is the price of the check; the error line names the fix. Task 1 pins the message, Task 4 the flag.
- **A build on `amd64` never exercises the `arm64` values** (and the reverse). `check` and `refresh` cover their format and source; Task 5 runs the host's own architecture and names the other as a command to run on a host of that kind.
- **`claude install <version>` may fetch again** while the binary running it already is that version. If Task 5 sees a second download, `docs/installing.md` says that second fetch is checked only by Claude itself.
- **Both tools update themselves in a running container** (Q2 a). The pin covers the image as built; `docs/installing.md` lists the self-update as unverified.

---

## Task 1: Pin the base image and check the `gh` key

**Files:**
- Modify: `templates/containers/.devcontainer/Dockerfile` (the `FROM` line and the `gh` block, lines 4 and 18-27), `.devcontainer/Dockerfile` and `examples/csharp-angular/.devcontainer/Dockerfile` (the same lines)
- Test: `tests/devcontainer.test.sh` (`dockerfile_is_ubuntu_2604_with_the_tools`, one new case)

**Interfaces:**
- Produces: `ARG UBUNTU_DIGEST` before the first `FROM`; `ARG GH_KEY_FINGERPRINTS` before the `gh` `RUN`; the awk program `awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}'` that Task 3 and 4 reuse verbatim.

- [ ] **Step 1: Write the failing tests** in `tests/devcontainer.test.sh`. Change the `FROM` assertion in `dockerfile_is_ubuntu_2604_with_the_tools` to `[[ "$first" == 'FROM ubuntu:26.04@${UBUNTU_DIGEST}' ]]` (single-quoted, so the `$` is literal) and add `grep -qE '^ARG UBUNTU_DIGEST=sha256:[0-9a-f]{64}$' <<<"$code"`. Add the case `dockerfile_trusts_the_gh_key_only_after_comparing_fingerprints` (register it in the file's list of cases, as the others are), asserting on `dockerfile_code`:
  - a line matching `^ARG GH_KEY_FINGERPRINTS=([0-9A-F]{40})(,[0-9A-F]{40})*$`;
  - the string `-o /tmp/gh-keyring.gpg` is present and `-o /etc/apt/keyrings/githubcli-archive-keyring.gpg` is not (the key is not written to the trusted place by the download);
  - the exact awk program above is present, and `gpg --show-keys --with-colons` comes on an earlier line than `install -m 0644 /tmp/gh-keyring.gpg /etc/apt/keyrings/githubcli-archive-keyring.gpg`;
  - the string `gh keyring: fingerprints are` is present (the failure names both sets).
- [ ] **Step 2: Run them to see them fail.** `bash tests/run.sh devcontainer` → exit 1, with `FAIL` lines naming the `FROM` and the missing `GH_KEY_FINGERPRINTS`.
- [ ] **Step 3: Edit the template Dockerfile**, then copy the same lines to the other two. Above the first `FROM`, a three-line comment saying that every download in the file is pinned and checked, that the pins are the `ARG` lines, and that overriding one with `--build-arg` is only for proving a build fails; then `ARG UBUNTU_DIGEST=sha256:a8417def…0edd` (the full value is in Global Constraints) and `FROM ubuntu:26.04@${UBUNTU_DIGEST}`. Replace the `gh` `RUN` with the block below; only the first five commands change, the `deb` line, `apt-get update`, `apt-get install … gh \` and `rm -rf /var/lib/apt/lists/*` stay as they are (the existing test pins `gh \` as a line end).

  ```dockerfile
  ARG GH_KEY_FINGERPRINTS=2C6106201985B60E6C7AC87323F3D4EA75716059,7F38BBB59D064DBCB3D84D725612B36462313325
  RUN install -d -m 0755 /etc/apt/keyrings \
      && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /tmp/gh-keyring.gpg \
      && fp="$(gpg --show-keys --with-colons /tmp/gh-keyring.gpg | awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}' | LC_ALL=C sort | paste -sd,)" \
      && { [ "$fp" = "${GH_KEY_FINGERPRINTS}" ] || { echo "gh keyring: fingerprints are ${fp}, expected ${GH_KEY_FINGERPRINTS}" >&2; exit 1; }; } \
      && install -m 0644 /tmp/gh-keyring.gpg /etc/apt/keyrings/githubcli-archive-keyring.gpg \
      && rm -f /tmp/gh-keyring.gpg \
  ```
- [ ] **Step 4: Run the tests.** `bash tests/run.sh devcontainer`, `bash tests/run.sh containers` and `bash tests/run.sh example` each exit 0 (the last two are the three-copies equality).
- [ ] **Step 5: Commit.** `git add templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile tests/devcontainer.test.sh && git commit -m "feat: pin the dev container base image by digest and check the gh key fingerprints (#344)"`

**Proof of done:** `bash tests/run.sh devcontainer` exits 0, and so do `bash tests/run.sh containers` and `bash tests/run.sh example`.

## Task 2: Replace the two installer scripts with pinned, checked downloads

**Files:**
- Modify: the three Dockerfiles (the Claude Code and agy blocks at the end, lines 53-65 of the template; the comments above them are rewritten)
- Test: `tests/devcontainer.test.sh` (`dockerfile_is_ubuntu_2604_with_the_tools`: the two installer assertions), `tests/agy-image.test.sh` (rewritten cases)

**Interfaces:**
- Consumes: Task 1's three-copy rule.
- Produces: the `ARG` names in Global Constraints (`CLAUDE_VERSION`, `CLAUDE_SHA256_AMD64`, `CLAUDE_SHA256_ARM64`, `AGY_URL_AMD64`, `AGY_SHA512_AMD64`, `AGY_URL_ARM64`, `AGY_SHA512_ARM64`) that Tasks 3 and 4 read and write; the lines `&& claude --version` and `&& agy --version` ending their `RUN`s.

- [ ] **Step 1: Write the failing tests.**
  - `tests/devcontainer.test.sh`: replace the `claude.ai/install.sh` assertion with: `ARG CLAUDE_VERSION=` matches `[0-9]+\.[0-9]+\.[0-9]+`; both `ARG CLAUDE_SHA256_AMD64=` and `…_ARM64=` are 64 lowercase hex; the code holds `sha256sum -c -`; it does not hold `claude.ai/install.sh`. Keep `&& claude --version$`.
  - `tests/agy-image.test.sh`: the `instructions` helper stays. `installer_url` goes. Cases become: `template_installs_agy_after_checking_its_sha512_in_one_run` (the joined `RUN` that holds `sha512sum -c -` also holds `tar -xzf /tmp/agy.tar.gz -C /tmp antigravity`, `install -D -m 0755 /tmp/antigravity` and ends `&& agy --version`); `template_runs_no_installer_script` (neither `antigravity.google/cli/install.sh` nor `claude.ai/install.sh` appears outside comments, and no instruction pipes `curl` into `bash` or `sh`); `template_installs_agy_after_claude` (the line of `&& agy --version` is after the line of `&& claude --version`); `template_has_four_agy_pins` (`AGY_URL_AMD64`/`ARM64` match `^ARG AGY_URL_(AMD64|ARM64)=https://storage\.googleapis\.com/antigravity-public/[^ ]+$`, `AGY_SHA512_*` are 128 lowercase hex); `template_says_agy_is_optional` (unchanged); `rendered_dockerfile_installs_agy_as_the_template_does` (the joined `RUN` holding `sha512sum -c -` is identical in the template and `.devcontainer/Dockerfile`).
- [ ] **Step 2: Run them to see them fail.** `bash tests/run.sh agy-image` and `bash tests/run.sh devcontainer` → exit 1 with `FAIL` lines naming the missing `ARG`s.
- [ ] **Step 3: Edit the template, then copy to the other two.** Keep the sentence that Claude Code is left to update itself in a running container and that the installer's first run writes state which only `settings.json` survives, and add that agy updates itself too. Replace the two `RUN`s with the following (the `ARG` values are the ones in Global Constraints):

  ```dockerfile
  ARG CLAUDE_VERSION=2.1.345
  ARG CLAUDE_SHA256_AMD64=ae700e8e…39d6
  ARG CLAUDE_SHA256_ARM64=15c947b3…5ac1
  RUN case "$(dpkg --print-architecture)" in \
          amd64) arch=x64; sum="${CLAUDE_SHA256_AMD64}" ;; \
          arm64) arch=arm64; sum="${CLAUDE_SHA256_ARM64}" ;; \
          *) echo "no pinned Claude Code build for $(dpkg --print-architecture)" >&2; exit 1 ;; \
      esac \
      && curl -fsSL "https://downloads.claude.ai/claude-code-releases/${CLAUDE_VERSION}/linux-${arch}/claude" -o /tmp/claude \
      && echo "${sum}  /tmp/claude" | sha256sum -c - \
      && chmod +x /tmp/claude \
      && /tmp/claude install "${CLAUDE_VERSION}" \
      && rm -f /tmp/claude \
      && find "${CLAUDE_CONFIG_DIR}" -mindepth 1 -maxdepth 1 ! -name settings.json -exec rm -rf {} + \
      && claude --version
  ```

  and, with `AGY_*` `ARG`s above it (four lines, full values in Global Constraints):

  ```dockerfile
  RUN case "$(dpkg --print-architecture)" in \
          amd64) url="${AGY_URL_AMD64}"; sum="${AGY_SHA512_AMD64}" ;; \
          arm64) url="${AGY_URL_ARM64}"; sum="${AGY_SHA512_ARM64}" ;; \
          *) echo "no pinned agy build for $(dpkg --print-architecture)" >&2; exit 1 ;; \
      esac \
      && curl -fsSL "${url}" -o /tmp/agy.tar.gz \
      && echo "${sum}  /tmp/agy.tar.gz" | sha512sum -c - \
      && tar -xzf /tmp/agy.tar.gz -C /tmp antigravity \
      && install -D -m 0755 /tmp/antigravity "/home/${USERNAME}/.local/bin/agy" \
      && rm -f /tmp/agy.tar.gz /tmp/antigravity \
      && { agy install || true; } \
      && agy --version
  ```

  `claude install <version>` and `agy install || true` are the last steps of `claude.ai/install.sh` and `antigravity.google/cli/install.sh` as they stood on 2026-12-11; the comment above each block says so, in one line, so a reader knows where the steps came from.
- [ ] **Step 4: Run the tests.** `bash tests/run.sh agy-image`, `devcontainer`, `containers`, `example` each exit 0.
- [ ] **Step 5: Commit.** `git add templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile tests/devcontainer.test.sh tests/agy-image.test.sh && git commit -m "feat: install Claude Code and agy from pinned, checksummed downloads, not their installer scripts (#344)"`

**Proof of done:** `bash tests/run.sh agy-image` exits 0 and `bash tests/run.sh devcontainer` exits 0.

## Task 3: `tools/pins.sh check`

**Files:**
- Create: `tools/pins.sh`, `tests/pins.test.sh`

**Interfaces:**
- Produces: `bash tools/pins.sh check` (exit 0 ok; 1 with one `pins: <relative path>: <what is wrong>` line per fault; 2 on a bad call with a `usage:` line on stderr). `PINS_ROOT` (default: the parent of the script's directory) names the repository root, so tests run on scratch copies. Functions Task 4 uses: `pin_value <file> <NAME>` (prints the value of the one `ARG NAME=` line; returns 1 when there are none or more than one), `pin_files` (prints the three Dockerfile paths relative to `PINS_ROOT`, the template first), `readonly PIN_NAMES=(UBUNTU_DIGEST GH_KEY_FINGERPRINTS CLAUDE_VERSION CLAUDE_SHA256_AMD64 CLAUDE_SHA256_ARM64 AGY_URL_AMD64 AGY_SHA512_AMD64 AGY_URL_ARM64 AGY_SHA512_ARM64)` and `pin_ok <NAME> <value>` (the format rule: digest `^sha256:[0-9a-f]{64}$`; fingerprints 40 uppercase hex, comma-separated, sorted `C`, no repeats; version `^[0-9]+\.[0-9]+\.[0-9]+$`; sha256 64 and sha512 128 lowercase hex; agy URL `^https://storage\.googleapis\.com/antigravity-public/[^[:space:]]+$`).

`check` reads, for each of the three files: all nine pins present once and well-formed; the three files agree on every value; the first `FROM` is `FROM ubuntu:<tag>@${UBUNTU_DIGEST}`; and, outside the toolchain section, no line pipes `curl` or `wget` into `bash` or `sh`, and every instruction (continuation lines joined) that runs `curl` or `wget` also holds `sha256sum -c`, `sha512sum -c` or `gpg --show-keys`.

- [ ] **Step 1: Write `tests/pins.test.sh`** with the harness of `tests/release.test.sh` (`set -euo pipefail`, scratch dir, `fail`, a final `all cases passed`). A helper `scratch_root` copies the three real Dockerfiles to the same relative paths under a scratch `PINS_ROOT`. Cases (assertions on exit status and the printed lines):
  - `check_passes_on_this_repository`: `bash tools/pins.sh check` exits 0 and prints nothing.
  - `check_names_each_missing_pin`: for each name in `PIN_NAMES`, delete its `ARG` line from the scratch template: exit 1, a line holding the template's path and the name.
  - `check_names_a_malformed_pin`: for three names (digest, fingerprints, agy URL) replace the value with `x`: exit 1, the name printed. Also a fingerprint list out of order, and one with a repeat.
  - `check_names_a_pin_that_differs_between_files`: change `CLAUDE_VERSION` in the example only: exit 1, the name and both paths printed.
  - `check_refuses_an_installer_piped_into_a_shell` and `check_refuses_a_download_with_no_check`: append `RUN curl -fsSL https://example.test/i.sh | bash` and `RUN curl -fsSL https://example.test/x -o /tmp/x` above the toolchain section: exit 1 for each.
  - `check_ignores_the_toolchain_section`: the same two lines inside the section: exit 0.
  - `check_wants_the_from_line_to_use_the_digest_arg`: `FROM ubuntu:26.04` bare: exit 1.
  - `the_fingerprint_pipeline_is_the_same_text_in_the_dockerfile_and_the_tool`: the awk program from Task 1 occurs, byte for byte, in `tools/pins.sh` and in the template Dockerfile.
  - `bad_calls_exit_2`: no argument, `frob`, `check extra`: exit 2, a line starting `usage: pins.sh`.
  - `pins_sh_is_shellcheck_clean`.
- [ ] **Step 2: Run it to see it fail.** `bash tests/run.sh pins` → exit 1 (`tools/pins.sh` does not exist).
- [ ] **Step 3: Implement `tools/pins.sh`** with `check` and the helpers above. Header comment in the style of `tools/rulesets.sh` (this repository only, not part of the shipped plugin; usage; exit codes; `PINS_ROOT`). `refresh` is Task 4: until then it prints `pins: refresh is not written yet` and exits 2.
- [ ] **Step 4: Run it.** `bash tests/run.sh pins` exits 0.
- [ ] **Step 5: Commit.** `git add tools/pins.sh tests/pins.test.sh && git commit -m "feat: add tools/pins.sh check for the dev container image's pins (#344)"`

**Proof of done:** `bash tests/run.sh pins` exits 0, and `bash tools/pins.sh check` run at the repository root exits 0 with no output.

## Task 4: `tools/pins.sh refresh`

**Files:**
- Modify: `tools/pins.sh`, `tests/pins.test.sh`

**Interfaces:**
- Consumes: Task 3's `pin_value`, `pin_files`, `PIN_NAMES`, `pin_ok`.
- Produces: `bash tools/pins.sh refresh [--accept-key]`: exit 0, one line per pin, `pins: <NAME> unchanged` or `pins: <NAME> <old> -> <new>`; exit 1 with one `pins:` line and **no file written** on any refusal or failed fetch. Order: every value is fetched and checked first, the three files are rewritten only after all nine are good.

**What it reads** (all through `curl -fsSL`, with a 30 s `--max-time`; `jq` and `gpg` are required and named in one `pins: needs <tool>` line when missing):
- `UBUNTU_DIGEST`: the tag is the one in the template's `FROM ubuntu:<tag>@`. A bearer token from `https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/ubuntu:pull` (`.token`), then `https://registry-1.docker.io/v2/library/ubuntu/manifests/<tag>` with `Accept: application/vnd.oci.image.index.v1+json`; the digest is `sha256:` plus the `sha256sum` of the response body (it is content-addressed; checked on 2026-12-11 to equal the registry's `docker-content-digest`: `a8417def…`). The body must have a `.manifests` array, so a single-image manifest (one architecture) is refused.
- `CLAUDE_VERSION` and the two checksums: `https://downloads.claude.ai/claude-code-releases/latest` (a version, `^[0-9]+\.[0-9]+\.[0-9]+$`), then `…/<version>/manifest.json`, `.platforms["linux-x64"].checksum` and `.platforms["linux-arm64"].checksum`.
- `AGY_*`: `https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/linux_amd64.json` and `…/linux_arm64.json`, `.url` and `.sha512` (the two manifests must agree on `.version`, or `refresh` stops: it never mixes versions).
- `GH_KEY_FINGERPRINTS`: the keyring downloaded to a temp file and read with the Task 1 awk pipeline. When the set differs from the recorded one, `refresh` prints `pins: GH_KEY_FINGERPRINTS <old> -> <new>` and `pins: the gh apt key changed; read it, then run refresh --accept-key`, exits 1 and writes nothing, unless `--accept-key` is given.
- When `CLAUDE_VERSION` or the agy version is unchanged but a checksum differs, the line reads `pins: <NAME> <old> -> <new> CHANGED under the same version` (and does not need a flag: the engineer sees it, and the build still fails on a bad one).

- [ ] **Step 1: Write the failing tests** in `tests/pins.test.sh`. A stub `curl` goes first on `PATH` in a scratch `bin/`: it takes the last argument as the URL, reads `$PINS_FIXTURES/<url with every non-alphanumeric character replaced by _>`, writes it to the `-o` file when given and to stdout otherwise, and exits 22 when the fixture is missing (what `curl -f` does on an HTTP error). Fixtures: a registry index body (`{"manifests":[…]}`) whose `sha256sum` the test computes, a token body, both Claude files, both agy manifests, and a keyring built offline: `GNUPGHOME=<scratch> gpg --batch --pinentry-mode loopback --passphrase '' --quick-gen-key 'pins-test <t@example.test>' ed25519 sign never`, then `gpg --export` to the fixture; the expected fingerprint comes from `gpg --with-colons --fingerprint`. Cases:
  - `refresh_rewrites_every_pin_in_all_three_files`: with `--accept-key`, exit 0; the three scratch files hold the fixture values; `check` on the scratch root exits 0; every one of the nine names has a printed line.
  - `refresh_twice_reports_unchanged`: the second run prints nine `unchanged` lines and leaves the files byte-identical.
  - `refresh_stops_on_a_changed_key_set_without_accept_key`: exit 1, the files byte-identical, both fingerprint sets and `--accept-key` in the output.
  - `refresh_writes_nothing_when_any_fetch_fails`: remove the arm64 agy fixture, run with `--accept-key`: exit 1, the files byte-identical, no `->` line printed for the pins already read.
  - `refresh_refuses_an_agy_url_outside_google_storage`, `refresh_refuses_a_claude_checksum_that_is_not_64_hex`, `refresh_refuses_a_single_architecture_registry_manifest`, `refresh_refuses_agy_manifests_that_disagree_on_the_version`: exit 1, files byte-identical.
  - `refresh_flags_a_new_checksum_under_the_same_version`: the Claude fixture keeps the version and changes the amd64 checksum: the line ends `CHANGED under the same version`.
  - `refresh_keeps_the_ubuntu_tag`: the registry URL fetched (the stub logs each URL) contains the tag from the `FROM` line, set to `24.04` in the scratch file.
  - `refresh_needs_its_tools`: with `PATH` lacking `jq`, exit 1 and `pins: needs jq`.
  - `refresh_bad_calls_exit_2`: `refresh --frob`, `refresh extra`.
- [ ] **Step 2: Run them to see them fail.** `bash tests/run.sh pins` → exit 1 on the new cases.
- [ ] **Step 3: Implement `refresh`** in `tools/pins.sh`: `fetch_*` functions that each set the variables for their pins and return 1 with a `pins:` line on any fault, `pin_ok` on every value before any write, and `rewrite_pin <NAME> <value>` that rewrites the `ARG NAME=` line in each of the three files with a line-by-line loop and `[[ $line == "ARG $name="* ]]` (no `sed` with the value in its pattern: the agy URL holds `/` and `.`), through a temp file and `mv`. Remove the "not written yet" stub.
- [ ] **Step 4: Run them.** `bash tests/run.sh pins` exits 0.
- [ ] **Step 5: Take the real values.** Run `bash tools/pins.sh refresh` at the repository root (the network is reachable in this container). Expected: nine `unchanged` lines, because Tasks 1 and 2 wrote today's values. If a vendor has moved since, the new values are written and shown; a changed `GH_KEY_FINGERPRINTS` stops with the `--accept-key` message, which is the engineer's to decide: report it and stop. Then `bash tools/pins.sh check` exits 0.
- [ ] **Step 6: Commit.** `git add tools/pins.sh tests/pins.test.sh` (and the three Dockerfiles when step 5 changed a value) then `git commit -m "feat: add tools/pins.sh refresh, run at every release (#344)"`

**Proof of done:** `bash tests/run.sh pins` exits 0, and a second `bash tools/pins.sh refresh` prints nine `unchanged` lines and exits 0.

## Task 5: Prove on the engineer's host that a build fails when a pin does not match

Runs on: the engineer's host

**Files:** none changed. Results are recorded in `.codeo/344/implement.md` by `/codeo:implement`.

**Interfaces:**
- Consumes: Tasks 1-4's Dockerfile and pins. The commands run from the repository root. "On an `amd64` host" is an Intel/AMD machine; on Apple silicon or another `arm64` host, read `ARM64` for `AMD64` in the two checksum builds.

- [ ] **Step 1: Build as it is.** `docker build -f .devcontainer/Dockerfile -t codeo-pins-check .devcontainer` → exits 0.
- [ ] **Step 2: Read the Claude step's output for a second download.** `docker build --no-cache --progress=plain -f .devcontainer/Dockerfile -t codeo-pins-check .devcontainer` → exits 0. In the output of the `claude install` step, note whether it downloads anything (any `downloads.claude.ai` or "Downloading" line) beyond the `curl` before it. Record yes or no; Task 6 words one row from it.
- [ ] **Step 3: The installed versions are the pinned ones.** `docker run --rm codeo-pins-check claude --version` → prints a line beginning `2.1.345`. `docker run --rm codeo-pins-check agy --version` → prints a line containing `1.5.29`.
- [ ] **Step 4: Four builds that must fail**, each exits non-zero at the step named and prints the line shown:
  - `docker build --build-arg UBUNTU_DIGEST=sha256:0000000000000000000000000000000000000000000000000000000000000000 -f .devcontainer/Dockerfile .devcontainer` → fails at `FROM`; the output says the image was not found.
  - `docker build --build-arg GH_KEY_FINGERPRINTS=0000000000000000000000000000000000000000 -f .devcontainer/Dockerfile .devcontainer` → fails at the `gh` step with `gh keyring: fingerprints are 2C6106…, expected 0000…`.
  - `docker build --build-arg CLAUDE_SHA256_AMD64=0000000000000000000000000000000000000000000000000000000000000000 -f .devcontainer/Dockerfile .devcontainer` → fails with `sha256sum: WARNING: 1 computed checksum did NOT match`.
  - `docker build --build-arg AGY_SHA512_AMD64=00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000 -f .devcontainer/Dockerfile .devcontainer` → fails with `sha512sum: WARNING: 1 computed checksum did NOT match`.
- [ ] **Step 5 (optional, on a host of the other architecture).** The same Step 1 command, and Step 4's two checksum builds with the other architecture's `ARG` names. Not having such a host is recorded as "arm64 pins checked by `tools/pins.sh check` only", never as passed.
- [ ] **Step 6: Clean up.** `docker image rm codeo-pins-check`.

**Proof of done:** Step 1 exits 0, Step 3 prints the two versions, and the four Step 4 builds each exit non-zero with the line shown.

## Task 6: Documentation, the release checklist step and the changelog fragment

**Files:**
- Modify: `docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `tests/pins.test.sh`
- Create: `changelog.d/344.md`

- [ ] **Step 1: Write the failing tests** in `tests/pins.test.sh`:
  - `installing_md_lists_only_what_is_still_unverified`: in the section from `## What is downloaded and not verified` to the next `## `, no table row mentions `FROM ubuntu:26.04`, `claude.ai/install.sh`, `antigravity.google/cli/install.sh` or the `gh` apt key; a row mentions each of `update themselves` (Claude Code and agy), `apt` (the packages) and `SHA256SUMS` (`codeo update`); the sentence beginning `Pinning the rest is a separate piece of work` is gone.
  - `installing_md_says_what_is_pinned`: the section "What is pinned" names `UBUNTU_DIGEST`, `GH_KEY_FINGERPRINTS`, `CLAUDE_VERSION`, `tools/pins.sh refresh`, and holds a ```` ```mermaid ```` block.
  - `release_checklist_has_the_refresh_step_before_prepare`: `bash tools/pins.sh refresh` and `bash tools/pins.sh check` both occur in `docs/release-checklist.md`, and the first is on an earlier line than the first `bash tools/release.sh prepare`.
  - `container_templates_md_says_the_pins_are_a_seed_file`: the page contains `tools/pins.sh` and the words `seed`.
- [ ] **Step 2: Run them to see them fail.** `bash tests/run.sh pins` → exit 1 on the four new cases.
- [ ] **Step 3: Write the pages.**
  - `docs/installing.md`, section "What is downloaded and not verified": the table keeps four rows: *apt packages* (Ubuntu's, and `gh` from GitHub's repository: apt checks their signatures, and the versions are not pinned); *Claude Code and agy in a running container* (each updates itself, so after the first update the binary is not the pinned one, and nothing in codeo checks it); *the pinned checksums themselves* (read from the vendor over TLS when an engineer ran `refresh`: they stop a rebuild from changing, and do not show who published the bytes); *`codeo update`* (the existing row, unchanged). If Task 5 Step 2 saw a second download, add to the Claude row that `claude install` fetches again and that fetch is checked only by Claude. "What is pinned" gains: the base image by digest (`UBUNTU_DIGEST`, the `26.04` tag's index, so `amd64` and `arm64`), the `gh` keyring by the set of its primary-key fingerprints (`GH_KEY_FINGERPRINTS`), Claude Code by version and SHA256 per architecture, agy by URL and SHA512 per architecture, each beside its existing bullets for the sandbox image and the plugin tag. It says the Dockerfile no longer runs either installer script, that a build fails with the tool's mismatch line when a pin is wrong, that a refresh at every release moves the pins (`bash tools/pins.sh refresh`, in `docs/release-checklist.md`), and that a key rotation by GitHub breaks rebuilds until the next `refresh --accept-key`. A `flowchart TD` of the four build steps (the one in this plan's header, without the release subgraph). Delete the paragraph "Pinning the rest is a separate piece of work…".
  - `docs/container-templates.md`, "Managed and seed files": one sentence under the seed list: the Dockerfile's pins (the `ARG` lines named in `docs/installing.md`) are refreshed in the template at each release; as the Dockerfile is a seed, a project that wants newer pins copies those lines from the template.
  - `docs/release-checklist.md`, step 6, before the `git worktree add` block: a paragraph and a code block, placed after `git worktree add … && cd ../codeo-release` and before `bash tools/release.sh prepare`: run `bash tools/pins.sh refresh`, read each `pins:` line (a `CHANGED under the same version` line, or a changed `gh` key, is read twice; a key change needs `--accept-key` and the engineer's say), run `bash tools/pins.sh check`, read `git diff`, and commit the three Dockerfiles as their own commit (`chore: refresh the image pins`), because `prepare` refuses a working tree that is not clean. `refresh` rewrites this repository's own Dockerfile and the example's itself; `bash scripts/containers.sh --force` is not needed, since the Dockerfile is a seed file and no managed file changes.
  - `changelog.d/344.md`: header `Safe to bump mid-workflow: yes`; bullets: the dev container image pins its base image by digest and checks the `gh` key's fingerprints; Claude Code and agy are installed from pinned, checksummed binaries and no installer script is run; a build fails when a digest, fingerprint or checksum differs; `tools/pins.sh` refreshes the pins at each release; a project's existing Dockerfile is not rewritten (#344).
- [ ] **Step 4: Run them.** `bash tests/run.sh pins` exits 0; `bash tests/run.sh links` exits 0; `bash tests/run.sh readme` exits 0.
- [ ] **Step 5: The whole suite.** `bash tests/run.sh` exits 0, and `bash scripts/containers.sh --check` exits 0.
- [ ] **Step 6: Commit.** `git add docs/installing.md docs/container-templates.md docs/release-checklist.md changelog.d/344.md tests/pins.test.sh && git commit -m "docs: say what the image pins, add the refresh step to the release checklist (#344)"`

**Proof of done:** `bash tests/run.sh` exits 0 (the whole suite), and `bash tests/run.sh pins` prints `all cases passed`.

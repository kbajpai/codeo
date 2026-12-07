# Document every `CODEO_*` variable the code reads, and test it — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every `CODEO_*` variable the shipped code reads is in a documentation page or on a reasoned allowlist, `codeo serve --help` and `codeo.1` list `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT`, and a new test fails when a variable is neither (#301).

**Architecture:** One new test, `tests/env-docs.test.sh`, scans the shipped code for reads (`$CODEO_X`, `${CODEO_X…}`) and checks each name against the documentation pages and `tests/env-allow.tsv` (`name<TAB>reason`). The scan is a function of a root directory, so one case can run it over a scratch tree holding an undocumented variable and prove it is caught. The two serve variables get fixed assertions in the existing help and man-page tests (Q3). Docs gain only the lines the test and the issue demand (Q2).

**Tech Stack:** bash, `tests/*.test.sh` pattern (`bash tests/run.sh <pattern>`), `shellcheck`. Plain bash only: no committed file may need Python (`CONTRIBUTING.md`).

**Spec:** none; the issue (`.codeo/301/issue.md`) and the answers to Q1-Q3 in `.codeo/301/plan.md` are the design.

## Global Constraints

- **Scanned** (reads): `scripts/ lib/ hooks/ tools/ .devcontainer/ .sbx/ install.sh`, skipping `*.md`, `*.1`, `*.json`, `*.tsv`, `Dockerfile*`. Not scanned: `tests/`, `templates/containers/` (copies of the same scripts), `examples/`, `docs/plans/`. A read is `$CODEO_X` or `${CODEO_X…}`; a name only assigned, exported, or in a comment or heredoc terminator (`CODEO_MAN_PAGE`) is not one.
- **Documented** (Q1): the name appears as a whole word in any of `docs/*.md`, `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `.devcontainer/codeo.1`. A script's own `--help` does not count.
- **Allowlist** (Q2): `tests/env-allow.tsv`, tab-separated `name<TAB>reason`, `#` comment lines allowed, sorted, one row per name, reason never empty. A row whose variable is no longer read, or is now documented, fails the test: the list cannot rot.
- **Classification of the issue's five** (decided at plan time): `CODEO_PLUGIN_URL` is user-facing and documented; `CODEO_PLUGIN_BASE`, `CODEO_ASSUME_YES`, `CODEO_NO_MAN_PAGE`, `CODEO_INIT_FETCHED` are internal and allowlisted. Every other undocumented variable (19, plus `CODEO_RELEASE_RAW_BASE` and `CODEO_RELEASE_TEST_CMD` from `tools/`) is allowlisted, including `CODEO_SERVE_LOCK_TRIES` and `CODEO_SERVE_LOCK_SLEEP`.
- **Serve variables** (Q3): fixed assertions that `codeo serve --help` ENVIRONMENT and `codeo.1` ENVIRONMENT name `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT`. No general help-versus-reads check here.
- **Templates are the source.** `.devcontainer/codeo` and `.devcontainer/codeo.1` are rendered copies: edit `templates/containers/.devcontainer/codeo` and `.../codeo.1` (with `@CODENAME@` for the codename, as the neighbouring lines do), then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force` (`CONTRIBUTING.md`).
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`). New code passes `shellcheck`.
- Changelog: the fragment `changelog.d/301.md`, never `CHANGELOG.md`.
- **Documentation moves** (Task 3): `docs/setting-up.md` (two paragraphs) and `.devcontainer/README.md` (one section). No other page changes; no wiki module is configured; no diagram changes.
- **Out of scope:** restructuring docs; variables code only sets and never reads; a general help-versus-reads check (Q3).
- No invariants document and no shared environment are configured: no lease markers; every task runs in this checkout. No task is marked `Runs on:`: every command here is for this session's shell.
- Order: Task 1's final run is deliberately red on exactly two names; Tasks 2-3 turn it green.

## Review Focus

- A name that is only assigned or exported (`export CODEO_X=1`, `CODEO_X=1 cmd`) or sits in a comment: not a read, must not fail. Pinned by Task 1's scratch-tree case.
- A documented name that is a prefix of an undocumented one (`CODEO_SERVE_HOME` documented, `CODEO_SERVE_HOME_X` read): whole-word match, so the longer name is caught. Pinned by Task 1.
- An allowlist row with an empty reason, a duplicate, or out of order: fails with the row named. Pinned by Task 1.
- An allowlisted variable that later gets documented: fails as stale. Pinned by Task 1.
- The serve help gains two variables: `tests/codeo-help.test.sh` pins the exact ENVIRONMENT set per command, so its `serve` line must change with it. Task 2.

---

### Task 1: The drift test and the allowlist

**Files:**
- Create: `tests/env-docs.test.sh`, `tests/env-allow.tsv`

**Interfaces:**
- Produces: in `tests/env-docs.test.sh`, `reads <root>` (prints each `CODEO_*` name read under `<root>`, sorted, unique), `documented <root> <name>` (exit 0 when the name is a whole word in a documentation file under `<root>`), `undocumented <root>` (prints each read name that is neither documented nor on `<root>/tests/env-allow.tsv`). Cases use `h_fail`/`h_finish` from `tests/fixtures/help-harness.sh`, like `tests/manpage.test.sh`.

- [ ] **Step 1: Write the test** with these cases, in the `cases=( … )` array style of `tests/manpage.test.sh`:
  - `case_every_variable_read_is_documented_or_allowlisted`: `undocumented "$repo"` prints nothing; otherwise one `FAIL` naming each variable and saying "document it, or add it to tests/env-allow.tsv with a reason".
  - `case_allowlist_rows_are_well_formed`: every non-comment row has exactly two tab-separated fields, a name matching `^CODEO_[A-Z0-9_]+$`, a non-empty reason; names sorted (`LC_ALL=C`) and unique.
  - `case_allowlist_has_no_stale_row`: each row's name is in `reads "$repo"` and not `documented`.
  - `case_an_undocumented_read_is_caught`: in a scratch root (from `h_setup`'s scratch dir) with `scripts/x.sh` containing `echo "${CODEO_ZZ_NEW:-}"` and `export CODEO_ZZ_SET_ONLY=1` and `# CODEO_ZZ_COMMENT`, an empty `docs/a.md` and an empty `tests/env-allow.tsv`: `undocumented` prints exactly `CODEO_ZZ_NEW`. With `docs/a.md` containing `CODEO_ZZ_NEW_X` it still prints `CODEO_ZZ_NEW`; with `CODEO_ZZ_NEW` it prints nothing.
- [ ] **Step 2: Run it to see it fail.**
  Run: `bash tests/env-docs.test.sh`
  Expected: exit 1; `FAIL case_every_variable_read_is_documented_or_allowlisted` lists 27 names (the 25 in the table below plus `CODEO_PLUGIN_URL` and `CODEO_SERVE_DIR`); `case_allowlist_rows_are_well_formed` and the stale case may also fail because the file is absent or empty.
- [ ] **Step 3: Implement `reads`, `documented`, `undocumented`** as above (`grep -rIhoE '\$\{?CODEO_[A-Z0-9_]+'` over the scanned paths with the exclusions in Global Constraints, then `grep -oE 'CODEO_[A-Z0-9_]+' | sort -u`; `grep -qw` for `documented`). Create `tests/env-allow.tsv` with a header comment saying what a row is and the three rules, and these 25 rows, sorted:

  | Name | Reason (the second field) |
  |---|---|
  | `CODEO_ASSUME_YES` | set by `codeo-init.sh --yes` for `lib/prompt.sh`; the flag is the interface |
  | `CODEO_CONTAINERENV` | test seam: path of the container marker `meta.sh` and `doctor.sh` look for (default `/run/.containerenv`) |
  | `CODEO_DOCKERENV` | test seam: path of the container marker `meta.sh` and `doctor.sh` look for (default `/.dockerenv`) |
  | `CODEO_EXTENSION_POINTS` | test seam: replaces the registry `overlay.sh` reads (`overlay.sh` says it exists for the tests only) |
  | `CODEO_INIT_FETCHED` | set by `codeo-init.sh` before it re-runs from the fetched clone, so a second fetch does not happen |
  | `CODEO_MEMINFO` | test seam: file `codeo-host.sh` reads the memory size from (default `/proc/meminfo`) |
  | `CODEO_MOUNTINFO` | test seam: file `lock.sh` and `devcontainer-start.sh` read mounts from (default `/proc/self/mountinfo`) |
  | `CODEO_NO_MAN_PAGE` | set by `codeo` on its own inner calls so they do not install the man page again |
  | `CODEO_OS_RELEASE` | test seam: file `codeo-host.sh` reads the OS name from (default `/etc/os-release`) |
  | `CODEO_PLUGIN_BASE` | test seam: stands in for `https://github.com` in `lib/codename.sh`; tests point it at local bare repositories |
  | `CODEO_PLUGIN_ROOT` | set by `lib/env.sh` for the scripts; not a setting |
  | `CODEO_PLUGINS_FILE` | test seam: replaces `~/.claude/plugins/installed_plugins.json` in `doctor.sh` |
  | `CODEO_PROC_VERSION` | test seam: file `codeo-serve.sh` reads to tell WSL2 from Linux (default `/proc/version`) |
  | `CODEO_PROJECT_ROOT` | set by `lib/env.sh` for the scripts; not a setting |
  | `CODEO_PROMPT_TTY` | test seam: stands in for a terminal in `lib/prompt.sh` |
  | `CODEO_RELEASE_RAW_BASE` | maintainer-only seam of `tools/release.sh` (not shipped to adopters); named in that script's own `--help` |
  | `CODEO_RELEASE_TEST_CMD` | maintainer-only seam of `tools/release.sh` (not shipped to adopters); named in that script's own `--help` |
  | `CODEO_SCHEMA` | constant set by `lib/env.sh`: the config schema this plugin understands |
  | `CODEO_SERVE_LOCK_SLEEP` | tuning for how long `codeo-serve.sh` waits for its lock (default 2 s); tests shorten it; not a user setting |
  | `CODEO_SERVE_LOCK_TRIES` | tuning for how many times `codeo-serve.sh` waits for its lock (default 30); tests shorten it; not a user setting |
  | `CODEO_SSH_DIR` | test seam: the `authorized_keys` directory for `codeo-serve.sh` (default `~/.ssh`); named in that script's own `--help` |
  | `CODEO_SSHD_KEY` | test seam: the host public key `codeo-serve.sh` reads (default `/etc/ssh/ssh_host_ed25519_key.pub`); named in that script's own `--help` |
  | `CODEO_TEST_BASH_VERSION` | test seam: replaces `BASH_VERSINFO` in `install.sh`, for the tests only |
  | `CODEO_TODAY` | test seam: replaces today's date in `inflight.sh` and `intake.sh` |
  | `CODEO_TRACK_TTY` | test seam: makes `codeo-track.sh confirm` read stdin instead of a terminal; named in that script's own `--help` |

- [ ] **Step 4: Run it again.**
  Run: `bash tests/env-docs.test.sh`
  Expected: exit 1; the only `FAIL` is `case_every_variable_read_is_documented_or_allowlisted`, naming exactly `CODEO_PLUGIN_URL` and `CODEO_SERVE_DIR`; the other three cases pass.
- [ ] **Step 5: Lint and commit.**
  Run: `shellcheck tests/env-docs.test.sh`  Expected: exit 0, no output.
  Commit `tests/env-docs.test.sh tests/env-allow.tsv` — `test: fail when a CODEO_* variable the code reads is undocumented (Refs #301)`.

**Proof of done:** `bash tests/env-docs.test.sh` fails with one line naming exactly `CODEO_PLUGIN_URL` and `CODEO_SERVE_DIR` and no other variable; `shellcheck tests/env-docs.test.sh` exits 0.

### Task 2: Serve variables in `codeo serve --help` and the man page

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (the `serve)` help, ENVIRONMENT block), `templates/containers/.devcontainer/codeo.1` (ENVIRONMENT section), `tests/codeo-help.test.sh:234`, `tests/manpage.test.sh`
- Regenerated, not hand-edited: `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`

**Interfaces:**
- Produces: `case_serve_variables_are_in_help_and_page` in `tests/manpage.test.sh`.

- [ ] **Step 1: Write the failing assertions.** In `tests/codeo-help.test.sh` change the `serve)` line of `case_every_variable_is_in_some_page` to `want="CODEO_HOME CODEO_RAW_URL CODEO_SERVE_HOME CODEO_SERVE_PORT"`. In `tests/manpage.test.sh` add `case_serve_variables_are_in_help_and_page` (and its entry in `cases=( … )`): for each of `CODEO_SERVE_HOME CODEO_SERVE_PORT`, `help_of serve` ENVIRONMENT (via `in_section`) has a line starting `  <name>`, and `section "$page" ENVIRONMENT` and `section "$tpl" ENVIRONMENT` contain it.
- [ ] **Step 2: Run them to see them fail.**
  Run: `bash tests/run.sh codeo-help; bash tests/run.sh manpage`
  Expected: `serve: ENVIRONMENT lists 'CODEO_HOME CODEO_RAW_URL', the command reads '…CODEO_SERVE_HOME CODEO_SERVE_PORT'`, and `CODEO_SERVE_HOME is not in ENVIRONMENT` (one per variable and file).
- [ ] **Step 3: Add the text** in the template `codeo`'s `serve)` ENVIRONMENT (two lines, aligned with the block's existing columns, after `CODEO_RAW_URL`): `CODEO_SERVE_HOME  where serve.conf and pool.conf live (default $CODEO_HOME, else ~/@CODENAME@)` and `CODEO_SERVE_PORT  the sshd port the home container connects to (default 22), read by serve install`. In the template `codeo.1` ENVIRONMENT add two `.TP` / `.B` entries in the same words, after `CODEO_RAW_URL`, with the codename as `@CODENAME@` where the neighbouring lines use it.
- [ ] **Step 4: Bring the generated files in step.**
  Run: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`
  Expected: exit 0; `git diff --stat` shows the template and live `codeo` and `codeo.1` and `templates/containers.manifest`, stamps one higher (`codeo` 42 → 43, `codeo.1` 18 → 19).
- [ ] **Step 5: Run the checks.**
  Run: `bash tests/run.sh codeo-help; bash tests/run.sh manpage; bash tests/run.sh man-embed; bash tests/run.sh template-manifest; bash tests/run.sh containers; bash scripts/containers.sh --check`
  Expected: each ends `all cases passed` (the last exits 0).
- [ ] **Step 6: Commit** the files in `git diff --name-only` — `docs: list CODEO_SERVE_HOME and CODEO_SERVE_PORT in codeo serve --help and codeo(1) (Refs #301)`.

**Proof of done:** `bash tests/run.sh codeo-help; bash tests/run.sh manpage; bash scripts/containers.sh --check` — both suites end `all cases passed`, the check exits 0.

### Task 3: Document `CODEO_SERVE_DIR` and `CODEO_PLUGIN_URL`

**Files:**
- Modify: `docs/setting-up.md` (the paragraph beginning "Three environment variables change the defaults", line 106; the paragraph after the `curl … codeo-init.sh` command, line 129), `.devcontainer/README.md` (section *Starting an issue's container from the home container*, line 339)

- [ ] **Step 1: The test is already red** (Task 1, Step 4).
- [ ] **Step 2: `CODEO_SERVE_DIR`.** In `docs/setting-up.md` change "Three environment variables" to "Four" and add: `CODEO_SERVE_DIR` is, in the home container, the directory holding `client.conf` (or `pool.conf`), `id_ed25519` and `known_hosts` (`~/.config/codeo-serve`). In `.devcontainer/README.md`'s section add one sentence with the same facts after the sentence that first names `client.conf` or `home-launch.sh`, linking nowhere new.
- [ ] **Step 3: `CODEO_PLUGIN_URL`.** In `docs/setting-up.md`, after the sentence "The command fetches the newest release …", add: `CODEO_PLUGIN_URL` is the git URL the release is looked up and cloned from (default `https://github.com/kbajpai/codeo.git`, or the repository `CODEO_PLUGIN_REPO` names); set it to use a mirror or a fork. Keep the paragraph's existing wording otherwise.
- [ ] **Step 4: Run the drift test and the page tests.**
  Run: `bash tests/run.sh env-docs; bash tests/run.sh links; bash tests/run.sh readme`
  Expected: each ends `all cases passed`.
- [ ] **Step 5: Commit** `docs/setting-up.md .devcontainer/README.md` — `docs: document CODEO_SERVE_DIR and CODEO_PLUGIN_URL (Refs #301)`.

**Proof of done:** `bash tests/run.sh env-docs` ends `all cases passed`; `grep -c CODEO_SERVE_DIR docs/setting-up.md .devcontainer/README.md` prints a count of at least 1 for each file.

### Task 4: Changelog, the mutation check, the whole suite

**Files:**
- Create: `changelog.d/301.md`

- [ ] **Step 1: Write the fragment** `changelog.d/301.md`: header line `Safe to bump mid-workflow: yes`, a blank line, then one bullet saying `codeo serve --help` and `codeo(1)` now list `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT`, `CODEO_SERVE_DIR` and `CODEO_PLUGIN_URL` are documented, and `tests/env-docs.test.sh` fails on a variable the code reads that is in neither the docs nor `tests/env-allow.tsv` (#301).
- [ ] **Step 2: Mutation check (temporary, never committed).** Append `: "${CODEO_ZZ_TEMP_UNDOCUMENTED:-}"` to `scripts/usage.sh`, run `bash tests/env-docs.test.sh`, then `git checkout scripts/usage.sh`.
  Expected: with the line, exit 1 and a `FAIL` naming `CODEO_ZZ_TEMP_UNDOCUMENTED`; after the checkout, `git status --short scripts/usage.sh` prints nothing and the test passes.
- [ ] **Step 3: Run the whole suite.**
  Run: `bash tests/run.sh`
  Expected: exit 0, every test file passing, including `changelog`, `pipefail-safe`, `skills-doc`, `links`, `readme`, `codeo-help`, `manpage`.
- [ ] **Step 4: Commit** `changelog.d/301.md` — `docs: changelog fragment for #301`.

**Proof of done:** `bash tests/run.sh` exits 0.


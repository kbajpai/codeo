# `codeo update` from release tags, verified, apt-style, with `--check` (#262, folding in #260) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo update` downloads the highest `vX.Y.Z` release (or `--version`), verifies every file against the release's `SHA256SUMS`, installs all or nothing, and prints apt-style progress; `codeo update --check` (alias `--dry-run`) prints what would change, writes nothing, and exits 100 when an update is available.

**Architecture:** One command, `cmd_update` in `templates/containers/.devcontainer/codeo`, split into small `upd_*` functions: parse arguments, resolve the tag and base URL, fetch and verify into a staging directory, compare with the installed copies, then either report (`--check`) or swap with rollback. `--check` runs the same fetch, verify and compare steps and stops before the swap, so it can never disagree with what `update` would do. `.devcontainer/codeo` is the rendered copy, so every template edit ends with `containers.sh --stamp` and `--force`.

**Tech Stack:** bash 4.3+ (the host command's floor), `curl`, `git ls-remote` (as `install.sh` resolves tags), `sha256sum` or `shasum -a 256`, `cmp`, `jq` (optional, for the plugin-skew line); tests in `tests/codeo-command.test.sh` with its existing `update_setup` stubs.

**Spec:** `.codeo/262/init.md` (`## Outcome`: the three acceptance criteria), `.codeo/262/plan.md` Q1-Q4 (the answers are this plan's decisions), and issue #260's body, which Q1 folded in (its Key Requirements and Acceptance Criteria are in *Requirements carried from #260* below, verbatim in substance). `tools/release.sh` publishes the `SHA256SUMS` this verifies (#265).

```mermaid
flowchart TD
  A[parse args: --version, -q, --color, --check] --> B{CODEO_RAW_URL set?}
  B -- yes --> D[base = CODEO_RAW_URL]
  B -- no --> C[git ls-remote: highest vX.Y.Z, or --version] --> D2[base = raw URL at the tag]
  D --> E
  D2 --> E[stage: fetch SHA256SUMS, then the six files]
  E --> F{sums present?}
  F -- yes --> G[verify each file: mismatch = exit 1, nothing changed]
  F -- no --> H[one note, carry on]
  G --> I[compare each file with the installed copy: Get or Hit]
  H --> I
  I --> J{--check?}
  J -- yes --> K[Would get lines, summary, exit 100 if any differ else 0]
  J -- no --> L{any differ?}
  L -- no --> M[codeo is already the newest version, exit 0]
  L -- yes --> N[swap with rollback, codeo last] --> O[Fetched summary, codeo vA → vB, skew line]
```

## Global Constraints

- **Decisions from the dossier.** Q1 C (#260 folded in; #260 is closed with a comment saying so); Q2 A (exit 100 means an update is available; a failed check stays 1); Q3 A (any file that would change counts, whatever the versions say; no `cmp` is an error); Q4 (`--dry-run` and `--check` are exact synonyms; the listing is as sketched, with #260's `Get`/`Hit` lines and `Would get` in place of `Get` under `--check`).
- **Requirements carried from #260.** Resolve the highest `vX.Y.Z` tag as `install.sh` does and download from that tag, never `main`; `--version <tag>` picks a release; `-q`/`--quiet` prints only errors; apt-style `Get:N <file> [size]` and `Hit:N <file>`, a `Fetched N files (size) in Ns` summary, then `codeo vA → vB`; already current prints `codeo is already the newest version (vX.Y.Z).` and exits 0; every download is verified against the release's `SHA256SUMS` and a mismatch is refused, an older release without one prints a clear note and carries on; all files are staged and swapped so a failure changes nothing; one closing line when the installed plugin version or the project's `plugin.ref` differs from the host version; colour only on a TTY, `NO_COLOR` honoured, `--color=auto|always|never`; `CODEO_RAW_URL` still overrides the source; exit codes 0, 1, 2 (plus 100 from Q2), results on stdout, errors on stderr; a man-page problem stays one stderr note and never fails the update; README, `docs/updating.md` and the man page match. Out of scope, as #260 had it: shell completions (#263), the man-page bootstrap fix (#264), `SHA256SUMS` publishing (#265, landed), replacing `install.sh`.
- **My calls where #260 is silent (check them at the gate).** (1) With `CODEO_RAW_URL` set the URL is the whole base, no tag lookup happens, and `--version` with it is a usage error (exit 2): the variable already names the source, so `--version` has nothing to pick. (2) `Hit` and `Get` both download; a `Hit` file is not written again, and `Fetched N files` counts the `Get` files only. (3) When every file is a `Hit` the output is the already-newest line alone; when the version is equal but some file differs, the summary line is `codeo vX.Y.Z (files refreshed)`. (4) `-q` also silences notes (the man-page note, the no-`SHA256SUMS` note, the skew line): "prints nothing on success". (5) A host ahead of the highest release (it was installed from `main`) is moved back to that release, as `--version` would; the summary shows `codeo v1.0.15 → v1.0.14`. (6) A `SHA256SUMS` that exists but does not list a file the update fetches, the man page included, is a refusal, like a mismatch: a sums file that leaves a file out is a fault, not a note. (7) The progress is plain lines even on a terminal; overwriting in place is optional in #260 and is left out. (8) `ensure_home`'s first-use downloads of a missing script keep using `raw_base`'s `main` URL; only `update` follows tags. That skew is filed as a follow-up (see the dossier's Notes), not widened here.
- **Exit codes.** 0 current (or updated), 1 any failure (download, verify, install, no `git`, no `cmp`, no hash tool when `SHA256SUMS` exists, unknown tag), 2 usage error before anything is fetched, 100 `--check` found an update available, 130 and 143 signals as now. Results on stdout, errors and notes' `codeo: note:` lines on stderr.
- **Writes nothing.** `--check` creates its staging directory under `${TMPDIR:-/tmp}`, never under `CODEO_HOME`, never creates `CODEO_HOME`, never touches `~/.local/share/man`, and removes the staging directory on every exit. A test snapshots every installed file and both directories.
- **Template and rendered copy.** Edit only `templates/containers/.devcontainer/codeo` and `.../codeo.1`; `bash scripts/containers.sh --stamp` then `bash scripts/containers.sh --force` brings `templates/containers.manifest` and the rendered `.devcontainer/codeo` and `.devcontainer/codeo.1` in line (#259). `tests/containers.test.sh` (`codeos_own_files_match_their_templates`) and `tests/template-manifest.test.sh` fail until it is done. `CODEO_VERSION` is not changed: the release script does that.
- **The release's covered list does not change.** `tools/release.sh`'s `COVERED` array already equals the six files `update` downloads (plus `install.sh`); `tests/release.test.sh` keeps them equal, and this plan adds no download.
- **Documentation.** The change moves `.devcontainer/README.md` (the `codeo update` paragraph, the command table row, the exit-code row and the "public repository" paragraph), `docs/updating.md` (*Updating the codeo host command*), `docs/setting-up.md` and `docs/container-templates.md` (one sentence each on `CODEO_RAW_URL`), the man page and the command's own help. The root `README.md` row for `docs/updating.md` stays accurate and is not edited. The sentence "An installed `codeo` that predates the man page does not fetch it, so run `codeo update` a second time" stays as it is: #264 owns its removal. A changelog fragment, `changelog.d/262.md`, is written (never `CHANGELOG.md`).
- **Round 3 (Q9 A).** Tasks 1-6 describe `codeo update` as codeo's own repository runs it. In an adopted project, where the command is rendered with another project's codename and repository, it downloads from `@BASE_BRANCH@` and never looks up a tag; Task 7 carries that, and the completion changes QC found beside it. My calls there, for the engineer to check: (1) which mode a project is in is read from the rendered `@CODENAME@` (`codeo` means codeo's own repository), because `tests/agnostic.test.sh` forbids a literal owner or repository name and the placeholders are all the template has; a project that adopts codeo and names its codename `codeo` would be read as codeo's own; (2) in branch mode no "no SHA256SUMS" note is printed, since no release exists to publish one; (3) completions are written only when missing or different, so a current host prints nothing about them.
- **Ordering and lease.** No `skills/**` file and no `tests/*-skill.test.sh` is touched, so no `exclusive` resource and no lease. No shared environment, no invariants document, no `wiki` module. Every task is proved in this checkout by the suite: no `Needs lease:` and no `Runs on:` task.
- **Proof of done.** The `shell` suite has no `filter`, so a task's proof is the suite's command narrowed to the test files whose name contains the pattern: `bash tests/run.sh <pattern>` must end `all cases passed`. Task 6 runs the whole suite, `bash tests/run.sh`.
- **Cases to replace.** `tests/codeo-command.test.sh` holds about 25 `t_update_*` cases written for `downloading`/`downloaded`/`installing`/`installed` output, a `main` download and the four part-way messages. Each task rewrites or deletes the cases its change makes false, in the same task, and registers new cases in the `cases=(...)` array near the end of the file.

## Review Focus

- A `CODEO_RAW_URL` with a trailing slash, or one that serves a `SHA256SUMS` whose lines use `hash *path` (binary marker) or CRLF endings: the file must still verify. Pinned in Task 2.
- A host with no `git`, no `cmp`, or neither `sha256sum` nor `shasum` (macOS has only `shasum`): one clear `codeo:` line, exit 1, nothing changed; with no `SHA256SUMS` the missing hash tool is not needed. Pinned in Tasks 1, 2 and 4.
- `HOME` unset, or the man directory unwritable, under `--check` and under `update`: the man page is a note, never a failure, and `--check` does not count it. Pinned in Tasks 3 and 4.
- `--check` when `CODEO_HOME` does not exist yet: every file is `Would get`, exit 100, and the directory is still not created. Pinned in Task 4.
- Stdout closed or a broken pipe while printing (`codeo update | head -1`): output helpers end in `|| true` as the existing code does, and the update still finishes. Pinned in Task 3.

---

### Task 1: Arguments, release resolution and the download base

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`cmd_update`, a new `upd_parse_args`, `upd_resolve`; the `update` entry in `help_text`)
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Produces: `upd_parse_args "$@"` sets `upd_version` (empty or `vX.Y.Z`), `upd_quiet` (`""` or `1`), `upd_color` (`auto|always|never`), `upd_check` (`""` or `1`); any other argument calls `short_usage`. `upd_resolve` sets `upd_tag` (`vX.Y.Z`, or empty with `CODEO_RAW_URL`) and `upd_base` (no trailing slash); it dies with exit 1 on failure.
- Consumes: `raw_base`'s repository slug (`@REPO_SLUG@`), `CODEO_REPO_URL` (default `https://github.com/@REPO_SLUG@.git`), `short_usage`, `die`.

- [ ] **Step 1: Write the failing tests** in `tests/codeo-command.test.sh`, with a local bare repository carrying tags `v1.0.12`, `v1.0.13`, `v1.0.14`, `v1.0.14-rc1` and `v2` as `CODEO_REPO_URL`, and the `curl` stub from `update_setup` extended to log the URL it is asked for:
  - `t_update_downloads_the_highest_release_tag`: `cm_run update`; every logged `curl` URL contains `/v1.0.14/` and none contains `/main/`; the `-rc1` and `v2` tags are ignored.
  - `t_update_version_flag_picks_a_release`: `update --version v1.0.13` and `update --version 1.0.13` both fetch from `/v1.0.13/`.
  - `t_update_unknown_release_refused`: `update --version v9.9.9` exits 1, one `codeo:` line naming `v9.9.9`, nothing installed changed.
  - `t_update_unreadable_releases_refused`: `CODEO_REPO_URL` pointing at a missing path exits 1 with `cannot read the releases`; with `git` absent from `PATH` the line says git is needed.
  - `t_update_raw_url_is_the_whole_base`: `CODEO_RAW_URL=https://example.test/x/` (trailing slash) fetches `https://example.test/x/.devcontainer/codeo` and runs no `git`; adding `--version v1.0.13` exits 2.
  - `t_update_usage_errors`: `update now`, `update --color=pink`, `update --version`, `update --version vx` each exit 2 with the usage line and change nothing; `update --dry-run --check` is accepted.
- [ ] **Step 2: Run to verify they fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL in the six new cases (`update` takes no argument and fetches `main`).
- [ ] **Step 3: Implement** `upd_parse_args` and `upd_resolve` in the template. Tag resolution copies `install.sh`'s `resolve_release` (`git ls-remote --tags --refs`, `sed` keeping only exactly `vX.Y.Z`, `sort -V`, last); the default base is `https://raw.githubusercontent.com/@REPO_SLUG@/<tag>`. Update the `SYNOPSIS`, `OPTIONS`, `ENVIRONMENT` and `EXIT STATUS` of the `update` help entry (`codeo update [--version <tag>] [-q|--quiet] [--color=auto|always|never] [--dry-run|--check]`; exit 100).
- [ ] **Step 4: Re-render and prove.** Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command`. Expected: ends `all cases passed`, apart from the old `main`-based update cases, which this step deletes or rewrites to the tag base.
- [ ] **Step 5: Commit** the template, the rendered copy, the manifest and the test: `feat: codeo update resolves the highest release tag and takes --version (#262)`.

**Proof of done:** `bash tests/run.sh codeo-command` ends `all cases passed`; `bash tests/run.sh containers` and `bash tests/run.sh template-manifest` too.

### Task 2: Verified, staged downloads and a swap that rolls back

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`cmd_update`, new `upd_fetch`, `upd_hash`, `upd_sums_load`, `upd_verify`, `upd_swap`)
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Produces: `upd_fetch <repo-path> <dest>` (returns non-zero, no output, on a failed download); `upd_hash <file>` prints a sha256 using `sha256sum` or else `shasum -a 256`, returns 1 with neither; `upd_sums_load` reads `$upd_tmp/SHA256SUMS` into `upd_sums` (an associative array path → hash, accepting `hash  path`, `hash *path` and CRLF) and sets `upd_have_sums` (`""` or `1`); `upd_verify <repo-path> <file>` dies (exit 1, `codeo: <path> does not match SHA256SUMS; nothing changed`) on a mismatch or when sums exist and omit the path; `upd_swap` moves the changed files into place (scripts, then the man page, `codeo` last through a temporary file beside the running copy), backing the old ones up under `$upd_tmp/old` first.
- Consumes: Task 1's `upd_base`, `upd_tmp`.

- [ ] **Step 1: Write the failing tests:**
  - `t_update_verifies_every_download`: a `SHA256SUMS` stub body listing correct hashes of the six served bodies; `update` succeeds and the `curl` log shows `SHA256SUMS` fetched first.
  - `t_update_checksum_mismatch_changes_nothing`: one served body differs from its listed hash (try each of the six, the man page included): exit 1, one `codeo:` line naming the path and `SHA256SUMS`, `update_snapshot` unchanged, no `.update.*` left, no man page installed.
  - `t_update_sums_missing_a_file_refused`: a `SHA256SUMS` that omits `.devcontainer/codeo.1` is a refusal as above.
  - `t_update_no_sums_is_one_note`: `SHA256SUMS` fails with 22 (404): exit 0, exactly one `codeo: note: this release publishes no SHA256SUMS; the downloads were not verified` on stderr, files installed.
  - `t_update_sums_formats`: binary-marker and CRLF sums verify.
  - `t_update_shasum_fallback`: with `sha256sum` hidden from `PATH` and a `shasum` stub, verification still works; with neither and sums present, exit 1 naming the missing tool; with neither and no sums, exit 0.
  - `t_update_failure_at_any_mv_changes_nothing`: with the `mv_fail_at` stub failing the 1st, 2nd, … last `mv`, exit 1, one `codeo:` line, `update_snapshot` unchanged (the rollback restored every file), no leftovers. Replaces the four `t_update_partial_*` cases, whose messages no longer exist; one new case, `t_update_rollback_failure_names_files`, makes the restore itself fail and expects the `update failed part-way: <new files> are new, <old files> are still old; run codeo update again to finish` line.
- [ ] **Step 2: Run to verify they fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL (nothing fetches or verifies `SHA256SUMS`; the part-way messages differ).
- [ ] **Step 3: Implement** the five functions. The staging directory stays `mktemp -d "$dir/.update.XXXXXX"` (same filesystem, so `mv` is a rename). `upd_swap` restores already-moved files from `$upd_tmp/old` when a later `mv` fails, and only if a restore fails prints the one part-way line; the four old messages are deleted. The man page keeps its rule (a download or install problem is the note, not a failure) but a checksum problem on it is a refusal.
- [ ] **Step 4: Re-render and prove.** `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command`. Expected: ends `all cases passed`.
- [ ] **Step 5: Commit:** `feat: codeo update verifies SHA256SUMS and installs all or nothing (#262)`.

**Proof of done:** `bash tests/run.sh codeo-command` ends `all cases passed`.

### Task 3: apt-style output, quiet, colour, already-newest and the skew line

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (new `upd_say`, `upd_note`, `upd_size`, `upd_paint`, `upd_plugin_line`; `cmd_update`'s reporting)
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Produces: `upd_say <text>` prints on stdout unless `upd_quiet`, ending in `|| true`; `upd_note <text>` prints `codeo: note: <text>` on stderr unless `upd_quiet`; `upd_size <bytes>` prints `N B` below 1000 and `N.N kB` or `N.N MB` above (decimal, one place); `upd_paint <get|hit|bold> <text>` wraps in colour when `upd_color` is `always`, or `auto` with stdout a TTY and `NO_COLOR` empty or unset; `upd_plugin_line <new-version>` prints nothing, or one `codeo: ...` line when the installed plugin version (from `codeo-root.sh` in `$PWD`'s project) or `plugin.ref` (from `.codeo/config.json` there) differs from `v<new-version>`, silently nothing when either source or `jq` is missing.
- Consumes: Tasks 1 and 2.

- [ ] **Step 1: Write the failing tests:**
  - `t_update_prints_get_and_hit_lines`: of the six files two are identical to the installed ones: stdout is, in order, `Get:1 codeo-container.sh [<size>]` and so on in the order codeo-container.sh, codeo-sandbox.sh, codeo-host.sh, codeo-track.sh, codeo, codeo.1 (numbered 1-6), `Hit:N <file>` for the two identical, then `Fetched 4 files (<size>) in <n>s`, then `codeo v1.0.13 → v1.0.14`. Sizes match `upd_size` of the stub bodies.
  - `t_update_already_newest`: every file identical and the version equal: stdout is exactly `codeo is already the newest version (v1.0.14).`, exit 0, no file written (mtimes unchanged).
  - `t_update_same_version_files_differ`: summary is `codeo v1.0.14 (files refreshed)`.
  - `t_update_quiet`: `-q` and `--quiet` print nothing on stdout and stderr on success, including with the man-page note and the no-sums case; a checksum failure under `-q` still prints its `codeo:` line on stderr and exits 1.
  - `t_update_colour`: piped, no escape bytes; `--color=always` colours `Get:`/`Hit:` (`\033[32m`/`\033[34m`); `--color=always` with `NO_COLOR=1` still colours (the flag is explicit); `--color=auto` with `NO_COLOR=1` and a pseudo-terminal does not; `--color=never` never does. A TTY is made with `script -qc` where the suite already uses it, else the case is marked skipped with a printed reason.
  - `t_update_skew_line`: a scratch project with `.codeo/config.json` `plugin.ref` `v1.0.13` and a stub `codeo-root.sh` whose plugin says `1.0.13`, run from it: the last stdout line names both and `docs/updating.md`; with both equal to the new version, no line; run from a directory with no project, no line; with `jq` hidden, no line and no error.
  - `t_update_finishes_with_stdout_closed`: the existing case, kept, still passes with the new output.
- [ ] **Step 2: Run to verify they fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL in the new cases.
- [ ] **Step 3: Implement** the helpers and rewrite `cmd_update`'s reporting to use them; remove the `downloading`/`downloaded`/`installing`/`installed`/`updated ...` lines and the `version:` lines, and delete the `t_update_*` cases that assert them (`t_update_prints_versions_and_each_file`, `t_update_same_version_*`, `t_update_replaces_three`'s output assertions, which keep their file and mode assertions). The skew line reads: `codeo: this host command is v<new>, the installed plugin is v<p> and plugin.ref is v<r>; see docs/updating.md` (the clauses for an absent source are left out).
- [ ] **Step 4: Re-render and prove.** `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command`. Expected: ends `all cases passed`.
- [ ] **Step 5: Commit:** `feat: codeo update prints apt-style progress, -q and colour (#262)`.

**Proof of done:** `bash tests/run.sh codeo-command` ends `all cases passed`.

### Task 4: `--check` / `--dry-run`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`cmd_update`: a check branch before the swap)
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Consumes: Tasks 1-3. Produces: the check branch; `UPD_AVAILABLE=100` as a readonly constant beside `CODEO_VERSION`.

- [ ] **Step 1: Write the failing tests** (each runs once with `--check` and once with `--dry-run` where it says "both"):
  - `t_check_exits_0_when_current` (both): every file identical, version equal: stdout is `codeo is already the newest version (v1.0.14).`, exit 0.
  - `t_check_lists_files_and_exits_100_when_behind` (both): three files differ and the man page is not installed: stdout is `Would get:N <file> [<size>]` for each differing file in the numbered order, `Hit:N <file>` for the identical ones, `Would fetch 4 files (<size>)`, `codeo v1.0.13 → v1.0.14`, then `4 files would change; run codeo update`; exit 100.
  - `t_check_changes_nothing` (both, every difference case): before and after, `cksum` of every installed file and `find` of `CODEO_HOME`, `inst/` and the man directory are identical, including mtimes; the `curl` log has no write outside the staging directory, which is under `$TMPDIR`, not `CODEO_HOME`; no `mv` call is logged; the staging directory is gone afterwards.
  - `t_check_same_version_differing_files_is_behind`: version equal, one file differs: exit 100 and the file is listed (Q3 A).
  - `t_check_without_codeo_home`: `CODEO_HOME` names a missing directory: all six `Would get`, exit 100, directory not created.
  - `t_check_failures_are_1_not_100`: a failed download, a checksum mismatch, an unknown `--version`, no `cmp` on `PATH`: exit 1 each, `codeo:` line on stderr, nothing listed as an update.
  - `t_check_man_page_problem_is_a_note`: the man page fails to download: it is not listed, one note, and with every script identical the exit is 0.
  - `t_check_quiet_is_exit_code_only`: `--check -q` prints nothing, exits 100 or 0 as above.
- [ ] **Step 2: Run to verify they fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL (`--check` is parsed but runs a real update).
- [ ] **Step 3: Implement** the branch: after the compare step, when `upd_check`, print the `Would` lines and summary instead of `Get`/`Fetched`, run `upd_plugin_line`, remove the staging directory, `exit 100` or `0`. In check mode the staging directory is `mktemp -d "${TMPDIR:-/tmp}/codeo-check.XXXXXX"` and nothing calls `mkdir -p "$dir"`.
- [ ] **Step 4: Re-render and prove.** `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command`. Expected: ends `all cases passed`.
- [ ] **Step 5: Commit:** `feat: codeo update --check lists what would change and exits 100 (#262)`.

**Proof of done:** `bash tests/run.sh codeo-command` ends `all cases passed`.

### Task 5: Documentation, the man page and the changelog fragment

**Files:**
- Modify: `templates/containers/.devcontainer/codeo.1` (the `codeo update` entry and the exit status), `.devcontainer/README.md` (the `codeo update` paragraph; the table row `codeo update`, `codeo help ...`; the exit-code table; the "repository must be public" paragraph's `CODEO_RAW_URL` sentence), `docs/updating.md` (*Updating the codeo host command*), `docs/setting-up.md` and `docs/container-templates.md` (the `CODEO_RAW_URL` sentence: it names the base the files and `SHA256SUMS` are fetched from, a missing `SHA256SUMS` being one note)
- Create: `changelog.d/262.md`

- [ ] **Step 1: Write the failing check.** Run `bash tests/run.sh manpage` and `bash tests/run.sh codeo-help` after Task 4: they fail until the man page and the help agree, which proves the man page task is not forgotten. Add to `tests/manpage.test.sh` (or the file's closest existing case) an assertion that the man page's `update` entry names `--check`, `--dry-run`, `--version`, `--quiet`, `--color` and exit status `100`.
- [ ] **Step 2: Write the documentation.**
  - `docs/updating.md`, *Updating the codeo host command*: rewrite to what `update` now does: the release tag chosen, `--version`, the `Get`/`Hit` transcript (one real example, as the page's other pages do, for the behind case and the already-newest case), `--check` with its transcript and exit 100, `-q`, colour and `NO_COLOR`, the `SHA256SUMS` check and the one-note case for an older release, the all-or-nothing install, the skew line, and a Mermaid flowchart of fetch, verify, compare, check or swap. It says why `update` and `install.sh` can disagree about the plugin and points to *Moving a project's pin*.
  - `.devcontainer/README.md` and the man page say the same in their own register; the `downloading`/`installing` transcript and the part-way messages are deleted from both.
  - `changelog.d/262.md`: header `Config schema: unchanged`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then bullets for the release-tag source, `SHA256SUMS` verification, apt-style output and `-q`/`--color`, `--check`/`--dry-run` (exit 100) and the removal of the part-way messages (#262, #260).
- [ ] **Step 3: Re-render, then prove.** `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`, then `bash tests/run.sh manpage`, `bash tests/run.sh readme`, `bash tests/run.sh links`, `bash tests/run.sh codeo-help`. Expected: each ends `all cases passed`.
- [ ] **Step 4: Commit:** `docs: codeo update's release tags, SHA256SUMS, apt-style output and --check (#262)`.

**Proof of done:** `bash tests/run.sh manpage`, `bash tests/run.sh readme`, `bash tests/run.sh links` and `bash tests/run.sh containers` each end `all cases passed`.

### Task 6: Whole-suite check and the drift guards

**Files:** none new.

- [ ] **Step 1:** Run `bash scripts/containers.sh --check` (exit 0: the rendered copies match the templates) and `bash tools/changelog.sh cat | grep -c 'codeo update'` (at least 1).
- [ ] **Step 2:** Run `bash tests/run.sh`. Expected: ends `all cases passed`; `tests/release.test.sh` (covered list equals the download list) and `tests/agnostic.test.sh` (no owner or repository name outside the placeholders) are among the files that run.
- [ ] **Step 3:** Fix anything red in the task that caused it, never by editing a guard test.

**Proof of done:** `bash tests/run.sh` ends `all cases passed`.

### Task 7: Round 3 — what an adopted project's update follows, completions on a current host, the README row

Added after `qc.md` round 2 (F10-F13). Q9 answered A: only codeo's own repository follows release tags; an adopted project downloads from its base branch as before this plan.

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`upd_resolve`, `upd_parse_args`' `--version` handling, the "no SHA256SUMS" note, `upd_completions` and its call sites), `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md` (the `codeo update` paragraph and the command table row), `docs/updating.md`, `docs/container-templates.md` (the two `@BASE_BRANCH@` rows read true again for adopters), `changelog.d/262.md`
- Test: `tests/codeo-command.test.sh`

**Interfaces:**
- Produces: `upd_mode` — `releases` when the rendered `@CODENAME@` is `codeo` (codeo's own repository), else `branch`. In `branch` mode `upd_resolve` sets `upd_tag=""` and `upd_base=https://raw.githubusercontent.com/@REPO_SLUG@/@BASE_BRANCH@` (`CODEO_RAW_URL` still replaces it whole), runs no `git`, and `update --version <tag>` is a usage error, exit 2, `codeo: this project does not publish codeo releases; --version is for codeo's own command`. Every other part of the update is unchanged and shared between modes: staged downloads, the swap and its rollback, `Get`/`Hit`, `-q`, `--color`, `--check`.
- Consumes: Tasks 1-4's `upd_resolve`, `upd_fetch`, `upd_completions`, `upd_comp_note`.

- [ ] **Step 1: Write the failing tests** in `tests/codeo-command.test.sh`. An adopted project is the served `codeo` with `@CODENAME@` and `@REPO_SLUG@` rendered for another project: build it from the rendered `.devcontainer/codeo` with `sed` (`~/codeo` stays as the home directory the rendered command uses; the tests already point `CODEO_HOME` away from it).
  - `t_update_adopted_project_follows_its_base_branch`: the adopted command with a `CODEO_REPO_URL` that has no tag at all runs no `git ls-remote`, every logged `curl` URL starts `https://raw.githubusercontent.com/<slug>/<base>/`, and the update finishes as in `t_update_downloads_the_highest_release_tag` (exit 0, the files installed).
  - `t_update_adopted_project_ignores_its_own_tags`: the same, with `v3.2.0` and `v3.3.0` tags present in `CODEO_REPO_URL`: no `curl` URL contains `/v3.`.
  - `t_update_adopted_project_version_flag_refused`: `update --version v1.0.13` exits 2 with the line above and changes nothing.
  - `t_update_adopted_project_without_sums_is_silent`: no `SHA256SUMS` published: no `no SHA256SUMS` note on stderr, exit 0; and a `SHA256SUMS` that is served and wrong for one file is still refused (exit 1, nothing changed).
  - `t_check_adopted_project`: `--check` in branch mode exits 100 when a file differs, 0 when identical, and writes nothing.
  - `t_update_current_host_installs_missing_completions`: every script `Hit`, a bash completion file deleted: `update` prints `codeo is already the newest version`, then `installing bash completion` and `installed bash completion`, and the file is back; run again, it prints only the one line (nothing is rewritten when the completion is already identical). `--check` in the same state writes nothing and exits 0.
  - `t_update_rewrites_a_stale_completion`: a differing completion file is replaced and named; an identical one is left alone and not named.
  - Update `t_update_*` cases that assert a completion line on every update so they expect it only when the file is missing or differs.
- [ ] **Step 2: Run to verify they fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL in the new cases.
- [ ] **Step 3: Implement `upd_mode` and the branch-mode `upd_resolve`** as in Interfaces; in branch mode the "this release publishes no SHA256SUMS" note is not printed (there is no release), and a `SHA256SUMS` that is present is enforced exactly as in `releases` mode. Make `upd_completions` write a completion only when its file is missing or differs (`cmp -s`), and call it on the already-newest path of a real update as well, after the "already the newest version" line and before the plugin line; `--check` never calls it.
- [ ] **Step 4: Documentation.** `docs/updating.md`, `.devcontainer/README.md`, the man page and the help say which mode a project is in (codeo's own repository: release tags and `--version`; an adopted project: its base branch, where `--version` is refused) in place of "the codeo repository" where they now say it for everyone; the output description lists the completion lines (`installing`/`installed <shell> completion`, printed only when a file is written) and says they come after the version line, before the plugin line; the README command table row for `codeo update` carries `codeo completion bash|zsh` again; the `docs/updating.md` sentence that a missing completion is restored by running `codeo update` again returns; `changelog.d/262.md` no longer says the `installing`/`installed` messages are gone (they remain for completions only).
- [ ] **Step 5: Re-render and prove.** `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`, then `bash tests/run.sh codeo-command`, `bash tests/run.sh manpage`, `bash tests/run.sh codeo-help`, `bash tests/run.sh agnostic`, `bash tests/run.sh readme`, `bash tests/run.sh links`.
- [ ] **Step 6: Commit:** `fix: an adopted project's codeo update follows its base branch; completions on a current host (#262)`.

**Proof of done:** `bash tests/run.sh codeo-command`, `bash tests/run.sh agnostic` and `bash tests/run.sh manpage` each end `all cases passed`, then `bash tests/run.sh` ends `all cases passed`.

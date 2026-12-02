# Release script (#265) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One script, `tools/release.sh`, that prepares a release's pull request (versions, `plugin.ref`, changelog, re-rendered container files, `SHA256SUMS`) and, after the merge, publishes it (tag, GitHub Release, `SHA256SUMS` as an asset), refusing whenever the version and `plugin.ref` disagree.

**Architecture:** Two subcommands (Q1 A). `prepare` edits the working tree of a `release/vX.Y.Z` branch and commits nothing; its output is the ordinary release PR, which carries the `plugin.ref` bump too, so a release is one PR then a tag. `publish` runs after the merge: it proves the commit it will tag (versions agree, `SHA256SUMS` verifies, the suite passes, all in a clean clone), then tags, creates the Release and checks the published files against the published sums. It never edits a file in the repository.

**Tech Stack:** bash, `git`, `gh`, `jq`, `sha256sum`, `curl`, `bash tools/changelog.sh`, `bash scripts/containers.sh`, `lib/version.sh` (`codeo_version_cmp`).

**Spec:** `.codeo/265/init.md` (`## Outcome`: the three acceptance criteria); `.codeo/265/plan.md` Q1-Q5 (the answers below are its decisions); `docs/release-checklist.md` steps 6-8 (what the script replaces); `docs/plans/2026-11-30-release-v1-0-14.md` (the last release by hand).

```mermaid
flowchart LR
  subgraph prepare["prepare vX.Y.Z (on release/vX.Y.Z, cut from origin/main)"]
    P1[preflight: versions agree, clean tree, version higher] --> P2[move versions + plugin.ref]
    P2 --> P3[changelog assemble] --> P4[containers --force, then --check] --> P5[write SHA256SUMS]
  end
  subgraph publish["publish vX.Y.Z (engineer, after the merge)"]
    U1[clean clone of the commit: versions, sha256sum -c, suite] --> U2[tag + push]
    U2 --> U3[gh release create, SHA256SUMS attached] --> U4[check the published files against the sums]
  end
  prepare --> PR[engineer reviews and merges the release PR] --> publish
```

## Global Constraints

- **Decisions from the dossier.** Q1 A (`prepare` and `publish`, `publish --dry-run`); Q2 A (`SHA256SUMS` at the repository root, committed by the release PR, attached to the Release; covers the six files `codeo update` downloads plus `install.sh`); Q3 A (script the mechanical moves only; the example versions in `README.md`, `docs/updating.md` and `tests/install.test.sh` stop following releases because the checklist no longer moves them; Q7 re-scope: this plan edits neither page, only `tests/install.test.sh`'s ordering stub); Q4 (an explicit `vX.Y.Z`, higher than the current version; optional `--date`, default today's UTC date); Q5 (proceed and coordinate: `prepare` re-renders with `containers.sh --force` and requires `containers.sh --check` to exit 0, and calls `containers.sh --stamp` first once #259 provides it); Q6 (proceed and coordinate with #259 on `CONTRIBUTING.md`); Q7 (re-scope the `README.md` and `docs/updating.md` sentences out; proceed and coordinate with #261 on `CONTRIBUTING.md`, `docs/release-checklist.md` and `tests/install.test.sh`).
- **Where it lives.** `tools/release.sh` beside `tools/changelog.sh`: this repository's own tooling, not shipped with the plugin. It names no owner or repository: both come from `.codeo/config.json` (`repo.owner`, `repo.name`, `baseBranch`), and `tests/agnostic.test.sh` must stay green.
- **Exit codes.** 0 done, 1 a refusal (nothing changed), 2 a usage error. Results on stdout, refusals and errors on stderr, one `release:` line each. `-h`/`--help` prints usage and exits 0.
- **What `prepare` changes, and only this:** `.claude-plugin/plugin.json` `version`; `.codeo/config.json` `plugin.ref`; `CODEO_VERSION` and the `.TH` line (version and date) of `templates/containers/.devcontainer/codeo` and `templates/containers/.devcontainer/codeo.1`; `CHANGELOG.md` and the deleted `changelog.d/*.md` (through `tools/changelog.sh assemble`); the rendered copies `containers.sh --force` rewrites; `SHA256SUMS`. Not `install.sh`, not `README.md`, not `docs/updating.md`, not `tests/`. A failure at any point restores the tree to its starting commit and removes `SHA256SUMS`.
- **The refusal (criterion 3).** `prepare` and `publish` both exit 1 with a line naming both values when `.claude-plugin/plugin.json`'s version and `.codeo/config.json`'s `plugin.ref` (without the `v`) differ. `prepare` also refuses when either `CODEO_VERSION` or either `.TH` version differs from the plugin version, when the requested version is not higher than the current one (`codeo_version_cmp`), when the tag exists locally or on `origin`, when the working tree is not clean, and when the branch is not `release/<version>`. The branch rule is why the release PR carries no dossier: `qc-verdict` fails a head that carries a live one.
- **`SHA256SUMS` format.** `sha256sum`'s own: `<hash>  <path>` per line, paths relative to the repository root, `LC_ALL=C` sorted, so `sha256sum -c SHA256SUMS` run at the root of a checkout is the verification. The covered list is one array in the script, `COVERED`. A test keeps it equal to `codeo update`'s download list (#260 changes that list; this test is what tells it to update the sums).
- **Tag rules.** The tag is lightweight and is never moved or deleted; `publish` refuses an existing tag. `publish` is the engineer's, never an agent's. This issue builds and tests the script; it cuts no release.
- **Testability.** `tests/release.test.sh` runs the real script in scratch repositories built from the real tracked files with a local bare repository as `origin` and a stub `gh` first on `PATH`. Two environment variables exist for it and are documented in the script's help: `CODEO_RELEASE_TEST_CMD` (the suite command `publish` runs in the clean clone; default `bash tests/run.sh`) and `CODEO_RELEASE_RAW_BASE` (where `publish` fetches the tag's files from; default `https://raw.githubusercontent.com/<owner>/<repo>`).
- **Window.** After the release PR merges and before `publish` pushes the tag, `main`'s `plugin.ref` names a tag that does not exist: `plugins.sh` keeps the installed codeo and `doctor` fails `plugin-pin`. The checklist says to run `publish` right after the merge, and `publish --dry-run` before it.
- **Documentation.** The change moves `docs/release-checklist.md` (steps 6-8; Task 5), `CONTRIBUTING.md` (a "Cutting a release" section); it moves no other page (`README.md` and `docs/updating.md` are left to #261, which rewrites them, Q7). `.devcontainer/README.md`, `docs/skills.md` and the man page do not describe the release process and are not edited. `docs/release-checklist.md` must still name `CODEO_VERSION` (`tests/readme.test.sh`, case `host-command-go-done`).
- **Ordering and lease.** No `skills/**` file and no `tests/*-skill.test.sh` is touched, so no `exclusive` resource and no lease. No shared environment, no invariants document, no `wiki` module. Every task is proved in this checkout by the suite, so there is no `Needs lease:` and no `Runs on:` task (the lock's host is `container`, and nothing here is typed on the engineer's own machine).
- **Proof of done.** The `shell` suite has no `filter`, so a task's proof is the suite's own command narrowed to the test files whose name contains the pattern, as `CONTRIBUTING.md` documents: `bash tests/run.sh release` must end `all cases passed`. Task 6 runs the whole suite.

## Review Focus

- A release run on a branch that is not `release/<version>`, or a dirty tree: `prepare` refuses before it writes anything (Task 1 tests it).
- `plugin.json` and `plugin.ref` disagreeing in either direction, and `v`-prefixed against bare: `1.0.14` and `v1.0.14` agree; `1.0.14` and `v1.0.13` do not (Task 1).
- A failure half-way (a leftover `## Unreleased` heading makes `changelog.sh assemble` refuse after versions were already moved): the tree must come back exactly as it was and `changelog.d/` must still hold its fragments (Task 2).
- `main` moved after the release PR merged and a covered file changed: `publish` must fail at `sha256sum -c`, not tag a commit whose sums are stale; `--commit <sha>` tags an earlier commit instead (Task 4).
- `gh release create` failing after the tag was pushed: the tag stays (never moved), the script says so and names the repair command, `gh release create vX.Y.Z --verify-tag …` (Task 4).
- `codeo update`'s download list growing a file the sums do not cover (Task 3 guard).

---

### Task 1: The script's frame and `prepare`'s refusals

**Files:**
- Create: `tools/release.sh`, `tests/release.test.sh`

**Interfaces:**
- Produces: `tools/release.sh prepare <vX.Y.Z> [--date YYYY-MM-DD]` and `tools/release.sh publish <vX.Y.Z> [--commit <sha>] [--dry-run]` (Task 4 fills `publish`; until then it exits 2 with `release: publish is not implemented`); `-h`/`--help`. In the script: `die <msg>` (prints `release: <msg>` to stderr, exits 1), `usage_error <msg>` (exits 2), `read_versions` (sets `plugin_ver`, `pin_ver`, both `CODEO_VERSION` values and both `.TH` versions, all without a `v`), `check_agreement` (the criterion-3 refusal). In the test: `new_release_repo [<version>]` echoes the path of a scratch repository (below) already on branch `release/<version>` (default `v99.0.0`), with `origin` a local bare repository; `rr <args...>` runs `tools/release.sh` there and sets `rc`, `out`, `err`.
- Scratch repository: copies of the tracked `.claude-plugin`, `.codeo/config.json`, `.codeo/overlays`, `.devcontainer`, `.sbx`, `templates`, `scripts`, `lib`, `tools`, `install.sh`, `CHANGELOG.md` and `changelog.d` of the real checkout into a temp dir, `git init -b main`, one commit, `git clone --bare` as `origin`, `origin/main` fetched. If `containers.sh --force` later writes a file the copy does not track, the copy lacks a seed file: add it to the list.

- [ ] **Step 1: Write the failing test** `tests/release.test.sh` (same harness shape as `tests/changelog.test.sh`: scratch root, `assert_eq`, `assert_contains`, a failure counter, ends `all cases passed`). Cases: `usage_errors` (no arguments; `frob`; `prepare` with no version; `prepare 1.0.15` and `prepare v1.0` and `prepare v1.0.15.1` and `prepare 'v1.0.15;x'`; `prepare v99.0.0 --date 2026-13-01`; `prepare v99.0.0 extra`, each rc 2 and the usage line on stderr); `help_exits_zero` (`-h` and `--help` rc 0, stdout names `prepare`, `publish`, `--dry-run`, `CODEO_RELEASE_TEST_CMD`, `CODEO_RELEASE_RAW_BASE`); `refuses_pin_disagreeing_with_version` (set `plugin.ref` to `v1.0.13` against plugin version `1.0.14`, commit; `rr prepare v99.0.0` gives rc 1, stderr names `1.0.13` and `1.0.14`, `git status --porcelain` empty); `accepts_pin_agreeing_with_version` (the fixture as copied, `plugin.ref` `v1.0.14` against `1.0.14`, passes the agreement check: stderr has no `disagree`); `refuses_version_not_higher` (`v1.0.14` and `v1.0.13` against 1.0.14, rc 1); `refuses_codeo_version_mismatch` (edit one `CODEO_VERSION`, commit: rc 1 naming that file); `refuses_dirty_tree` (touch a tracked file: rc 1); `refuses_wrong_branch` (`git checkout -b feature/x`: rc 1 naming `release/v99.0.0`); `refuses_existing_tag` (a local tag, then a tag only on `origin`: rc 1 each). Every refusal case asserts `git status --porcelain` is empty afterwards.

- [ ] **Step 2: Run it and see it fail.** Run: `bash tests/run.sh release`. Expected: FAIL, `tools/release.sh: No such file or directory` (or `usage_errors` failing on rc).

- [ ] **Step 3: Implement the frame in `tools/release.sh`.** Header comment in the style of `tools/changelog.sh` (what it is, the two subcommands, exit codes, the two environment variables); `usage`, `die`, `usage_error`; version arguments validated against `^v[0-9]+\.[0-9]+\.[0-9]+$` (a bare `1.0.15` is a usage error: unlike `install.sh`, the release script takes the tag form only); `--date` against `^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$`; read `repo.owner`, `repo.name`, `baseBranch` from `.codeo/config.json` with `jq`; `read_versions` with `jq -r` for the two JSON fields and `sed -n` for the `CODEO_VERSION=` and `.TH` lines; `codeo_version_cmp` from `lib/version.sh` for "higher". `prepare` runs the checks of Global Constraints, in this order, so the first refusal printed is the most basic one: tree clean, branch, tag absent locally and on `origin` (`git ls-remote --exit-code --tags origin refs/tags/<tag>`), agreement, higher. It then prints `release: ready to prepare <tag> (nothing written yet)` and exits 0; Task 2 replaces that line.

- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh release`. Expected: `all cases passed`.

- [ ] **Step 5: Commit.** `git add tools/release.sh tests/release.test.sh && git commit -m "feat: add tools/release.sh with its argument checks and refusals (#265)"`

### Task 2: `prepare` makes the edits and checks the containers

**Files:**
- Modify: `tools/release.sh`, `tests/release.test.sh`

**Interfaces:**
- Consumes: `read_versions`, `die`, the checks of Task 1.
- Produces: `move_versions <ver> <date>` (the plugin version, `plugin.ref`, the two template `CODEO_VERSION` lines and `.TH` lines, each by an anchored `sed` on the one line, then a `jq` read-back that the values stuck); `restore_tree` (`git reset -q --hard HEAD` and `rm -f SHA256SUMS`, used by an `ERR`/`EXIT` trap from the first write on); `prepare` ends with `release: prepared <tag>; review `git diff`, commit, open the pull request`.

- [ ] **Step 1: Write the failing tests** (new cases in `tests/release.test.sh`): `prepare_moves_the_versions` (`rr prepare v99.0.0 --date 2026-12-02`: rc 0; `jq -r .version .claude-plugin/plugin.json` is `99.0.0`; `jq -r .plugin.ref .codeo/config.json` is `v99.0.0`; both `CODEO_VERSION=99.0.0` lines; in both man pages the line that starts `.TH CODEO` is `.TH CODEO 1 "2026-12-02" "codeo 99.0.0" "codeo manual"`, wherever it sits: #259 puts a stamp line first); `prepare_touches_only_its_files` (`git status --porcelain` lists exactly: `.claude-plugin/plugin.json`, `.codeo/config.json`, `CHANGELOG.md`, the deleted `changelog.d/*.md`, the two templates and the two rendered copies of `codeo` and `codeo.1`, and `SHA256SUMS` after Task 3; asserted as a sorted list, so a stray file fails it); `prepare_assembles_the_changelog` (CHANGELOG.md has `## v99.0.0 — 2026-12-02` above the previous newest section, `changelog.d/` has no numbered fragment left); `prepare_default_date_is_today_utc` (no `--date`: the heading date equals `date -u +%F`); `prepare_checks_containers` (after `prepare`, `bash scripts/containers.sh --check` in the scratch exits 0 and `prepare`'s stdout names the check); `failure_restores_the_tree` (commit a `## Unreleased` heading into the scratch `CHANGELOG.md`: `rr prepare v99.0.0` rc 1, stderr from `changelog.sh`, `git status --porcelain` empty, `changelog.d/` still lists its fragments); `prepare_runs_stamp_only_when_supported` (a stub `scripts/containers.sh` that records its arguments: without `--stamp` in its text the calls are `--force` then `--check`; with `--stamp` in its text they are `--stamp`, `--force`, `--check`, in that order); `failed_containers_check_restores_the_tree` (make `scripts/containers.sh` exit 1 under `--check` by committing a change that makes a template differ from its rendering after `--force`, or by a stub `scripts/containers.sh` that fails `--check`: rc 1, tree restored).

- [ ] **Step 2: Run them and see them fail.** Run: `bash tests/run.sh release`. Expected: FAIL in `prepare_moves_the_versions` (versions still `1.0.14`).

- [ ] **Step 3: Implement.** After the checks: install the trap, `move_versions`, `bash tools/changelog.sh assemble "$tag" "$date"`, then `bash scripts/containers.sh --stamp` **only when `scripts/containers.sh` supports it** (`grep -q -- '--stamp' scripts/containers.sh`; #259 adds it, and its manifest test fails a release PR whose bumped templates keep their old revision numbers, so once #259 has merged the call is part of every release; before that it is skipped), then `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check` (a non-zero exit is `die "the containers check is not green after the bump: …"` with its output). The `.TH` edit rewrites field 3 (date) and field 4 (`codeo <version>`) of the line that starts `.TH CODEO`, not of line 1. `sed` edits must not add or drop a trailing newline or touch other lines: the test above compares `git diff --numstat` of the two version files to `1 1`.

- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh release`. Expected: `all cases passed`.

- [ ] **Step 5: Commit.** `git add tools/release.sh tests/release.test.sh && git commit -m "feat: make release.sh prepare move the versions, assemble the changelog and check the containers (#265)"`

### Task 3: `SHA256SUMS`

**Files:**
- Modify: `tools/release.sh`, `tests/release.test.sh`

**Interfaces:**
- Consumes: `prepare` from Task 2.
- Produces: `COVERED=(.devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh .devcontainer/codeo-track.sh .devcontainer/codeo.1 .sbx/codeo-sandbox.sh install.sh)`; `write_sums` (writes `SHA256SUMS` from `COVERED`, `LC_ALL=C` sorted, `sha256sum` format); `check_sums <dir>` (runs `sha256sum -c --quiet SHA256SUMS` in `<dir>` and also fails when the file lists a path that is not in `COVERED`, or lacks one that is). Task 4 calls `check_sums`.

- [ ] **Step 1: Write the failing tests:** `prepare_writes_verifiable_sums` (after `prepare`, `sha256sum -c SHA256SUMS` in the scratch exits 0; the file has exactly seven lines; paths are sorted with `LC_ALL=C sort -c`); `sums_are_written_after_the_render` (change nothing but assert that the hash of `.devcontainer/codeo` in `SHA256SUMS` is the hash of the bumped file, not of the committed one); `sums_detect_a_changed_file` (append a byte to `.devcontainer/codeo-track.sh` after `prepare`: `sha256sum -c` exits non-zero, and `check_sums` through `tools/release.sh publish --dry-run` is covered in Task 4); `covered_equals_codeo_updates_downloads` (in the real checkout, not a scratch: the paths on the `for f in …; do` line of `cmd_update` in `.devcontainer/codeo`, plus `.devcontainer/codeo.1` and `install.sh`, are exactly the seven paths of `COVERED`, read from the script with `sed`).

- [ ] **Step 2: Run them and see them fail.** Run: `bash tests/run.sh release`. Expected: FAIL, `SHA256SUMS: No such file or directory`.

- [ ] **Step 3: Implement `COVERED`, `write_sums`, `check_sums`** and call `write_sums` last in `prepare`, after the containers check. `SHA256SUMS` is the one file `prepare` creates; `restore_tree` already removes it. Update `prepare_touches_only_its_files`'s expected list to include it.

- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh release`. Expected: `all cases passed`.

- [ ] **Step 5: Commit.** `git add tools/release.sh tests/release.test.sh && git commit -m "feat: make release.sh prepare write SHA256SUMS (#265)"`

### Task 4: `publish`

**Files:**
- Modify: `tools/release.sh`, `tests/release.test.sh`

**Interfaces:**
- Consumes: `check_agreement` (made to read from a directory argument), `check_sums <dir>`, `COVERED`.
- Produces: `publish <tag> [--commit <sha>] [--dry-run]`. Steps in order, each a refusal (exit 1, nothing pushed) until the tag is pushed: `git fetch origin <base> --tags`; the commit is `--commit` (which must be an ancestor of `origin/<base>`) or `origin/<base>`'s tip; the tag is absent locally and on `origin`; `git clone` of `origin` checked out at that commit into a temp dir; in it, `check_agreement`, the `CODEO_VERSION`/`.TH` consistency of Task 1, `check_sums`, and `${CODEO_RELEASE_TEST_CMD:-bash tests/run.sh}`; the notes file (the lines between `## <tag>` and the next `## ` heading of that commit's `CHANGELOG.md`, heading excluded, first line `Config schema:`); then, unless `--dry-run`: `git tag <tag> <sha>`, `git push origin <tag>`, `git ls-remote --tags origin <tag>` must list it, `gh release create <tag> --verify-tag --title <tag> --notes-file <notes> SHA256SUMS`, and the post-publish check: `gh release download <tag> --pattern SHA256SUMS --dir <tmp>` must equal the committed file, and every covered file fetched from `$CODEO_RELEASE_RAW_BASE/<tag>/<path>` (default base `https://raw.githubusercontent.com/<owner>/<repo>`) must match its line. `--dry-run` prints each command it would run, runs every check above, and creates nothing. If `gh release create` or the post-publish check fails, the tag stays: the script says so and prints the repair command.

- [ ] **Step 1: Write the failing tests.** Stub `gh` first on `PATH` (records each call to a file; `release create` exits 0 or, per a flag file, 1; `release download` copies the committed `SHA256SUMS` from the clone); `CODEO_RELEASE_TEST_CMD=true` except where noted; `CODEO_RELEASE_RAW_BASE=file://<dir>` with `<dir>/<tag>/<path>` symlinked to the clone's files. Fixture: run `prepare` in the scratch, commit, push to `origin`'s `main` (the "merged" release commit). Cases: `publish_dry_run_creates_nothing` (rc 0; no tag locally or on `origin`; stub `gh` saw no `release create`; stdout lists the tag, push and release commands); `publish_tags_and_releases` (rc 0; `git ls-remote --tags origin` lists `refs/tags/v99.0.0` at the release commit; `git cat-file -t v99.0.0` is `commit`, so it is lightweight; the `gh` stub saw `release create v99.0.0 --verify-tag --title v99.0.0 --notes-file` and `SHA256SUMS`, and never `--generate-notes`); `publish_notes_are_the_changelog_section` (the notes file the stub received starts with `Config schema:` and has no `## v99.0.0` line and no text of the previous release); `publish_refuses_pin_disagreement` (origin's `plugin.ref` edited to `v99.0.1`: rc 1, no tag); `publish_refuses_stale_sums` (a covered file changed on `origin/main` after the release commit: rc 1 naming `SHA256SUMS`, no tag); `publish_commit_option_tags_the_release_commit` (a later commit on `origin/main` that changes a covered file: with `--commit <release sha>` rc 0 and the tag at that sha); `publish_refuses_existing_tag`; `publish_refuses_failing_suite` (`CODEO_RELEASE_TEST_CMD=false`: rc 1, no tag); `publish_keeps_the_tag_when_the_release_fails` (stub `gh release create` fails: rc 1, the tag is on `origin`, stderr names `gh release create v99.0.0 --verify-tag`); `publish_detects_a_published_file_that_differs` (a file under the raw base altered: rc 1, stderr names the path, tag kept).

- [ ] **Step 2: Run them and see them fail.** Run: `bash tests/run.sh release`. Expected: FAIL, `release: publish is not implemented`.

- [ ] **Step 3: Implement `publish`** as specified under Interfaces. The clean clone is a temp directory removed on exit. The repair command printed on a post-tag failure is the exact `gh release create` line, not a retry of the script (the script refuses an existing tag).

- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh release`. Expected: `all cases passed`.

- [ ] **Step 5: Commit.** `git add tools/release.sh tests/release.test.sh && git commit -m "feat: make release.sh publish tag, release and verify the published files (#265)"`

### Task 5: The checklist, CONTRIBUTING, the install-test ordering stub and the changelog entry

**Files:**
- Modify: `docs/release-checklist.md` (step 6 and 7-8, and the closing paragraph), `CONTRIBUTING.md` (a "Cutting a release" section after "Changelog entries"), `tests/install.test.sh` (the ordering stub), `tests/release.test.sh` (one docs case)
- Create: `changelog.d/265.md`

**Interfaces:**
- Consumes: the script's final command lines (Tasks 1-4).

- [ ] **Step 1: Write the failing test** (a case `release_docs_name_the_script` in `tests/release.test.sh`, run on the real checkout): `docs/release-checklist.md` contains `bash tools/release.sh prepare`, `bash tools/release.sh publish` and `--dry-run`, still contains `CODEO_VERSION`, and no longer contains the phrase `move to the release before it`; `CONTRIBUTING.md` has a heading `## Cutting a release`; `tests/install.test.sh` has no `v1.0.15`.

- [ ] **Step 2: Run it and see it fail.** Run: `bash tests/run.sh release`. Expected: FAIL in `release_docs_name_the_script`.

- [ ] **Step 3: Write the documentation.**
  - `docs/release-checklist.md`, step 6 becomes: from a worktree cut off `origin/main` on `release/vX.Y.Z` (`git fetch origin`, `git worktree add -b release/vX.Y.Z ../codeo-release origin/main`), run `bash tools/release.sh prepare vX.Y.Z` (optionally `--date`), read `git diff`, commit, push and open the pull request (what `prepare` changes and what it refuses, in one short list; the three "move to / do not move" lists and the substitution order are deleted; the changelog paragraph keeps the `Shared state:`/`Config schema:` reading advice and the UTC-date sentence, now `--date`). Steps 7-8 become: after the merge, `bash tools/release.sh publish vX.Y.Z --dry-run`, then `bash tools/release.sh publish vX.Y.Z` (what it checks, tags, publishes; the `--commit` option; the repair command when the Release fails after the tag). The `SHA256SUMS` format and covered files are stated once here, as the interface `codeo update` verifies against. The window between the merge and the tag push is stated. The golden-directory replay paragraph and "a pushed tag is never moved" stay. The page still names `CODEO_VERSION`.
  - `CONTRIBUTING.md`: `## Cutting a release`, five lines pointing at the checklist and naming `tests/release.test.sh` as the script's test.
  - `tests/install.test.sh`: in `t_latest_is_highest_release` the ordering stub `v1.0.15` becomes `v99.0.0` on lines 236 and 239 (`install: release v99.0.0`); no other stub moves.
  - `changelog.d/265.md`: header lines `Config schema: none`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then bullets: `tools/release.sh prepare` and `publish` (what each does, the refusals); `SHA256SUMS` published with each release; the release checklist's steps 6-8 now run through the script; the example versions in the README, `docs/updating.md` and `tests/install.test.sh` are no longer moved at release time (#265).

- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh release` then `bash tests/run.sh readme` then `bash tests/run.sh install`. Expected: each ends `all cases passed`. (`readme` is run because the checklist is read by `tests/readme.test.sh`; no README text changes.)

- [ ] **Step 5: Commit.** `git add docs/release-checklist.md CONTRIBUTING.md tests/install.test.sh tests/release.test.sh changelog.d/265.md && git commit -m "docs: run the release through tools/release.sh (#265)"`

### Task 6: The whole suite

**Files:** none (a check).

- [ ] **Step 1: Run the suite.** Run: `bash tests/run.sh`. Expected: it ends `all cases passed`, `tests/agnostic.test.sh` and `tests/release.test.sh` included. A failure is fixed in the task that owns it, not here.

- [ ] **Step 2: Run the script's own help and refusal by hand in the real checkout.** Run: `bash tools/release.sh --help` (exit 0, the usage), then `bash tools/release.sh prepare v99.0.0` (exit 1, `release: branch feat/265-… is not release/v99.0.0`, and `git status --porcelain` empty). Expected: as stated; this confirms the refusal also holds in the real tree and not only in the scratch copies.

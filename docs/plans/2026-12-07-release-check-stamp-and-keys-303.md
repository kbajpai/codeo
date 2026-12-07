# Make tools/release.sh check --stamp support and edit version keys precisely — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `release.sh prepare` runs `containers.sh --stamp` only when that script has a `--stamp` option, and edits only the one `version` key of `plugin.json` and the one `ref` key of `.codeo/config.json`, refusing when either file does not have exactly one such key (#303; F7 and F8 of #265's QC).

**Architecture:** Two small changes inside `tools/release.sh`. `containers_supports_stamp` replaces the `grep -q -- '--stamp'` at line 197 with a pattern that matches a `case` arm naming the option. `move_versions` counts the key with `jq` over the parsed file, for both files before the first write, then sets it with `jq` at its known path instead of a `sed` that matches at any depth. `tests/release.test.sh` pins both, test first.

**Tech Stack:** bash, `jq`, the repository's `tests/*.test.sh` pattern.

**Spec:** none; the issue (`.codeo/303/issue.md`) and the answers to Q1-Q4 in `.codeo/303/plan.md` are the design.

## Global Constraints

- Only `tools/release.sh` and `tests/release.test.sh` change among code files; `scripts/containers.sh` is untouched. The entry `changelog.d/303.md` is the one other file (Q4: the issue's out-of-scope line is read as being about code).
- Stamp support (Q1 A) means a line of `scripts/containers.sh` that is a `case` pattern containing `--stamp`: optional indentation, optional `-x |`-style alternatives, then `--stamp`, optional further alternatives, then `)`. Comment lines and `echo` lines never match.
- Key edits (Q2 A): the count is over every object in the parsed file that has the key, at any depth; it must be exactly 1, and that one must sit at `.version` (`plugin.json`) or `.plugin.ref` (`config.json`). Both files are checked before either is written. A refusal is one `release:` line on stderr, exit 1, naming the file, the key and the count. The write is `jq --arg v <value> '<path> = $v'` through `<file>.new` and `mv`, as `plugin.sha`'s removal already does. `jq .` returns both files unchanged today (checked), so the release diff on the current tree does not move. The read-back at the end of `move_versions` stays.
- A file with the key missing never reaches the count through `prepare`: `check_agreement` refuses first (`plugin_ver` or `pin_ver` empty, so the two disagree). The count still refuses on 0, as the issue asks, and is not given a test of its own for that reason.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- The nested case `release_tests_survive_a_release` takes minutes; per-task proofs set `CODEO_RELEASE_TEST_NESTED=1` to skip it, and the last task runs the whole file.
- Documentation: no page under `docs/` moves. `docs/release-checklist.md:113` says the stamp runs "when that script supports it", which stays true. `CONTRIBUTING.md` describes the release in two commands and does not name either check. The only documentation task is the changelog fragment (Task 3). No wiki module is configured.
- No shared environment is configured, so no task carries a lease marker, and no task runs on the engineer's host.
- Footprint `exclusive:` is `none`: `tests/release.test.sh` matches no `skill` glob.

## Review Focus

- A stub whose only `--stamp` is in a comment, or in an `echo` usage line, is not stamped. Pinned by Task 1.
- `-s | --stamp)` among alternatives counts as support. Pinned by Task 1.
- A second `version` key nested under another object in `plugin.json`, and a second `ref` key under another object in `config.json`, refuse and leave the tree as found. Pinned by Task 2.
- The refusal happens before any write: `.codeo/config.json` is not left half edited when `plugin.json` is the bad one. Pinned by Task 2 (`assert_clean` after each).
- Unmodified tree: `prepare` gives byte-identical files before and after the change. Pinned by Task 4.

---

### Task 1: Detect `--stamp` support from a `case` arm

**Files:**
- Modify: `tools/release.sh` (add `containers_supports_stamp` before `cmd_prepare`; call it at the current line 197)
- Test: `tests/release.test.sh` (case `prepare_runs_stamp_only_when_supported`, lines 358-377)

**Interfaces:**
- Produces: `containers_supports_stamp` — no arguments, reads `scripts/containers.sh` in the current directory, exits 0 when it has a `--stamp` `case` arm and 1 otherwise.

- [ ] **Step 1: Write the failing tests.** In `tests/release.test.sh`, give `stub_containers` an optional second argument `<arm>`: a line appended to the stub, inside `case "${1:-}" in … esac` with a `*) ;;` default, so the stub has real arms. Rewrite the existing case so the supporting stub uses the arm `--stamp) ;;` instead of `# supports --stamp`, and add these inside the same case (same `calls` assertions):
  - comment only: stub with `# supports --stamp` and `echo "usage: containers.sh [--check] | --stamp" >/dev/null` lines and no arm → rc 0, calls are `--force` then `--check`.
  - alternatives: arm `-s | --stamp) ;;` → rc 0, calls `--stamp`, `--force`, `--check`.
- [ ] **Step 2: Run to see it fail.** Run: `CODEO_RELEASE_TEST_NESTED=1 bash tests/release.test.sh`. Expected: FAIL for the comment-only stub (`calls` has `--stamp`); the other two pass already.
- [ ] **Step 3: Implement `containers_supports_stamp() -> exit status` in `tools/release.sh`.** One `grep -Eq` on `scripts/containers.sh` with the pattern `^[[:space:]]*(-[-[:alnum:]]+[[:space:]]*\|[[:space:]]*)*--stamp([[:space:]]*\|[[:space:]]*-[-[:alnum:]]+)*[[:space:]]*\)`, with a comment saying what it matches and why (a comment or message must not count). Replace `if grep -q -- '--stamp' scripts/containers.sh; then` with `if containers_supports_stamp; then`. The grep reads a file, not a pipe.
- [ ] **Step 4: Run to see it pass.** Run: `CODEO_RELEASE_TEST_NESTED=1 bash tests/release.test.sh`. Expected: last line `all cases passed`, exit 0.
- [ ] **Step 5: Commit** `tools/release.sh` and `tests/release.test.sh` with `fix: release.sh prepare stamps only when containers.sh has a --stamp option (#303)`.

### Task 2: Edit exactly one `version` key and one `ref` key

**Files:**
- Modify: `tools/release.sh` (add `set_single_key`; `move_versions`, lines 119-134, uses it)
- Test: `tests/release.test.sh` (new case after `refuses_pin_disagreeing_with_version`)

**Interfaces:**
- Produces: `set_single_key <file> <key> <path> <value>` — refuses (exit 1 via `die`) with `release: <file> has <n> "<key>" keys, expected exactly one at <path>` unless the parsed file has exactly one object with `<key>` and it is at `<path>`; otherwise sets `<path>` to `<value>` with `jq`. `move_versions` first calls only the check half for both files, then writes; implement as `check_single_key <file> <key> <path>` plus the write, so no file is written before both pass.

- [ ] **Step 1: Write the failing test** `refuses_a_second_version_or_ref_key`: for each of (`.claude-plugin/plugin.json`, `version`) and (`.codeo/config.json`, `ref`), build a fresh `new_release_repo`, add a second key with `jq '.extra = {"<key>": "x"}'` through a temp file, `commit_all`, run `rr prepare v99.0.0 --date 2026-12-02`, and assert rc 1, stderr contains the file name, `"<key>"` and `2`, stderr starts `release:`, and `assert_clean`. Add a third repo that adds the second `ref` to `config.json` and checks `.claude-plugin/plugin.json` is unchanged (`git diff --quiet` is not needed: `assert_clean` covers it).
- [ ] **Step 2: Run to see it fail.** Run: `CODEO_RELEASE_TEST_NESTED=1 bash tests/release.test.sh`. Expected: FAIL — rc 0 for each (the `sed` rewrites both keys), names the case `refuses_a_second_version_or_ref_key`.
- [ ] **Step 3: Implement** the two helpers: the count is `jq '[.. | objects | select(has($k))] | length' --arg k`, the position check `jq -e --argjson p '<path as array>' 'getpath($p) | strings'`; `move_versions` calls the check for `plugin.json` (`version`, `.version`) and `config.json` (`ref`, `.plugin.ref`) before its first write, writes through `<file>.new` and `mv`, keeps the `plugin.sha` removal, the `CODEO_VERSION` and `.TH` seds, and the read-back. Remove the two key `sed` lines.
- [ ] **Step 4: Run to see it pass.** Run: `CODEO_RELEASE_TEST_NESTED=1 bash tests/release.test.sh`. Expected: last line `all cases passed`, exit 0.
- [ ] **Step 5: Commit** both files with `fix: release.sh prepare refuses a version or ref key that is not unique (#303)`.

### Task 3: Changelog fragment

**Files:**
- Create: `changelog.d/303.md`

- [ ] **Step 1: Write the fragment.** Header line `Safe to bump mid-workflow: yes`, a blank line, one bullet: `release.sh prepare` runs `containers.sh --stamp` only when that script has a `--stamp` option, and refuses when `plugin.json` has more or fewer than one `version` key, or `.codeo/config.json` more or fewer than one `ref` key (#303). Same form as `changelog.d/297.md`.
- [ ] **Step 2: Prove it assembles.** Run: `bash tests/changelog.test.sh`. Expected: last line `all cases passed`, exit 0. (Documentation-only task: the suite check for the changelog is its proof.)
- [ ] **Step 3: Commit** `changelog.d/303.md` with `docs: changelog entry for #303`.

### Task 4: Same result as before on the unmodified tree, then the whole suite

**Files:** none changed; the result goes in `implement.md`.

- [ ] **Step 1: Run `prepare` with the old and the new script.** In a scratch directory outside the repository, make two clones of this checkout's `main` (`git clone` of the repository, then `git checkout -q -b release/v99.0.0`), each with a local bare origin as `new_release_repo` builds it (remote `origin` pointing at a bare clone, upstream set). In the first, keep `main`'s `tools/release.sh`; in the second, copy the branch's `tools/release.sh` over it and commit. Run `bash tools/release.sh prepare v99.0.0 --date 2026-12-07` in each. Expected: both exit 0, the two `git status --porcelain` listings are equal, and `diff <(git -C <first> diff) <(git -C <second> diff)` prints nothing (the commit of the script itself is excluded by diffing against each clone's own `HEAD`).
- [ ] **Step 2: Run the whole file.** Run: `bash tests/release.test.sh`. Expected: last line `all cases passed`, exit 0 (about six minutes; includes the nested run).
- [ ] **Step 3: Run the suite.** Run: `bash tests/run.sh`. Expected: no failing file, exit 0.
- [ ] **Step 4: Record** the step 1 listings' equality and both exit codes in `implement.md`.

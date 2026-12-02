# Issue #265 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 |
| Branch | `feat/265-add-release-script-that-bumps` |
| Updated | 2026-12-02 |

## Where this stands

Round 5, done (the send-back from `qc.md` round 4). F22 is fixed (the release fixture seeds a schema-naming fragment whenever no fragment names one, with a case that holds the schema-less state), with F23 and F24 folded in as checklist wording (`5230064`, `c8b5fd8`, `82502da`); F7, F8, F15, F19, F20 are deferred. The configured `shell` build is `true` and exits 0. Nothing is open. Next: `/codeo:qc`, a full pass.

## Questions

None.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-01-release-script-265.md` |
| Build | suite `shell`: `true` exits 0; `bash tests/run.sh` ends `all cases passed` |
| Environment | none configured: no lease, no deployment |
| Base sync | `sync-main.sh`: the branch already contained `origin/main`; `overlap.sh 265` printed nothing |

**Built** (tasks 1-6, every dispatch on the configured subagent model, sonnet):
- `tools/release.sh` with `prepare vX.Y.Z [--date]` and `publish vX.Y.Z [--commit <sha>] [--dry-run]`.
  - `prepare` runs on a `release/<version>` branch with a clean tree and refuses when `plugin.json`'s version and `plugin.ref` disagree, when a template's `CODEO_VERSION` or `.TH` version differs, when the version is not higher, when the tag exists locally or on `origin`, or when `origin` cannot be reached. It then moves the plugin version, `plugin.ref` and the two templates' version lines, assembles the changelog, calls `containers.sh --stamp` only when that command exists, re-renders with `--force`, requires `--check` to pass, and writes `SHA256SUMS` last. Any failure restores the tree exactly.
  - `publish` checks its tools and `gh` login, then in a clean clone of the commit: version agreement, an exact-list `sha256sum -c`, the suite and the changelog section. Only then does it tag (lightweight), push, create the Release with `SHA256SUMS` attached, and check the Release's sums and every covered file fetched at the tag. After the tag is pushed a failure leaves the tag and prints the repair command.
- `tests/release.test.sh`: scratch repositories built from the real tracked files, a bare `origin`, and a stub `gh`; one case keeps `COVERED` equal to `codeo update`'s download list.
- `docs/release-checklist.md` steps 6-8 run through the script; `CONTRIBUTING.md` has "Cutting a release"; `changelog.d/265.md`; `tests/install.test.sh`'s ordering stub is `v99.0.0`.

**Documentation pages changed:** `docs/release-checklist.md`, `CONTRIBUTING.md`. `README.md` and `docs/updating.md` are untouched (plan.md Q7).

**Deviations from the plan, and why**
- `changelog.d/265.md` has no `Config schema:` line (the plan said `none`): `tools/changelog.sh` takes a fragment's value verbatim, so `none` would make the next release's assemble refuse.
- The golden-directory replay is a step before the pull request is opened, not after the merge: it needs no tag and the merge-to-tag window should hold nothing else.
- `publish` also refuses a commit whose version differs from the tag's, and checks `gh`, `curl`, `jq`, `sha256sum` and `gh auth status` before it pushes anything.
- `read_versions` reads four values: `CODEO_VERSION` and the `.TH` version from the templates and from the rendered copies.

**Rulings** (all from the review loop; each with its cost if wrong)
1. `read_versions [dir]` and `check_agreement [dir]` take a directory so `publish` can run them on the clean clone — a small refactor.
2. Task 5, `Config schema:` line dropped, as above — none (the tool then derives `1 (unchanged)`).
3. If a doc test flags the `SHA256SUMS` path form, word it without the path form and do not commit `SHA256SUMS` — none; the test passed without it.
4. The final fix wave moved the replay step before the PR — documentation wording only.

**Found, not fixed (out of scope):** `changelog.d/256.md` also says `Config schema: none`, so the next release's changelog assembly will refuse until that fragment is corrected. Worth filing with `/codeo:issue`.

**Deferred minor findings** (for `/codeo:qc` and `/codeo:triage`): `usage()` is unused; several assertions could name their message (`not higher`, `does not match`, `does not list exactly`) and `refuses_dirty_tree` lacks a porcelain check; the `plugin.json`/`config.json` seds match the key at any indent; no test of a malformed `config.json` (the `jq -e .` path) or of the clone path in `publish`; the dry-run prints a notes path its trap deletes; `fetch --tags` can make an origin-only tag read "exists locally"; the tag is pushed by bare name, not `refs/tags/<tag>`; `release_docs_name_the_script` asserts a one-time edit (no `v1.0.15` in `tests/install.test.sh`); the checklist does not mention `prepare`'s conditional `containers.sh --stamp`, and step 8 omits the `cd <clone> &&` prefix of the printed repair line; the `covered_paths` literal in the tests duplicates `COVERED` (an independent oracle).

**Coordination:** #259's `--stamp` is called only when `scripts/containers.sh` supports it, and the `.TH` line is found by its text; #259 and #261 had not merged when this round ran.

### Round 2

2026-12-02
(send-back from qc.md round 1)

Base sync: `sync-main.sh` — the branch already contained `origin/main`; `overlap.sh 265` printed nothing. Both blocking findings were checked against the code before any change: F1 by `qc.md`'s reproduction (a scratch copy after `prepare v1.0.15` fails `bash tests/release.test.sh`) and by `grep` of the literals; F2 by reading `cmd_update`, which never reads `SHA256SUMS`. One implementer and one scoped reviewer, both on sonnet; the reviewer approved with no Critical or Important finding.

**Built** (commit `e4755f3`)
- F1 (blocking): every version in `tests/release.test.sh` that stands for "the current version" is read from the scratch repository's `plugin.json` (`current_version`, `lower_version`); two cases prove the next release can be cut, `prepare_can_cut_the_next_release` (`prepare v99.0.0`, commit, push, then `prepare v99.0.1`) and `release_tests_survive_a_release` (the test file run inside a scratch copy after `prepare v98.0.0`, guarded against recursion by `CODEO_RELEASE_TEST_NESTED`). The file now takes about 1m49s on its own.
- F2 (blocking): `docs/release-checklist.md` says only that `SHA256SUMS` is published with each release so the downloaded files can be checked with `sha256sum -c`; nothing about `codeo update` verifying it.
- F3: a real `publish`, and `--dry-run`, print a `release: warning:` line when `CODEO_RELEASE_TEST_CMD` or `CODEO_RELEASE_RAW_BASE` is set. F4, F5, F9: the checklist says the suite "fails", attributes `CODEO_VERSION` and `.TH` each to its own file, and says the default date is the UTC day `prepare` runs. F6: a failed fetch of a covered file reads `cannot fetch <url>`, and every post-tag failure names the kept clone. F10: `refuses_dirty_tree` asserts the tree holds only the injected edit.

**Documentation pages changed:** `docs/release-checklist.md` only.

**Build:** suite `shell`: `true` exits 0. `bash tests/run.sh` ends `all cases passed` (about 4 minutes).

**Deviations from the plan, and why**
- `new_release_repo` adds a fixture fragment `changelog.d/9000.md` when `changelog.d` holds none: after a release the directory is empty and every `prepare` case would fail with "no fragments".
- `prepare_can_cut_the_next_release` supplies its own fragment with a `Config schema:` line, because `changelog.d/256.md` (another issue's) says `Config schema: none`, which `tools/changelog.sh` takes verbatim and cannot read back for the release after that. The nested case prepares `v98.0.0` because the nested file cuts `v99.0.0` itself.

**Rulings** (cost if wrong)
1. Fold the cheap non-blocking findings (F3-F6, F9, F10) into this round rather than open a third pass for them — one more diff to review.
2. Defer F7 (`grep -- '--stamp'` matches the string anywhere in `scripts/containers.sh`; speculative until #259 lands) and F8 (the `sed` edits match the key at any depth; one match each today) — a later round touches them.

**Found, not fixed (out of scope):** `changelog.d/256.md` says `Config schema: none`; the release after the next needs a fragment that names the schema (the error says so). Worth filing with `/codeo:issue`; `qc.md` already carries the line for `/codeo:triage`.

**Deferred minor findings:** those of round 1, plus F7 and F8; and from this round's review: the absence of the `CODEO_RELEASE_TEST_CMD` warning when it is unset is untested (the default runs the whole suite), one over-long line in the checklist's `SHA256SUMS` paragraph, and the `CODEO_RELEASE_RAW_BASE` warning prints after the suite has run, so a suite failure never shows it.

### Round 3

2026-12-02
(send-back from qc.md round 2)

Base sync: `sync-main.sh` — the branch already contained `origin/main`; `overlap.sh 265` printed nothing. F11 and F12 were checked against the code before any change (`publish` sets `sha=$tip` with no check; the `sed | grep -m1` pipeline sits under `pipefail`); F13 and F14 by reading the code. One implementer and one scoped reviewer, both on sonnet.

**Built** (commits `d692e4a`, `43ef8f7`, `c430ca9`)
- F11 (blocking): `publish` without `--commit` finds the release commit, the oldest commit of the newest run of first-parent commits whose `plugin.json` version is the tag's, and refuses before any tag, naming `--commit <release sha>`, when the tip of `origin/<base>` is past it. The tip may be past it with the same version or with a later one. With `--commit` nothing changes. The script header and `docs/release-checklist.md` say so, and say the release pull request must reach the base as one commit (a squash or a merge commit); a rebase merge of several commits needs `--commit <the last of them>`. New cases `publish_refuses_a_tip_past_the_release_commit` and `publish_refuses_a_tip_with_a_later_version`; the four cases that push a later commit and test a different refusal now pass `--commit <that tip>`.
- F12: the `cmd_update` extraction in `tests/release.test.sh` is one `awk`, no `sed | grep -m1` pipe.
- F13: `publish_notes_are_the_changelog_section` takes the second `## ` heading and records a FAIL when there is none.
- F14: `read_versions` dies `release: cannot read <file>` (exit 1) for a missing or unreadable template or rendered file; new case `prepare_refuses_a_missing_template`.

**Documentation pages changed:** `docs/release-checklist.md` only.

**Build:** suite `shell`: `true` exits 0. `bash tests/run.sh` ends `all cases passed` (rc 0).

**Deviations from the plan, and why:** none beyond round 2's.

**Rulings** (cost if wrong)
1. Fold F12-F14 in with F11 — one more diff to review.
2. Defer F15 (`prepare` does not check that `release/vX.Y.Z` was cut from `origin/<base>`): it adds a new refusal and a fetch to `prepare`, not a defect in what exists; the checklist already says where to cut the branch. A later round or issue.
3. The scoped review found a later-version tip slipping past the refusal (Important) and the rebase-merge limit (Minor); both fixed in `43ef8f7` (the walk, bounded to 500 first-parent commits, and the documented limit).

**Found, not fixed (out of scope):** `changelog.d/256.md` says `Config schema: none` (see rounds 1 and 2).

**Deferred minor findings:** those of rounds 1 and 2, plus F7, F8, F15; the new missing-file test covers only the template man page, not the other three files `read_versions` checks.

### Round 4

2026-12-02
(send-back from qc.md round 3)

Base sync: `sync-main.sh` — the branch already contained `origin/main` (the merge of #259's template stamps was made by `/codeo:qc` round 3); `overlap.sh 265` printed nothing. Each finding was checked against the code before any change: F16 by `qc.md`'s reproduction (after the merge `prepare` also changes the two templates' stamp lines and `templates/containers.manifest`, numstat `2 2`) and by the suite's own four failures; F17 by the same reproduction; F18 by reading `release_commit` and the refusal against the header and checklist; F21 by reading the code. One implementer on sonnet; the diff (assertions, one checklist bullet, one message, one comment) was read by the controller and no separate scoped review was dispatched.

**Built** (commit `de4784a`)
- F16 (blocking): `prepare_moves_the_versions` expects the templates' numstat `2	2` (version line and stamp line), asserts the manifest changed and `containers.sh --check` exits 0 in the scratch repository; `prepare_touches_only_its_files` lists ` M templates/containers.manifest`; the nested `release_tests_survive_a_release` passes again.
- F17 (blocking): `docs/release-checklist.md` step 6 lists the `codeo-template:` stamp lines of the two templates and `templates/containers.manifest`, changed through `bash scripts/containers.sh --stamp` when that script supports it.
- F18: the refusal for a tip past the release commit names the first commit at the version and says `--commit` takes the release pull request's last commit when it landed as several, with the first commit's sha for the single-commit case.
- F21: the comment on `publish_notes` gives `<tag> <changelog>`.

**Documentation pages changed:** `docs/release-checklist.md` only.

**Build:** suite `shell`: `true` exits 0. `bash tests/run.sh` ends `all cases passed` (rc 0).

**Deviations from the plan, and why:** none beyond earlier rounds'.

**Rulings** (cost if wrong)
1. Fix the two assertions rather than the product code for F16: `prepare` calling `--stamp` is what the plan's Coordination note requires once #259 lands — none if wrong beyond a later round.
2. Defer F19 (exit codes after the push, `git tag` failing with 128, child scripts' lines without a `release:` prefix) and F20 (`--commit` accepts any ancestor with the right version): both widen the script's contract rather than fix a defect, and the checklist's wording is accurate for the supported flow — a later round or issue.

**Found, not fixed (out of scope):** `changelog.d/256.md` says `Config schema: none` (see earlier rounds).

**Deferred minor findings:** those of rounds 1-3, plus F7, F8, F15, F19, F20.

### Round 5
2026-12-02
(send-back from qc.md round 4)

Base sync: `sync-main.sh` — the branch already contained `origin/main`; `overlap.sh 265` printed nothing. F22 was checked against `tools/changelog.sh` (lines 124-131: a schema comes from a fragment, else from a numeric newest section) and `new_release_repo` before any change; F23 and F24 against the checklist and `write_sums`. One implementer on sonnet; the controller read the checklist diff, and the implementer's red check (the new case fails under the old condition with two failures) is its own report. No separate scoped review was dispatched.

**Built**
- F22 (blocking, `5230064`): `new_release_repo` adds its `changelog.d/9000.md` whenever no fragment in the copy has a `Config schema:` line, not only when `changelog.d` is empty; an optional `seed_hook` lets a case seed the copy. New case `prepare_survives_a_schema_less_fragment_over_a_none_section` (a lone schema-less fragment over a `Config schema: none` section; `prepare` exits 0).
- F23 (`c8b5fd8`): checklist step 6 gives the `git add -A` / commit / push block and says why `SHA256SUMS` needs it on the first release.
- F24 (`82502da`): checklist step 7 says what to do when the release pull request merges over a changed covered file: a follow-up pull request regenerating `SHA256SUMS` with the command `write_sums` runs, then `publish --commit <that tip>`.

**Documentation pages changed:** `docs/release-checklist.md` only.

**Build:** suite `shell`: `true` exits 0. The implementer's run of `bash tests/release.test.sh` ended `all cases passed`; the whole suite is `/codeo:qc`'s.

**Deviations from the plan, and why:** none.

**Found, not fixed (out of scope):** `changelog.d/256.md` and `259.md` say `Config schema: none` (other issues' fragments; recorded under `qc.md` Notes for `/codeo:triage`).

**Deferred minor findings:** those of rounds 1-4 (F7, F8, F15, F19, F20).

## Log

- 2026-12-02 — implemented: 6 tasks, 8 commits `9b5aac2`..`704fb2c` · cost: codeo 1.0.14 · 40m · sonnet-5-5 792k in + 18.5M cached / 149k out
- 2026-12-02 — implemented round 2 (send-back from qc.md round 1): F1, F2 fixed, F3-F6, F9, F10 folded in; commit e4755f3 · cost: codeo 1.0.14 · 23m · sonnet-5-5 176k in + 6.4M cached / 38k out
- 2026-12-02 — implemented round 3 (send-back from qc.md round 2): F11 fixed, F12-F14 folded in; commits d692e4a..c430ca9 · cost: codeo 1.0.14 · 16m · sonnet-5-5 163k in + 6M cached / 33k out
- 2026-12-02 — implemented round 4 (send-back from qc.md round 3): F16, F17 fixed, F18, F21 folded in; commit de4784a · cost: codeo 1.0.14 · 11m · sonnet-5-5 77k in + 2.2M cached / 8k out
- 2026-12-02 — implemented round 5 (send-back from qc.md round 4): F22 fixed, F23, F24 folded in; commits 5230064..82502da · cost: codeo 1.0.14 · 8m · sonnet-5-5 152k in + 1.5M cached / 11k out

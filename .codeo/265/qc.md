# Issue #265 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 |
| Branch | `feat/265-add-release-script-that-bumps` |
| Updated | 2026-12-02 |

## Where this stands

Round 1, done: back to `/codeo:implement`. Build and the whole `shell` suite pass, but the change cannot cut the next release: `tests/release.test.sh` hardcodes the current version, so the first release after v1.0.14 fails its own suite and `publish` refuses to tag (reproduced, F1). A documentation claim about `codeo update` is untrue (F2). Nothing is open as a question.

## Questions

None.

## Notes

Later work, for `/codeo:triage` once this dossier is archived: `changelog.d/256.md` (another issue's fragment, already on `main`) says `Config schema: none`, which `tools/changelog.sh` takes verbatim; the next release's changelog assembly will refuse until it is corrected. Out of scope for this change; file it with `/codeo:issue`.

## Outcome

### Round 1 — 2026-12-02

Graded base: 91240f96ec673f35331f3c3a67d016e929b3f1b7

**What ran**
- Role check `bash .devcontainer/scripts/role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #265 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contained origin/main` (exit 0); no `also changed on` lines, no `Behind:`.
- `overlap.sh 265`: nothing, exit 0. `overlap.sh --outside 265`: nothing, exit 0 (no file outside the footprint).
- `git diff origin/main...HEAD --stat`: 11 files, 1471 insertions, 37 deletions; code and docs: `tools/release.sh` (+342), `tests/release.test.sh` (+617), `docs/release-checklist.md`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tests/install.test.sh` (2 lines).
- `scope.sh origin/main HEAD`: `suite.shell=true` (paths with no suite match: `.codeo/265/*`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tools/release.sh`); no `deploy=` line (no shared environment configured).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh` ended `all cases passed`, exit 0 (the whole suite, not a filtered run).
- Reproduction of F1, in a scratch copy of the tracked files (not this checkout): `bash tools/release.sh prepare v1.0.15` exited 0 (`release: prepared v1.0.15`), the result committed, then `bash tests/release.test.sh` printed `nothing to commit, working tree clean` and exited 1.
- The invariants file and the overlay's further rules: none configured. No wiki module, no environment (`$ENV_RESOURCE` empty), so no `#### Environment` block.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A release run produces the tag, `SHA256SUMS` and the `plugin.ref` bump in one PR. | not met — the mechanics exist (`prepare` writes `SHA256SUMS` and the `plugin.ref` bump into the release PR, `publish` tags the merged commit), but a release after v1.0.14 fails its own suite and `publish` refuses to tag it (F1) | `tests/release.test.sh` cases `prepare_moves_the_versions`, `prepare_writes_verifiable_sums`, `publish_tags_and_releases`; the F1 reproduction above; `tools/release.sh:243-245` |
| `SHA256SUMS` verifies against the released files. | met | `tests/release.test.sh` cases `prepare_writes_verifiable_sums`, `sums_are_written_after_the_render`, `publish_refuses_stale_sums`, `publish_detects_a_published_file_that_differs`, `publish_detects_a_release_asset_that_differs`; `tools/release.sh` `check_sums` and the post-publish loop |
| It refuses when the version and `plugin.ref` disagree. | met | `tests/release.test.sh` cases `refuses_pin_disagreeing_with_version` (prepare) and `publish_refuses_pin_disagreement` (publish); `check_agreement` in `tools/release.sh` |

The tag is created by `publish` after the merge, not inside the pull request: a tag names a merged commit, which plan.md Q1 settled with the engineer ("A. Two subcommands").

**Documentation check.** The pages the plan names, `docs/release-checklist.md` and `CONTRIBUTING.md`, are changed and describe `prepare` and `publish` as the script does, with two exceptions that are findings (F2, F4, F5). `README.md` and `docs/updating.md` are untouched, as plan.md Q7 requires; the plan's claim that the change moves no other page holds. `changelog.d/265.md` has valid header lines (no `Config schema:` line, deliberately: `implement.md` ruling 2).

**Independent review** (opus, given the acceptance criteria and the diff only). Its verdict, in plain text: not ready to merge, close, one Critical and two Important findings. They are F1-F3 below; its Minor findings are F4-F10. I verified the Critical one myself (reproduction above) and checked F2 and F3 against the code (`cmd_update` in `.devcontainer/codeo` never reads `SHA256SUMS`; `tools/release.sh:244` and `:251` read the two environment variables without a notice).

**Findings**
- F1 — blocking — `/codeo:implement`'s. `tests/release.test.sh:108-113` and `:123-130` hardcode the current version (`"ref": "v1.0.14"` edited to `v1.0.13`, the error asserted to name `1.0.14`, the "equal version" fixture `v1.0.14`). After `prepare vX.Y.Z` those literals match nothing (the `sed` does nothing, `git commit` finds nothing to commit and the file exits 1 under `set -e` without a FAIL line), so the release PR's CI is red and `publish`'s clean-clone suite run refuses the release. Root cause (Phase 1): the fixture's current version is written as a literal instead of read from the scratch repository's `plugin.json`. It breaks the plan's own goal that nothing in the tests follows releases. Needed: derive the skewed, equal and lower versions from the fixture's plugin version, and add a case that runs `prepare` twice in succession (for example `v99.0.0` then `v99.0.1`) and runs the test file against the result.
- F2 — blocking — `/codeo:implement`'s. `docs/release-checklist.md` step 6 says `SHA256SUMS` "is the interface `codeo update` verifies the files it downloads against". `codeo update` does not read it; it checks only a non-empty file and a `#!` or `.` first byte. A page must describe what the system does: say the file is published with each release for verifying the downloaded files, and leave `codeo update` out.
- F3 — non-blocking — `tools/release.sh:244,251`: `CODEO_RELEASE_TEST_CMD` and `CODEO_RELEASE_RAW_BASE` are honoured by a real `publish` with no notice, so an exported `CODEO_RELEASE_TEST_CMD=true` silently skips the suite gate the checklist promises. Print a `release:` line naming any override in effect.
- F4 — non-blocking — `docs/release-checklist.md` step 7 says `publish` refuses when the suite does not end `all cases passed`; the code checks the command's exit status (`tools/release.sh:244-245`).
- F5 — non-blocking — `docs/release-checklist.md` step 6: `CODEO_VERSION` is only in `codeo` and `.TH` only in `codeo.1`; the sentence reads as if both were in both.
- F6 — non-blocking — `tools/release.sh:285-287`: a failed `curl` is reported as "does not match SHA256SUMS" and the message does not say where the kept clone is.
- F7 — non-blocking — `tools/release.sh:183`: `grep -q -- '--stamp' scripts/containers.sh` matches the string anywhere (a comment is enough); its test pins that.
- F8 — non-blocking — `tools/release.sh:115-116`: the `sed` edits of `plugin.json` and `config.json` match the key at any depth; the read-back checks only `.version` and `.plugin.ref`.
- F9 — non-blocking — `docs/release-checklist.md` step 6 says the default date is the day the pull request opens; that holds only when it is opened the same UTC day.
- F10 — non-blocking — `tests/release.test.sh:141-146` (`refuses_dirty_tree`) does not check the tree is left as found.

Deferred minor findings from `implement.md` are recorded there and not repeated; none turned blocking.

**Routing.** Two blocking findings, both the implementer's: the code does what the plan says, but the plan's tests were written against today's version and the checklist sentence carries the plan's Q2 wording; neither needs a design change. No `/codeo:issue` was filed in this pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-02 — graded round 1: build and suite pass; back to implement (F1, F2) · cost: codeo 1.0.14 · 7m · opus-5-5 384k in + 2.9M cached / 15k out · sonnet-5-5 302k in + 1.6M cached / 5k out

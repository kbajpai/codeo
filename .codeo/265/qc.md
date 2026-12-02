# Issue #265 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 |
| Branch | `feat/265-add-release-script-that-bumps` |
| Updated | 2026-12-02 |

## Where this stands

Round 5, done: clear, forward to `/codeo:close`. Round 4's F22 is fixed: the build passes, the whole `shell` suite passes, and the release tests pass on a copy cut by `prepare v1.0.15` with a later schema-less fragment. All three acceptance criteria are met. Four non-blocking findings are recorded (F25, a test that no longer proves numeric version ordering, is worth fixing before the pull request). Nothing is open as a question.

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

### Round 2 — 2026-12-02

Graded base: 91240f96ec673f35331f3c3a67d016e929b3f1b7

Graded head: `06f65c7` (round 2 of `implement.md`, fixes in `e4755f3`).

**What ran**
- Role check `bash .devcontainer/scripts/role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #265 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0); no `also changed on` lines, no `Behind:`.
- `overlap.sh 265`: nothing, exit 0. `overlap.sh --outside 265`: nothing, exit 0.
- `git diff origin/main...HEAD --stat`: 12 files, 1670 insertions, 37 deletions; code and docs: `tools/release.sh` (+347), `tests/release.test.sh` (+709), `docs/release-checklist.md`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tests/install.test.sh` (2 lines).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/265/*`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tools/release.sh`); no `deploy=` line (no shared environment configured).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh` ended `all cases passed`, `suite rc=0` (the whole suite, not a filtered run).
- Reproduction of round 1's F1, repeated on `HEAD` in a scratch copy of the tracked files (a throwaway repository with a bare local `origin`; nothing on GitHub touched): `bash tools/release.sh prepare v1.0.15` exited 0 (`release: prepared v1.0.15`), the result committed, `plugin.json` read `1.0.15`, then `bash tests/release.test.sh` ended `all cases passed` with exit 0 and no `FAIL` line, and `sha256sum -c SHA256SUMS` reported `OK` for all seven covered files.
- No invariants file, no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules`: exit 3), no wiki module, no environment (`$ENV_RESOURCE` empty), so no `#### Environment` block.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A release run produces the tag, `SHA256SUMS` and the `plugin.ref` bump in one PR. | met — `prepare` writes `SHA256SUMS` and the `plugin.ref` bump into the release PR and `publish` tags the merged commit; the release now passes its own suite (round 1's F1 is fixed). The tag cannot sit inside a pull request, which plan.md Q1 settled with the engineer. See F11 for a gap in which commit `publish` tags | `tests/release.test.sh` cases `prepare_moves_the_versions`, `prepare_writes_verifiable_sums`, `publish_tags_and_releases`, `prepare_can_cut_the_next_release`, `release_tests_survive_a_release`; the v1.0.15 reproduction above |
| `SHA256SUMS` verifies against the released files. | met | `tests/release.test.sh` cases `prepare_writes_verifiable_sums`, `sums_are_written_after_the_render`, `publish_refuses_stale_sums`, `publish_detects_a_published_file_that_differs`, `publish_detects_a_release_asset_that_differs`; `sha256sum -c SHA256SUMS` in the reproduction above |
| It refuses when the version and `plugin.ref` disagree. | met | `tests/release.test.sh` cases `refuses_pin_disagreeing_with_version` (prepare) and `publish_refuses_pin_disagreement` (publish); `check_agreement` in `tools/release.sh` |

**Documentation check.** `docs/release-checklist.md` and `CONTRIBUTING.md` describe `prepare` and `publish` as the script does, with one exception that is a finding (F11, the "merged release commit" wording). Round 1's F2 is gone: the checklist no longer says `codeo update` verifies `SHA256SUMS` (`grep -n 'codeo update' docs/release-checklist.md CONTRIBUTING.md` prints nothing). `README.md` and `docs/updating.md` are untouched, as plan.md Q7 requires. No page speaks of the issue instead of the system.

**Independent review** (opus, given the acceptance criteria and the diff only). Its verdict, in plain text: ready to merge with fixes; no Critical, two Important, four Minor findings. It confirmed round 1's two blocking findings fixed by running the release tests in a scratch copy after a simulated `prepare v1.0.15`. I checked its two Important findings against the code myself: `tools/release.sh:226-231` sets `sha=$tip` when `--commit` is absent and `check_sums` and the suite run only on that tip, while `tools/release.sh:11` and `docs/release-checklist.md:145` say the merged release commit (F11 holds); `tests/release.test.sh:401` is a `sed | grep -m1` pipeline under `set -euo pipefail` (F12 holds as a shape; I did not reproduce the exit 141 in 300 quiet runs, the reviewer reproduced it under load at 1 in 600 and once in a parallel run).

**Findings**
- F1 (blocking in round 1) — fixed by `e4755f3`; re-verified above.
- F2 (blocking in round 1) — fixed by `e4755f3`; re-verified above.
- F3-F6, F9, F10 (round 1, non-blocking) — fixed by `e4755f3`; F7 and F8 stay deferred and non-blocking.
- F11 — blocking — `/codeo:implement`'s. `publish` without `--commit` tags `origin/<base>`'s tip (`tools/release.sh:226-231`) and never checks that it is the commit that introduced `vX.Y.Z`. If any other pull request merges after the release pull request and before `publish`, that later commit is tagged: it passes every check while the covered files and versions are unchanged, and the tag then carries code the `CHANGELOG.md` section does not describe, on a tag the script never moves. The script header (`tools/release.sh:11`) and the checklist (`docs/release-checklist.md:145`) say "the merged release commit", which is untrue as coded. The existing case `publish_commit_option_tags_the_release_commit` passes only because its later commit changes a covered file and so makes `SHA256SUMS` stale. Needed: with no `--commit`, refuse when the tip is not the commit that set the version to `vX.Y.Z` (naming `--commit`), or word the header and checklist as "the tip of `origin/main`" and say the merge-to-tag window must stay empty; a test with a later commit that touches no covered file either way. Which of the two is for the implementer to choose; no plan change is needed (plan.md Q1 settled the two subcommands, not this detail).
- F12 — non-blocking — `/codeo:implement`'s. `tests/release.test.sh:401`: `sed -n '/^cmd_update()/,/^}/p' … | grep -m1 …` can end `sed` with SIGPIPE under `pipefail`, and the file then exits 141 with no output; `publish` runs the whole suite, so it can refuse a release at random (reviewer: 1 in 600 under load). Drop `-m1` for `head -n 1` after a pipeline that cannot fail, or use one `awk`. Folding it into the F11 round costs nothing.
- F13 — non-blocking — `tests/release.test.sh:505`: `grep -m1 '^## v1' CHANGELOG.md` finds the first `## v1` heading, not the section below the new one, so the test stops proving the notes end at the next heading once the changelog holds older sections or releases reach v2.
- F14 — non-blocking — `tools/release.sh:86-89`: a missing template or rendered file makes the `sed … | head -n 1` read fail under `pipefail` and `set -e`, so the script exits 2 with only sed's own message, against the exit-code contract at `tools/release.sh:17` (1 for a refusal, 2 for usage).
- F15 — non-blocking — `prepare` does not check that `release/vX.Y.Z` was cut from `origin/<base>`; the checklist says to cut it there and only the pull request diff would show otherwise.
- F7 (carried, non-blocking): `tools/release.sh:183` `grep -q -- '--stamp'` matches the text anywhere in `scripts/containers.sh`.

Deferred minor findings from `implement.md` are recorded there and not repeated.

**Routing.** One blocking finding, the implementer's: the code differs from what the script's header and the checklist say, and the plan did not fix which way. F12-F15 are non-blocking and may ride the same round. `changelog.d/256.md`'s `Config schema: none` is recorded under `## Notes`; no `/codeo:issue` was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-02

Graded base: 3e451395ce59c30d20e7c98c7c4b0f4f1211d7cc

Behind: merged 1 commit(s) from origin/main before grading

Graded head: `b5de7ce` (round 3 of `implement.md`, fixes in `d692e4a`, `43ef8f7`, `c430ca9`, merged with `origin/main`).

**What ran**
- Role check `bash .devcontainer/scripts/role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #265 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, `sync-main: also changed on main: CONTRIBUTING.md` (exit 0). The merged commit is #259/#270 (per-file template revision stamps, `containers.sh --stamp`, `templates/containers.manifest`, `lib/container-stamp.sh`). Re-checked against this branch: `CONTRIBUTING.md` gained a separate section, "Editing a container template", that does not touch "Cutting a release"; but `prepare`'s `--stamp` call is now live, which F16 and F17 come from.
- `overlap.sh 265`: nothing, exit 0. `overlap.sh --outside 265`: nothing, exit 0.
- `git diff origin/main...HEAD --stat`: 12 files, 1814 insertions, 37 deletions; code and docs: `tools/release.sh` (+372), `tests/release.test.sh` (+748), `docs/release-checklist.md`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tests/install.test.sh` (2 lines).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/265/*`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tools/release.sh`); no `deploy=` line (no shared environment configured).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh` (the whole suite) **failed**, `suite rc=1`: `=== FAIL: release.test.sh`, `4 failure(s)`:
  - `FAIL: prepare_moves_the_versions — numstat: want [1	1	.claude-plugin/plugin.json …` (the templates now show `2	2`);
  - `FAIL: prepare_touches_only_its_files — status: want [ D changelog.d/196.md … ?? SHA256SUMS]` (the real status also lists ` M templates/containers.manifest`);
  - `FAIL: release_tests_survive_a_release — nested rc: want [0] got [1]` and `nested last line: want [all cases passed] got [2 failure(s)]` (the same two causes, inside the nested run).
  Every other test file passed.
- Reproduction, in a scratch copy of the tracked files at `HEAD` (a throwaway repository with a bare local `origin`; nothing on GitHub touched): `bash tools/release.sh prepare v1.0.15` exited 0 (`release: containers.sh --check is green`, `release: wrote SHA256SUMS`, `release: prepared v1.0.15`); `git status` then listed ` M templates/containers.manifest`, ` M templates/containers/.devcontainer/codeo`, ` M templates/containers/.devcontainer/codeo.1` as well as the files the tests expect; `git diff --numstat` on those three: `2	2` each; `sha256sum -c SHA256SUMS`: `OK` for all seven covered files; the whole suite on that copy: `suite rc=1`, `failed: release.test.sh`, `4 failure(s)`, the same four cases.
- No invariants file, no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules`: exit 3), no wiki module, no environment (`$ENV_RESOURCE` empty), so no `#### Environment` block.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A release run produces the tag, `SHA256SUMS` and the `plugin.ref` bump in one PR. | not met — the mechanics exist and the release itself is correct (`prepare v1.0.15` ends green, `SHA256SUMS` verifies), but `publish` runs the whole suite in its clean clone (`tools/release.sh:271`) and the suite now fails on `release.test.sh`, so `publish` refuses to tag any release (F16) | the suite failure above; `tests/release.test.sh` cases `prepare_moves_the_versions`, `prepare_touches_only_its_files`, `release_tests_survive_a_release`; the v1.0.15 reproduction |
| `SHA256SUMS` verifies against the released files. | met | `sha256sum -c SHA256SUMS` in the reproduction (seven `OK`); `tests/release.test.sh` cases `prepare_writes_verifiable_sums`, `publish_refuses_stale_sums`, `publish_detects_a_published_file_that_differs`, `publish_detects_a_release_asset_that_differs` (all passed in the failing run: only the four above failed) |
| It refuses when the version and `plugin.ref` disagree. | met | `tests/release.test.sh` cases `refuses_pin_disagreement` (prepare) and `publish_refuses_pin_disagreement` (publish), both passed; `check_agreement` in `tools/release.sh` |

**Documentation check.** `docs/release-checklist.md`'s step 6 says "`prepare` changes only these", and the list omits what `prepare` now also changes: the `codeo-template:` stamp lines of the two templates and `templates/containers.manifest` (F17; the reproduction shows both). Round 2's F11 wording is now true: the script header and checklist say `publish` takes the tip, which must be the release commit, and `refuses naming --commit`. `CONTRIBUTING.md`'s "Cutting a release" holds; main's new "Editing a container template" section is consistent with it. `README.md` and `docs/updating.md` are untouched (plan.md Q7). No page speaks of the issue instead of the system.

**Independent review** (opus, given the acceptance criteria and the diff only; base `3e45139`). Its verdict, in plain text: not ready to merge; one Critical, two Important, four Minor findings. I verified the Critical one myself (the suite run and the reproduction above) and read the Important ones against the code: `release_commit` (`tools/release.sh:218-229`) returns the OLDEST commit of the newest run while the docs say a rebase merge needs `--commit <the last of them>` (F18 holds); the checklist list is incomplete (F17 holds).

**Findings**
- F1, F2 (blocking in round 1) — fixed by `e4755f3`; F11 (blocking in round 2) — fixed by `d692e4a` and `43ef8f7` (re-verified: `publish_refuses_a_tip_past_the_release_commit` and `publish_refuses_a_tip_with_a_later_version` passed in this round's run); F12-F14 (non-blocking in round 2) — fixed by `d692e4a`.
- F16 — blocking — `/codeo:implement`'s. `tests/release.test.sh:225-228` (`prepare_moves_the_versions`) asserts the templates' numstat is `1	1`, and `:240-254` (`prepare_touches_only_its_files`) asserts the exact set of changed paths; after #259's merge `prepare` runs `scripts/containers.sh --stamp` (`tools/release.sh:190-191`, written to be conditional on that command existing), which moves the `codeo-template: N` line in `templates/containers/.devcontainer/codeo` and `codeo.1` (numstat `2	2`) and rewrites `templates/containers.manifest`. The nested case fails as a knock-on. Root cause (Phase 1): the tests were written when the stamp command did not exist and pin the pre-#259 output, which round 2's plan Coordination note and the conditional `--stamp` call anticipated for the code but not for these two assertions; the code does what the plan says. Consequence: the suite is red on this branch and `publish`'s clean-clone suite run refuses every release. Needed: the two assertions accept the stamp changes (the stamp line moved and the manifest changed when `--stamp` exists, nothing when it does not, as `prepare_runs_stamp_only_when_supported` already distinguishes); the case that proves the next release can be cut keeps running against a tree with the stamps. This is not a design change, and `main` merging first makes it the implementer's, not the plan's.
- F17 — blocking — `/codeo:implement`'s. `docs/release-checklist.md` step 6, "`prepare` changes only these": the list omits the `codeo-template:` stamp lines of the two templates and `templates/containers.manifest`, which `prepare` changes through `containers.sh --stamp`; a page must describe what the system does.
- F18 — non-blocking — `/codeo:implement`'s. `tools/release.sh:218-229` and `:254-255`: with no `--commit`, a tip past the release commit is refused with `pass --commit <the oldest commit of the newest run>`, but the script header and the checklist say a rebase merge that lands several commits needs `--commit <the last of them>`; following the message on a rebase merge tags a commit that leaves out the later ones, and every check passes on it. Make the message and the docs agree (name both the first and last commit at that version, or say which is meant).
- F19 — non-blocking — `tools/release.sh` exit and output contract (`:21`, `:49`): failures after the push exit 1 with the tag public, a failing `git tag` exits 128 under `set -e`, and refusals from `changelog.sh` and `containers.sh` print no `release:` line.
- F20 — non-blocking — `tools/release.sh:247-249`: `--commit` accepts any ancestor of `origin/<base>` that carries the right version, not only the release commit; the checklist says "`--commit` names the release commit".
- F21 — non-blocking — `tools/release.sh:204`: the comment gives `publish_notes <changelog> <tag>`; the code and its caller use `<tag> <changelog>`.
- F8 (carried), F7 (carried, now moot: `scripts/containers.sh` accepts `--stamp` since #259, so the `grep` is only a guard), F15 (non-blocking; `prepare` does not check the release branch was cut from `origin/<base>`).

Deferred minor findings from `implement.md` are recorded there and not repeated.

**Routing.** Two blocking findings, both the implementer's: the code does what the plan says, but the tests and the checklist were written before #259's stamps existed. F18-F21 are non-blocking and may ride the same round (F18 is the one worth folding: it is a wrong instruction in a refusal). `changelog.d/256.md`'s `Config schema: none` stays recorded under `## Notes`; no `/codeo:issue` was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-02

Graded base: 3e451395ce59c30d20e7c98c7c4b0f4f1211d7cc

Graded head: `b8b9a22` (round 4 of `implement.md`, fix in `de4784a`).

**What ran**
- Role check `bash .devcontainer/scripts/role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #265 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0); no `also changed on` lines, no `Behind:`.
- `overlap.sh 265`: nothing, exit 0. `overlap.sh --outside 265`: nothing, exit 0.
- `git diff origin/main...HEAD --stat`: 12 files, 1900 insertions, 37 deletions; code and docs: `tools/release.sh` (+372), `tests/release.test.sh` (+752), `docs/release-checklist.md`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tests/install.test.sh` (2 lines).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/265/*`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tools/release.sh`); no `deploy=` line (no shared environment configured).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh` (the whole suite) ended `all cases passed`, `suite rc=0`.
- Reproduction in a scratch copy of the tracked files at `HEAD` (a throwaway repository with a bare local `origin`; nothing on GitHub touched): `bash tools/release.sh prepare v1.0.15` exited 0 (`release: prepared v1.0.15`); `git status` listed the plugin version, `plugin.ref`, both templates and their rendered copies, `CHANGELOG.md`, the deleted fragments, `templates/containers.manifest` and the new `SHA256SUMS`; `sha256sum -c SHA256SUMS`: `OK` for all seven covered files; the whole suite on that released copy: `all cases passed`, `suite rc=0` (round 3's four failures are gone).
- Reproduction of the next release cycle, same kind of scratch copy: after `prepare v1.0.15` (the new `CHANGELOG.md` section opens `Config schema: none`, taken from `changelog.d/256.md` and `259.md`), the release merged to the scratch `main`, then a later change adding an ordinary fragment `changelog.d/300.md` (`Shared state:` and `Safe to bump mid-workflow:` lines and a bullet, no `Config schema:` line, the form `changelog.d/265.md` has), `bash tools/release.sh prepare v1.1.0` exited 1 with `changelog: cannot read Config schema from CHANGELOG.md; say it in a fragment`. `tests/release.test.sh` copies the real `changelog.d` and `CHANGELOG.md` into every scratch repository (`new_release_repo`, `tests/release.test.sh:60-80`) and adds its own schema-naming fragment only when `changelog.d` holds none; with `300.md` present it adds nothing, so every `prepare` case there runs `assemble` against a section that says `none` and fails (the reviewer reproduced the file failing: `accepts_pin_agreeing_with_version — rc: want [0] got [1]`, `prepare_can_cut_the_next_release — rc first: want [0] got [1]`).
- No invariants file, no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules`: exit 3), no wiki module, no environment (`$ENV_RESOURCE` empty), so no `#### Environment` block.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A release run produces the tag, `SHA256SUMS` and the `plugin.ref` bump in one PR. | met — `prepare` writes `SHA256SUMS` and the `plugin.ref` bump into the release PR, `publish` tags the merged release commit and refuses a tip past it, and the suite `publish` runs passes on the tree `prepare` leaves (round 3's F16 is fixed). The tag cannot sit inside a pull request, which plan.md Q1 settled with the engineer. See F22 for what the tests do one pull request later | `tests/release.test.sh` cases `prepare_moves_the_versions`, `prepare_touches_only_its_files`, `prepare_writes_verifiable_sums`, `publish_tags_and_releases`, `publish_refuses_a_tip_past_the_release_commit`, `prepare_can_cut_the_next_release`, `release_tests_survive_a_release` (all passed in the whole-suite run); the v1.0.15 reproduction above |
| `SHA256SUMS` verifies against the released files. | met | `sha256sum -c SHA256SUMS` in the reproduction (seven `OK`); `tests/release.test.sh` cases `prepare_writes_verifiable_sums`, `publish_refuses_stale_sums`, `publish_detects_a_published_file_that_differs`, `publish_detects_a_release_asset_that_differs` |
| It refuses when the version and `plugin.ref` disagree. | met | `tests/release.test.sh` cases `refuses_pin_disagreement` (prepare) and `publish_refuses_pin_disagreement` (publish); `check_agreement` in `tools/release.sh` |

**Documentation check.** `docs/release-checklist.md` step 6 now lists the stamp lines and `templates/containers.manifest` that `prepare` changes (round 3's F17), and its `publish` paragraph, the script header and the refusal message agree on which commit is tagged (round 3's F18); I read each against `tools/release.sh` and the reproduction. `CONTRIBUTING.md`'s "Cutting a release" holds and main's "Editing a container template" section is consistent with it. `README.md` and `docs/updating.md` are untouched (plan.md Q7). The round's added documentation lines contain no "now", "no longer" or issue numbers. One wording gap remains (F23).

**Independent review** (opus, given the acceptance criteria and the diff only; base `3e45139`). Its verdict, in plain text: ready to merge with fixes; no Critical, one Important, seven Minor findings. It confirmed the release works with the template stamps (a copy cut v1.1.0, `--stamp` raised both stamps and the manifest, `--check` was green, the sums verified). I reproduced its Important finding myself (above).

**Findings**
- F16, F17 (blocking in round 3) — fixed by `de4784a`; F18, F21 (non-blocking in round 3) — fixed by `de4784a`; re-verified above (whole suite passes, also on the released copy).
- F22 — blocking — `/codeo:implement`'s. `tests/release.test.sh:72-77` (`new_release_repo`): the fixture adds its schema-naming fragment `changelog.d/9000.md` only when `changelog.d` holds no numbered fragment. The first release cut from this tree writes `Config schema: none` into `CHANGELOG.md` (`changelog.d/256.md` and `259.md` say `none`, which `tools/changelog.sh` takes verbatim), and any later pull request that adds a fragment without a `Config schema:` line then leaves every `prepare` case failing, so `bash tests/run.sh` and `publish`'s clean-clone suite stay red on `main` until a schema is written into a fragment. Root cause (Phase 1): the fixture's condition keys on "no fragment exists", but what `assemble` needs is "some fragment names a schema, or the section above names a readable one"; round 2's fix covered only the state right after a release, which is the state `release_tests_survive_a_release` tests. It breaks the plan's own goal that nothing in the tests follows releases (round 1's F1). Needed: add the fixture's fragment whenever no fragment in the copy names a `Config schema:`, and a case that holds the state (a fragment without a schema line over a section that says `none`).
- F23 — non-blocking — `docs/release-checklist.md` step 6 says to run `git diff`, commit, push and open the pull request, but `SHA256SUMS` is a new untracked file on the first release (this branch does not commit it): `git diff` does not show it and `git commit -a` leaves it out, so `publish` refuses ("no SHA256SUMS") and the release costs a merge round. Say to add it (`git add -A`, with the new file named).
- F24 — non-blocking — the checklist does not say what to do when the release pull request merges on top of a `main` that changed a covered file, which leaves the merged `SHA256SUMS` stale and `publish` refusing (no tag exists): a follow-up pull request, then `publish --commit <that tip>`.
- F19, F20 (carried, non-blocking): exit codes and `release:` lines after the push and in `write_sums`, `git tag`, `git clone` failures (the reviewer adds that `prepare` passes about 30 `containers:` lines through to stdout against the header's "one `release:` line each"); `--commit` accepts any ancestor with the version, against "`--commit` names the release commit".
- F7, F8, F15 (carried, non-blocking).

Deferred minor findings from `implement.md` are recorded there and not repeated.

**Routing.** One blocking finding, the implementer's: the fixture was fixed for the state right after a release, not for the next pull request; the code does what the plan says and no design change is needed. F23 and F24 are doc wording that can ride the same round. The `changelog.d/256.md` and `259.md` `Config schema: none` values (other issues' fragments, already on `main`) are what trigger F22; they stay recorded under `## Notes` for `/codeo:triage`, and no `/codeo:issue` was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-02

Graded base: 3e451395ce59c30d20e7c98c7c4b0f4f1211d7cc

Graded head: `afb80b5` (round 5 of `implement.md`, fix in `5230064`..`82502da`).

**What ran**
- Role check `bash .devcontainer/scripts/role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #265 as kbajpai`.
- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0); no `also changed on` lines, no `Behind:`.
- `overlap.sh 265`: nothing, exit 0. `overlap.sh --outside 265`: nothing, exit 0.
- `git diff origin/main...HEAD --stat`: 12 files, 1999 insertions, 36 deletions; code and docs: `tools/release.sh` (+372), `tests/release.test.sh` (+764), `docs/release-checklist.md`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tests/install.test.sh` (2 lines).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/265/*`, `CONTRIBUTING.md`, `changelog.d/265.md`, `tools/release.sh`); no `deploy=` line (no shared environment configured).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh` (the whole suite) ended `all cases passed`, `suite rc=0`.
- Reproduction of F22, in a scratch copy of the tracked files at `HEAD` (throwaway repository with a bare local `origin`; nothing on GitHub touched): `bash tools/release.sh prepare v1.0.15 --date 2026-12-02` exited 0; `sha256sum -c SHA256SUMS`: `OK` for all seven covered files; the new section opens `Config schema: none`. After merging it to the scratch `main` and adding an ordinary fragment `changelog.d/300.md` (no `Config schema:` line), `bash tests/release.test.sh` ended `all cases passed`, rc 0. Round 4's same step failed there.
- No invariants file, no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules`: exit 3), no wiki module, no environment (`$ENV_RESOURCE` empty), so no `#### Environment` block.

**Acceptance criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| A release run produces the tag, `SHA256SUMS` and the `plugin.ref` bump in one PR. | met — `prepare` writes `SHA256SUMS` and the `plugin.ref` bump into the release PR and `publish` tags the merged release commit; the release tests and the suite `publish` runs now pass on the tree `prepare` leaves, and one pull request later with a schema-less fragment (F22 fixed). The tag cannot sit inside a pull request, which plan.md Q1 settled with the engineer | `tests/release.test.sh` cases `prepare_moves_the_versions`, `prepare_writes_verifiable_sums`, `publish_tags_and_releases`, `prepare_can_cut_the_next_release`, `prepare_survives_a_schema_less_fragment_over_a_none_section`, `release_tests_survive_a_release` (all passed in the whole-suite run); the reproduction above |
| `SHA256SUMS` verifies against the released files. | met | `sha256sum -c SHA256SUMS` in the reproduction (seven `OK`); `tests/release.test.sh` cases `prepare_writes_verifiable_sums`, `publish_refuses_stale_sums`, `publish_detects_a_published_file_that_differs`, `publish_detects_a_release_asset_that_differs` |
| It refuses when the version and `plugin.ref` disagree. | met | `tests/release.test.sh` cases `refuses_pin_disagreement` (prepare) and `publish_refuses_pin_disagreement` (publish); `check_agreement` in `tools/release.sh` |

**Documentation check.** `docs/release-checklist.md` step 6 now has the `git add -A` commit block and says why the first release needs it (F23 fixed); step 7 says how to recover a stale `SHA256SUMS` with `publish --commit <tip>` (F24 fixed), the regeneration command being the one `write_sums` runs (`tools/release.sh:138`). The added lines contain no "now", "no longer" or issue numbers. One gap remains (F26). `README.md` and `docs/updating.md` are untouched (plan.md Q7).

**Independent review** (opus, given the acceptance criteria and the diff only; base `3e45139`). Its verdict, in plain text: ready to merge with fixes; no Critical, one Important, three Minor findings. It reran `release.test.sh` (`all cases passed`) and the post-release simulation with a schema-less fragment (passed), confirming F22. I checked its Important finding myself (F25 below).

**Findings**
- F22 (blocking in round 4) — fixed by `5230064`; re-verified above. F23, F24 (non-blocking in round 4) — fixed by `c8b5fd8` and `82502da`.
- F25 — non-blocking — `/codeo:implement`'s. `tests/install.test.sh:236-239` (`t_latest_is_highest_release`): the change replaced the highest stub `v1.0.15` with `v99.0.0`, and `v99.0.0` also sorts highest as text, so the test no longer proves that `install.sh:186` compares versions numerically (`v1.0.15` sorts below `v1.0.9` as text, which is what the original stub exercised). The reviewer's check: with `sort -t. -k1.2,1n …` replaced by a plain `sort` in a copy, the changed test passes where the base version fails (`install: release v1.0.9`). Needed: a stub that only numeric ordering puts on top and that no release will use, such as `v1.0.90` or `v1.10.0` beside `v1.0.9`, with `tests/release.test.sh:758` (below) adjusted to match. Non-blocking because no product behaviour is wrong; it is a coverage loss this diff introduced, and the engineer may prefer to fix it before the pull request.
- F26 — non-blocking — `docs/release-checklist.md` step 6's list of `prepare` refusals leaves out the ones `tools/changelog.sh assemble` makes (no fragments, fragments that disagree on the schema, a newest `Config schema:` it cannot read); `prepare` then restores the tree. The first release is the one that meets it, since `changelog.d/256.md` and `259.md` say `Config schema: none` (recorded under `## Notes`).
- F27 — non-blocking — `tests/release.test.sh:758` fails whenever `tests/install.test.sh` contains `v1.0.15`; a later legitimate test could name that release as a fixed old one. It guards a stub name, not behaviour.
- F28 — non-blocking — `tests/release.test.sh:435`'s comment says the nested run "takes about a minute"; the whole file took 6m24s on the reviewer's 8 CPUs.
- F19, F20, F7, F8, F15 (carried, non-blocking).

Deferred minor findings from `implement.md` are recorded there and not repeated.

**Routing.** No blocking finding. The code does what the plan says and every criterion is met; F25 to F28 are non-blocking test and wording polish (F25 the only one with a behavioural weight) and on their own do not send the change back. The `changelog.d/256.md` and `259.md` `Config schema: none` values stay under `## Notes` for `/codeo:triage`; no `/codeo:issue` was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-02 — graded round 1: build and suite pass; back to implement (F1, F2) · cost: codeo 1.0.14 · 7m · opus-5-5 384k in + 2.9M cached / 15k out · sonnet-5-5 302k in + 1.6M cached / 5k out
- 2026-12-02 — graded round 2: build and suite pass; back to implement (F11) · cost: codeo 1.0.14 · 13m · opus-5-5 209k in + 3.6M cached / 21k out · sonnet-5-5 107k in + 406k cached / 2k out
- 2026-12-02 — graded round 3: build passes, suite fails (release.test.sh, 4 failures after #259 merged); back to implement (F16, F17) · cost: codeo 1.0.14 · 12m · opus-5-5 299k in + 3.3M cached / 24k out · sonnet-5-5 198k in + 1.5M cached / 3k out
- 2026-12-02 — graded round 4: build and suite pass; back to implement (F22) · cost: codeo 1.0.14 · 10m · opus-5-5 376k in + 3.6M cached / 27k out · sonnet-5-5 29k in + 819k cached / 4k out
- 2026-12-02 — graded round 5: build and suite pass; clear, forward to close (F25-F28 non-blocking) · cost: codeo 1.0.14 · 14m · opus-5-5 226k in + 3.8M cached / 27k out · sonnet-5-5 135k in + 813k cached / 2k out

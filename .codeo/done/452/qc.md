# Issue #452 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 |
| Branch | `fix/452-stop-install-sh-replacing-another` |
| Updated | 2026-12-18 |

## Where this stands

Round 4 is written: the build passes, the whole suite shows only the pre-existing `review.test.sh` failure (plus one `cmd-mode.test.sh` failure that did not repeat), every earlier blocking finding is fixed, and the independent review found nothing blocking. The change is clear. Next: `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-18 — the full suite has one failing file, `review.test.sh`, which also fails on a clean `origin/main` checkout; it is not this change's (qc-02) and is recorded once here, not as a finding.

## Outcome

### Round 1 — 2026-12-18

Graded base: 289d3e41192ae99e9655d57054401399a56269e4
Behind: merged 1 commit(s) from origin/main before grading

Sync: `sync-main.sh --abort-on-conflict` exited 0 after merging `origin/main` (merge commit `c838e1e`; no `also changed on main:` lines). `overlap.sh 452` printed nothing (exit 0); `overlap.sh --outside 452` printed nothing (exit 0), so the branch stays inside its footprint.

Scope, from `scope.sh origin/main HEAD` (exit 0):

```
scope: suite shell needed for unclassified paths:
  .codeo/452/implement.md … README.md, changelog.d/452.md, install.sh
suite.shell=true
```

No environment is configured (`.environment.resource` unset), so step 9 does not apply; no invariants file and no overlay rules (`overlay.sh qc invariants-extra` and `wiki-rules` exit 3).

**Build.** The `shell` suite's `build` is `true`; it exited 0.

**Suite.** `bash tests/run.sh` (whole suite, no filter) exited 1: one failing file, `review.test.sh`, case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`); every other file passed. The same case fails on a clean `origin/main` checkout, and this branch changes no file the review tests cover, so it is pre-existing. The independent reviewer also ran `bash tests/run.sh install`: `all cases passed`.

#### Criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A plain and a `--cli-only` run do not overwrite a project launcher silently, with a test | `t_launcher_foreign_is_refused` (plain, `--cli-only`, `--version`; asserts exit 1, launcher bytes unchanged, no curl/git/claude calls), `install.sh` `cli_guard_launcher` | met |
| 2 | A second run at the same release prints no set-up hint | `t_cli_upgrade_prints_no_setup_hint`, `t_cli_deleted_man_page_prints_the_hint_again`, `existed[]` in `install_cli` | met |
| 3 | F5 names `--plugin-only`; G4 does not recommend `--cli-only` when curl is missing | `cli_blocked` in the head, the cli-missing-curl scenario and its pin | met |
| 4 | Every statement in `--help`, `installing.md`, `updating.md` matches a real run; transcripts name their release | F1 and F3 below: the G5 message and `updating.md` line 9 say something untrue | not met |
| 5 | The transcript test fails on unexpected stderr; the README's plain command is run as written | `t_readme_install_command_runs` (asserts exit 0, empty stderr, a done or nothing-changed line) | met |
| 6 | Each leftover is fixed or recorded with its reason | G5 is fixed only for a run that holds no token (F2 below); the others F4 F5 F6 G4 H2 H3 H4 H5/J2 J1 J4 are fixed, already true on `main` and pinned, or closed by wording as the plan decided | not met |

#### Documentation

The five pages named by the plan changed (`docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `README.md`), each says the same thing about the guard, the links resolve, and the Mermaid chart shows the guard before the release lookup. The new sentences contain no issue number, "now" or "no longer". Two statements are untrue (F1, F3).

#### Review

Independent review by Claude (opus), `QC review:` dispatch. It found no Critical issues and verified the guard placement, detection rule against the real v1.0.9 to v1.3.0 launchers and rendered adopted launchers, the rollback design, F4, G4 and H3. Findings, each checked against the code before it was recorded:

- **F1 — blocking, `/codeo:implement`'s.** The G5 message (`install.sh:593`) says "releases before v1.0.12 do not ship the codeo command". That is false for v1.0.8 to v1.0.11: `git cat-file` shows `.devcontainer/codeo` present in each and only `.devcontainer/codeo-host.sh` missing. It also fires on a 404 of any required file in any release (the test pins it for v1.1.1). The wording is repeated in `docs/installing.md`, `docs/updating.md`, `changelog.d/452.md` and `tests/install.test.sh:2204`. Cause: the message states a cause (no command) where the fact is the missing file; the plan's wording came from the issue, so the code does what the plan says but the statement is wrong. The plan did not pin the sentence, so this is the implementer's to reword (for example, installing the `codeo` command needs `<file>`, which `<tag>` does not publish), with the pages, changelog and test following.
- **F2 — blocking, `/codeo:implement`'s.** With a token held, a run of `--version` before v1.1.0 dies at the `SHA256SUMS` 404 (`cli_fetch_sums`, `install.sh:541-546`) before it reaches the G5 message. In the default mode `gh auth token` usually supplies a token, so the user the issue describes still gets no reason. The plan's G5 task is to explain a plain `--version` before v1.0.12; the code does so only without a token. Fix by giving the G5 explanation for a tag below v1.0.12 before the sums are fetched, or, if the engineer prefers, by recording the token case in the issue's `Out of Scope` with its reason (an engineer decision, not mine).
- **F3 — blocking, `/codeo:implement`'s.** `docs/updating.md` line 9 still says the set-up line is "printed after the man page or a completion is written". After F4 it prints only when one is written for the first time (`t_cli_upgrade_prints_no_setup_hint`); `docs/installing.md` says so correctly. No test pins `updating.md`.
- F4 — non-blocking. `cli_blocked` (`install.sh:228`) ignores the hash tool, so with `jq` missing and no `sha256sum` or `shasum` the advice names `--cli-only`, which then fails from v1.1.0 on.
- F5 — non-blocking. A dangling symbolic link at the command path is refused as "not codeo's own command" without saying it is broken.
- F6 — non-blocking. A rollback after a failed move leaves the directories `mkdir -p` created, while the run says "nothing changed" (predates the diff, reachable through the new path).
- F7 — non-blocking. The partial-failure message reads "`codeo.1 are new`" for one file (`install.sh:764`).
- F8 — non-blocking. `changelog.d/452.md` says the hint prints "only when it writes a file for the first time"; it should say the man page or a completion.
- Previously deferred minors (symbolic link to a directory at a destination, header comment and `tests/install.test.sh` line 10 wording, the long help line, missing rollback tests for a symlink or a new destination, no `--version v1.0.5` test) stay non-blocking and are listed in `implement.md`.
- Plan deviation, carried from `implement.md`: the plan's "only codename line is `# upd_codename=codeo`" case is not refused under the Q1 rule when the URL is `kbajpai/codeo`; the test uses an `acme/codeo` URL. This follows the engineer's stated rule and is not a finding.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-18

Graded base: 289d3e41192ae99e9655d57054401399a56269e4

Sync: `sync-main.sh --abort-on-conflict` exited 0, the branch already contained `origin/main` (no `Behind:` line). `overlap.sh 452` printed nothing (exit 0); `overlap.sh --outside 452` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0 with `suite.shell=true`. Graded tree: `cb911e8` (round 2 of `implement.md`: `9e92886`, `0363ef8`).

**Build.** The `shell` suite's `build` is `true`; it exited 0.

**Suite.** `bash tests/run.sh` (whole suite) exited 1: one failing file, `review.test.sh`, case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`); every other file passed. It is the same pre-existing failure as round 1, which also fails on a clean `origin/main` and which this branch does not touch. The independent reviewer also ran `bash tests/run.sh install`: `all cases passed`, and ran the head `install.sh` against GitHub in scratch homes: a fresh v1.3.0 install matched the `docs/installing.md` transcript, a second run printed `nothing changed` with no hint, `--version v1.0.11` was refused with the predates message (exit 1), and a launcher rendered from the container template was refused by plain and `--cli-only` runs with the file byte-identical.

#### Criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A plain and a `--cli-only` run do not overwrite a project launcher silently, with a test | `t_launcher_foreign_is_refused`; the reviewer's real run with a rendered launcher | met |
| 2 | A second run at the same release prints no set-up hint | `t_cli_upgrade_prints_no_setup_hint`; the reviewer's real second run | met |
| 3 | F5 names `--plugin-only`; G4 does not recommend `--cli-only` when curl is missing | `cli_blocked`, the cli-missing-curl scenario and its pin | met |
| 4 | Every statement in `--help`, `installing.md`, `updating.md` matches a real run; transcripts name their release | the transcripts match real v1.3.0 runs (reviewer's run); `docs/installing.md` line 49 still says the hint prints "when it wrote the man page or a completion" (F9) | not met |
| 5 | The transcript test fails on unexpected stderr; the README's plain command is run as written | `t_readme_install_command_runs`, `t_installing_transcript_lists_files_in_install_order` (both assert empty stderr) | met |
| 6 | Each leftover is fixed or recorded with its reason | G5 now refuses a `vN.N.N` tag below v1.0.12 before any file or `SHA256SUMS` is fetched (`t_cli_old_release_refused_up_front_with_a_token`); the rest as in round 1 | met |

#### Documentation

The changed lines carry no issue number, "now" or "no longer". Facts about past releases were checked against the tags: `codeo-host.sh` first appears in v1.0.12, `SHA256SUMS` in v1.1.0, and codeo's own launcher from v1.0.8 on holds `raw.githubusercontent.com/kbajpai/codeo/` while the rendered template never does. One sentence is untrue after the change (F9).

#### Review

Independent review by Claude (opus), `QC review:` dispatch: no Critical or Important findings, verdict "ready to merge" with minors; it re-verified the guard against every release tag, the rollback, the up-front refusal and `--plugin-only`. Round 1's findings:

- F1 (blocking in round 1) — fixed by `9e92886` and `0363ef8`: the G5 message and every page that quoted it now state the true fact (the release publishes no `codeo-host.sh`).
- F2 (blocking in round 1) — fixed by `9e92886`: the refusal comes before the `SHA256SUMS` fetch, so a held token reaches it.
- F3 (blocking in round 1) — fixed by `9e92886`: `docs/updating.md` says the hint prints on first writes, pinned by `t_updating_says_when_the_setup_line_prints`.
- F8 (non-blocking in round 1) — fixed by `9e92886`.

New findings, each checked against the code:

- **F9 — blocking, `/codeo:implement`'s.** `docs/installing.md` line 49 says that "when it wrote the man page or a completion it prints one line pointing at the shell setup". After the F4 fix an upgrade that rewrites them prints nothing (`t_cli_upgrade_prints_no_setup_hint`), and line 177 of the same page and `docs/updating.md` line 9 already say "for the first time". The code does what the plan says; the page was missed when the F4 wording was fixed, and no pin covers line 49. The fix is one clause ("for the first time") and a pin that fails on the old wording.
- F10 — non-blocking. The up-front refusal (`install.sh:586`, in `cli_stage`) comes after `resolve_release`, so `git ls-remote` runs and `install: release v1.0.11` prints before it; no file is downloaded. "Before anything is fetched" (`docs/installing.md` line 138, `docs/updating.md` line 24, the changelog) is true of files, loose of the release lookup, and a `~/codeo` git checkout would win over the predates message. Wording, or move the check ahead of `ls-remote` when `--version` is given.
- F11 — non-blocking. A dangling symbolic link at `~/.local/bin/codeo` is refused as "not codeo's own command" without saying it is broken (earlier F5).
- F12 — non-blocking. The `--scope project` refusal's closing line says to install the tools "with your system's package manager" when `claude` is the only thing missing.
- F13 — non-blocking. `t_plugin_only_ignores_a_foreign_launcher` asserts no exit code, and the rollback-failure message is described in the changelog and chart but not in `docs/installing.md`'s list of messages.
- Round 1's F4 to F7 and the deferred minors in `implement.md` stay non-blocking.
- Pre-existing and out of scope, noted by the reviewer: a downgrade leaves newer files beside the older command; the CLI half runs before the plugin half; the refusal echoes the foreign file's codename text unsanitised.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-18

Graded base: b9dffa6b04fc0c2569352f27337afafa653bdf90

Sync: `sync-main.sh --abort-on-conflict` exited 0, the branch already contained `origin/main` (no `Behind:` line). `overlap.sh 452` and `overlap.sh --outside 452` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0 with `suite.shell=true`. Graded tree: `96b9f39` (round 3 of `implement.md`: `06797ca`).

**Build.** The `shell` suite's `build` is `true`; it exited 0.

**Suite.** `bash tests/run.sh` (whole suite) exited 1: one failing file, `review.test.sh`, case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`); every other file passed. It is the same pre-existing failure as rounds 1 and 2, which also fails on a clean `origin/main` and which this branch does not touch. The independent reviewer also ran `bash tests/run.sh install`: `all cases passed`, and ran real installs against the published tags in scratch homes: a v1.3.0 run without `claude` matched the `docs/installing.md` transcript and its rerun printed `nothing changed - codeo command v1.3.0`; v1.0.12 and v1.0.14 printed the notes the pages describe; `--version v1.0.11` was refused with the documented line.

#### Criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A plain and a `--cli-only` run do not overwrite a project launcher silently, with a test | `t_launcher_foreign_is_refused`, `expect_nothing_touched` | met |
| 2 | A second run at the same release prints no set-up hint | `t_cli_upgrade_prints_no_setup_hint`, `t_cli_deleted_man_page_prints_the_hint_again`; the reviewer's real rerun | met |
| 3 | F5 names `--plugin-only`; G4 does not recommend `--cli-only` when curl is missing | `cli_blocked`, the cli-missing-curl scenario and its pin | met |
| 4 | Every statement in `--help`, `installing.md`, `updating.md` matches a real run; transcripts name their release | the transcripts match real runs; round 2's F9 is fixed by `06797ca` (`t_installing_describes_the_corrected_messages`) | met |
| 5 | The transcript test fails on unexpected stderr; the README's plain command is run as written | `t_readme_install_command_runs`, `t_installing_transcript_lists_files_in_install_order` (both assert empty stderr) | met |
| 6 | Each leftover is fixed or recorded with its reason | F4 F5 F6 G4 G5 H3 fixed; H2 and the stderr half of H4 already true on `main` and pinned; H5/J2 transcripts name v1.3.0 or the release they came from; J1 closed by wording; J4 chart reordered. F14 below is a regression in F6's rollback rewrite, not an unfixed leftover | met |

#### Documentation

The changed lines carry no issue number, "now" or "no longer". Facts about past releases check against the tags (`codeo-host.sh` from v1.0.12, `SHA256SUMS` from v1.1.0, codeo's own launcher holding `raw.githubusercontent.com/kbajpai/codeo/` from v1.0.8).

#### Review

Independent review by Claude (opus), `QC review:` dispatch. It found no Critical issues and one Important. Round 2's finding:

- F9 (blocking in round 2) — fixed by `06797ca`: `docs/installing.md` line 49 says the set-up line prints for first-time writes, and a pin fails on the old wording.

New findings, each checked against the code:

- **F14 — blocking, `/codeo:implement`'s.** A destination that is a symbolic link to a directory now takes the new file inside that directory while the run reports a replacement. The base removed the destination with `rm -f "$dest"` before `mv -f` (`install.sh` at `289d3e4`, line 668); the rewritten move pass (`install.sh` ~753-777) runs a bare `mv -f "${tmps[i]}" "$dest"`, and `mv` into a link to a directory moves the source inside it (confirmed with a scratch link: the file landed in the target directory and the link stayed). `install_cli` handles `-L` before its `-d` refusal (line ~722), so the "could not write … it is a directory" refusal never fires for a link to a directory, and `cli_guard_launcher` returns 0 for `-d` (a link to a directory included) so `~/.local/bin/codeo` follows the same path. The reviewer reproduced it with `~/codeo/codeo-host.sh` pointed at a directory: the run printed `was a symbolic link to <dir>; replaced by a regular file` and `wrote <dest>`, exited 0, left the link in place and a `.codeo-host.sh.XXXXXX` file in the target. The plan's rollback task kept the old replace-whatever-is-there behaviour for links (the undo already restores a link with `ln -s`), so this is the code not doing what the plan says. Fix: refuse a link whose target is a directory, as a plain directory already is, or remove the link just before its `mv`, with a test for a helper and for `~/.local/bin/codeo`.
- F15 — non-blocking. `docs/installing.md` line 49 and the test name say the `wrote` lines come "in install order", but `codeo` is moved last while the lines print with `codeo` first.
- F16 — non-blocking. `docs/installing.md` line 136 says the closing line advises `--cli-only` when `git`, `curl` and `cmp` are present; a bash older than 4.3 also sets `cli_blocked` and the run ends with "then run this again".
- F17 — non-blocking. The part-way failure message (`install.sh` ~791-795) lists stage names (`completion.bash`, a bare `codeo`) rather than the user's paths, reads "X are new" for one file, and a failed `readlink` makes the undo create a link to `?`.
- F18 — non-blocking. `t_plugin_only_ignores_a_foreign_launcher` asserts no exit code.
- F19 — non-blocking. On a PATH without `grep`, codeo's own launcher is refused as foreign (`cli_launcher_own` treats any `grep` failure as "not own"), and the prerequisite check does not name `grep`.
- Round 2's F10 to F13 and round 1's F4 to F7 stay non-blocking.
- Pre-existing and out of scope, noted by the reviewer: J1's late hash-tool check is documented, not moved; the reverse direction (an adopted project's install line overwriting codeo's command); an empty file at the command path needs `--replace-command` by design.

No issue was filed from this pass.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-18

Graded base: fd113e3431b1281304cb7e5990a41edd70cd8987

Sync: `sync-main.sh --abort-on-conflict` exited 0, the branch already contained `origin/main` (no `Behind:` line). `overlap.sh 452` and `overlap.sh --outside 452` printed nothing (exit 0). `scope.sh origin/main HEAD` exited 0 with `suite.shell=true`. Graded tree: `36274e5` (implement round 4: `d7e573e`).

**Build.** The `shell` suite's `build` is `true`; it exited 0.

**Suite.** `bash tests/run.sh` (whole suite) exited 1 with two failing files:
- `review.test.sh`, case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`): the same pre-existing failure as rounds 1 to 3, which also fails on a clean `origin/main` and which this branch does not touch.
- `cmd-mode.test.sh`, case `build_adds_the_devcontainer_metadata_label` (`unexpected note: codeo-container: building codeo-dev:codeo-tester-5 …`): new this round, not in rounds 1 to 3. Run alone with `bash tests/run.sh cmd-mode` it printed `all cases passed` on this tree, and the same command in a clean worktree of `origin/main` passed too. The branch changes `.devcontainer/README.md` and `tests/install.test.sh` only, neither of which this test reads, and the failure fell in a run that overlapped the reviewer's own test runs, so it is recorded once as a flake outside the diff (qc-02), not a finding.

The independent reviewer ran `bash tests/run.sh install readme` (`all cases passed`) and about a dozen scratch scenarios against the installer.

#### Criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A plain and a `--cli-only` run do not overwrite a project launcher silently, with a test | `t_launcher_foreign_is_refused`, `expect_nothing_touched`; the reviewer confirmed `cli_launcher_own` against every release from v1.0.8 | met |
| 2 | A second run at the same release prints no set-up hint | `t_cli_upgrade_prints_no_setup_hint`, `t_cli_deleted_man_page_prints_the_hint_again`; the reviewer's rerun | met |
| 3 | F5 names `--plugin-only`; G4 does not recommend `--cli-only` when curl is missing | `cli_blocked`, the `~/codeo` checkout message at `install.sh:440`, the cli-missing-curl pin | met |
| 4 | Every statement in `--help`, `installing.md`, `updating.md` matches a real run; transcripts name their release | the transcripts match real runs; F15 and F16 below are wording slips in edge cases, recorded non-blocking | met |
| 5 | The transcript test fails on unexpected stderr; the README's plain command is run as written | `t_readme_install_command_runs`, `t_installing_transcript_lists_files_in_install_order` | met |
| 6 | Each leftover is fixed or recorded with its reason | as in round 3; F14 below is fixed | met |

#### Documentation

The changed lines carry no issue number, "now" or "no longer" (the issue numbers in `changelog.d/452.md` follow that file's own convention). The wording slips are findings F15, F16 and F20.

#### Review

Independent review by Claude (opus), `QC review:` dispatch. It found no Critical and no Important issues, judged the change ready to merge, and listed six minors. Round 3's finding:

- F14 (blocking in round 3) — fixed by `d7e573e`: the prepare pass tests `-d` before `-L`, so a symbolic link to a directory is refused like a plain directory with nothing written. `t_cli_helper_link_to_directory_is_refused` and `t_cli_launcher_link_to_directory_is_refused` pin it, and the reviewer ran a link-to-directory scenario for the helpers and the launcher and found the refusal correct.

Findings, all non-blocking, each checked against the code:

- F15 — non-blocking (carried from round 3, reviewer's item 4). `docs/installing.md:49` says the `wrote` lines come "in install order", but `codeo` is moved last while its line prints first.
- F16 — non-blocking (carried, round 3). `docs/installing.md` line 136 leaves out that a bash older than 4.3 also ends the run with "then run this again".
- F17 — non-blocking (carried, round 3; the reviewer's item 5). The part-way failure message (`install.sh` ~772-775) names stage names, reads "are new" for one file, a link whose `ln -s` failed after the `rm` is called "new", and `docs/installing.md:177` says "A refusal changes nothing" without this case.
- F18, F19 — non-blocking (carried, round 3).
- F20 — non-blocking. `changelog.d/452.md:5` and `--help` say any other file or link at the command path is refused before the release is looked up. A plain directory or a link to a directory at that path passes `cli_guard_launcher` (`install.sh:682`) and is refused later, after the release is looked up, with `could not write … it is a directory`. Nothing is written either way; only the sentence is untrue for that case.
- F21 — non-blocking. `cli_guard_launcher` words a dangling link, or codeo's own launcher that cannot be read (mode 000), as "is not codeo's own command" and suggests `--replace-command`; for the unreadable own launcher that is untrue.
- F22 — non-blocking. A regular destination that cannot be read now stops the run at the backup (`could not back up … nothing changed`, `install.sh` ~748-752), where the base replaced it; no page mentions it.
- F23 — non-blocking. A dangling link at the man page counts as already present (`install.sh` ~721), so a first-time man page written over it, with the completions already there, prints no set-up hint.
- Round 2's F10 to F13 and round 1's F4 to F7 stay non-blocking.
- Declined by the reviewer as the engineer's decisions: refusing the whole run without `claude` for `--scope project` (Q3) and refusing a fork whose codename is `codeo` (Q1).

No issue was filed from this pass. The non-blocking findings F4 to F7 and F10 to F13 and F15 to F23 are recorded here for `/codeo:triage` to collect.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-18 — qc round 1: build passed, whole suite 1 pre-existing failure, back to implement (F1-F3) · cost: codeo 1.3.0 · 19m · opus-5-5 632k in + 4.2M cached / 26k out · sonnet-5-5 167k in + 1.1M cached / 6k out · time: model 19m13s · tools 0m01s · network 0m12s · engineer 0m00s · idle 0m00s · wall 19m26s · on linux-x86_64
- 2026-12-18 — qc round 2: build passed, whole suite 1 pre-existing failure, F1-F3 fixed, back to implement (F9) · cost: codeo 1.3.0 · 13m · opus-5-5 354k in + 4.5M cached / 27k out · sonnet-5-5 32k in + 1.3M cached / 5k out · time: model 13m12s · tools 0m02s · network 0m08s · engineer 0m00s · idle 0m00s · wall 13m22s · on linux-x86_64
- 2026-12-18 — qc round 3: build passed, whole suite 1 pre-existing failure, F9 fixed, back to implement (F14) · cost: codeo 1.3.0 · 14m · opus-5-5 432k in + 3.9M cached / 27k out · sonnet-5-5 33k in + 1.6M cached / 5k out · time: model 13m11s · tools 1m06s · network 0m10s · engineer 0m00s · idle 0m00s · wall 14m27s · on linux-x86_64
- 2026-12-18 — qc round 4: build passed, whole suite 1 pre-existing failure and 1 flake outside the diff, F14 fixed, clear · cost: codeo 1.3.0 · 24m · opus-5-5 261k in + 2.8M cached / 18k out · sonnet-5-5 169k in + 954k cached / 5k out · time: model 22m45s · tools 0m55s · network 0m00s · engineer 0m00s · idle 0m00s · wall 23m40s · on linux-x86_64

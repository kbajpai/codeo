# Issue #452 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 |
| Branch | `fix/452-stop-install-sh-replacing-another` |
| Updated | 2026-12-18 |

## Where this stands

Round 4 is done: the one blocking finding of `qc.md` round 3 (F14, a destination that is a symbolic link to a directory) is fixed and committed, the build passes, and nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-18 — round 2 checked each `qc.md` round 1 finding against the code before acting: F1, F2 and F3 all held (v1.0.8 to v1.0.11 ship `.devcontainer/codeo` and lack only `codeo-host.sh`; the `SHA256SUMS` 404 fires first when a token is held; `docs/updating.md` still said the hint prints after a write).

- 2026-12-18 — `/codeo:implement` ran every task through `superpowers:subagent-driven-development` on the configured subagent model (sonnet), one implementer and one task review each; Task 10's per-task review was folded into the final whole-branch review.

## Outcome

**Built** (10 commits, `3a77f6c`..`c45c7ec`, all pushed): Task 1 the launcher guard and `--replace-command` (`3a77f6c`); Task 2 placement with `codeo` last and a rollback (`66a1af4`); Task 3 the set-up hint only for first writes (`934be1f`); Task 4 `cli_blocked`, so `--cli-only` advice appears only where it can work, and `--scope project` without `claude` refused (`ca7a176`); Task 5 the F5 and G5 messages and the help wording (`92fbc2a`); Task 6 transcripts and fixtures at v1.3.0 and the README's commands run as written (`116c5f1`); Tasks 7, 8, 9 the pages (`8c57df8`, `20de851`, `daf3b93`); Task 10 `changelog.d/452.md` (`c45c7ec`). Files changed: `install.sh`, `tests/install.test.sh`, `docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `README.md`, `changelog.d/452.md` — all inside the plan's footprint.

**Documentation pages changed:** `docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `.devcontainer/README.md` (one sentence, to keep the merge with #403 small), `README.md`.

**Build:** the `shell` suite's build command is `true`; it exited 0. Beyond the build, each task ran `bash tests/run.sh install` (and `readme` for page tasks), the changelog test and `bash tools/shellcheck.sh`, all exit 0. The whole suite `bash tests/run.sh` has one failing file, `review.test.sh` (`run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`, exit 127 against 15), which fails the same way on a clean `origin/main` checkout; it is for `/codeo:qc` to grade.

**Deviations from the plan:**
- The plan's test for "a file whose only codename line is `# upd_codename=codeo`" is not refused when its URL is `kbajpai/codeo`: the engineer's Q1 rule counts a file with no real `^upd_codename=` line as a pre-v1.1.0 command, so the fixture gives that file an `acme/codeo` URL. A launcher with only a commented codename and the kbajpai URL is therefore replaced.
- G5's message fires on a plain 404 only; a 404 that follows a rejected token (401/403, then a public 404) keeps the token-hint message an existing test pins.
- Task 5 edited one quoted F5 line in `docs/installing.md`, and Task 3 changed `in_release`'s fixture man page so an upgrade rewrites it; both keep tests green and change nothing else.
- J1 is closed by wording, as the plan says; H2, the stderr half of H4 and F4's second-run half were already true on `main` and are pinned by tests.

**Deferred minors** (the final review triaged all as safe to defer): a symbolic link to a directory at a destination now puts the file inside that directory (the old `rm -f` before `mv` is gone, and the guard's `-d` test follows the link); the guard's details extraction (`sed | head` under pipefail, a greedy repository regex) can only drop the parenthesis; `install.sh`'s header comment and `tests/install.test.sh` line 10 do not mention the guard / still say "every missing tool"; the help line at ~L60 is long; no test for rollback of a replaced symlink or a new destination, for the completions in the failed-move test, for `--version v1.0.5`, or for the exit code of the plugin-only foreign case; the `--scope project` refusal ends with the `--cli-only` advice, which works once `--scope` is dropped but does not say so; `docs/installing.md` ~line 120 "refused the same way" is ambiguous; the usage-line and chart-guard pins are loose; `docs/updating.md` links the G5 message instead of quoting it.

**Ruling:** Task 10's per-task review was folded into the final whole-branch review, and the final review ran on sonnet (not a stronger model) because the project forbids escalating the subagent model; `/codeo:qc` reviews independently.

### Round 2 — 2026-12-18

(send-back from qc.md round 1)

**Fixed** (2 commits, `9e92886`, `0363ef8`, pushed with this dossier):
- F1: the refusal for a release before v1.0.12 no longer claims the release ships no `codeo` command; it says the release predates the host command files (`.devcontainer/codeo-host.sh` was first published in v1.0.12) and names `--plugin-only --version <tag>`. A 404 of a required file in a release at or above v1.0.12 now gives a plain `<file> is not in <tag>; nothing changed`. `docs/installing.md`, `docs/updating.md`, `changelog.d/452.md`, the README scenarios and the pins that quoted the old wording follow it.
- F2: `cli_stage` refuses a tag of the form `vN.N.N` below v1.0.12 first (`cli_tag_predates_host`, a numeric compare, no network call), so a held token no longer reaches the `SHA256SUMS` 404 before the explanation. A tag that is not of that form is not pre-judged, and `--plugin-only` runs are never refused (pinned by `t_plugin_only_old_release_not_refused_up_front`).
- F3: `docs/updating.md` says the set-up line prints when the man page or a completion is written for the first time, pinned by `t_updating_says_when_the_setup_line_prints`.
- F8: the changelog bullet names the man page or a completion, and the G5 bullet names the up-front refusal.
- Review of the fix found one more false sentence, `docs/updating.md` line 24 ("which ships no `codeo` command"), now reworded to "publishes no `codeo-host.sh`" and pinned.

**Documentation pages changed:** `docs/installing.md`, `docs/updating.md` (and `changelog.d/452.md`).

**Build:** the `shell` suite's `build` is `true`; it exited 0. Proof run by the implementer: `bash tests/run.sh install readme` ends `all cases passed`; `bash tools/shellcheck.sh` and `bash tests/changelog.test.sh` exit 0 (re-run by me on `0363ef8`).

**Deviations from the plan:** G5's rule changes from "any 404 of a required file explains the release" to "a tag below v1.0.12 is refused before anything is fetched, and a later 404 is plain"; the plan's own wording came from the issue and was untrue for v1.0.8 to v1.0.11. The up-front check applies to tags of the form `vN.N.N` only. Round 1's deviations stand.

**Left for the engineer or a later issue (non-blocking findings F4 to F7 of `qc.md` round 1):** the `--cli-only` advice ignores a missing hash tool; a dangling symbolic link at the command path gets the generic refusal; a rolled-back run leaves directories `mkdir -p` created; the partial-failure message reads "codeo.1 are new" for one file. The earlier deferred minors stand.

**Ruling:** the review of the round-2 fix commit ran on sonnet, and the final small commit `0363ef8` (one sentence, one test) was checked by me against its diff instead of a second review dispatch; if wrong, a nit in a doc sentence reaches `/codeo:qc`.

### Round 3 — 2026-12-18

(send-back from qc.md round 2)

Sync: `sync-main.sh` merged `origin/main` (1 commit, #403's home-checkout fast-forward) cleanly, and printed `also changed on main: .devcontainer/README.md`. That file is one this branch also edits; re-checked: the commit adds six lines elsewhere in it (two rows of the environment-variable table and a new subsection "Keeping the home checkout current"), and this branch's one sentence in the "One `codeo` command per machine" paragraph is intact, so the `sequenced: beside #403` answer holds with no change.

**Checked against the code before acting** (`superpowers:receiving-code-review`): F9 holds — `docs/installing.md` line 49 said a plain run prints the set-up line "when it wrote the man page or a completion", which the first-write rule makes untrue for upgrades; lines 177 of that page and 9 of `docs/updating.md` already said "for the first time". F10 to F13 are non-blocking and are left as recorded in `qc.md` round 2.

**Fixed** (1 commit, `06797ca`): `docs/installing.md` line 49 now says the line prints when the run writes the man page or a completion for the first time, and `t_installing_describes_the_corrected_messages` bans the old clause and requires the new one (red on the old page, green after).

**Documentation page changed:** `docs/installing.md`.

**Build:** the `shell` suite's `build` is `true`; it exited 0. Proof: `bash tests/run.sh install readme` ends `all cases passed`; `bash tools/shellcheck.sh` and `bash tests/changelog.test.sh` exit 0 (shellcheck re-run by me on the merged tree).

**Deviations from the plan:** none beyond rounds 1 and 2. F10 to F13 and F4 to F7 and the earlier deferred minors stay non-blocking and unfixed.

### Round 4 — 2026-12-18

(send-back from qc.md round 3)

Sync: `sync-main.sh` merged `origin/main` (1 commit) cleanly and printed no `also changed on main:` line, so nothing of this branch's work needed re-checking against it.

**Checked against the code before acting** (`superpowers:receiving-code-review`): F14 holds — the base ran `rm -f "$dest"` before `mv -f`, the placement rewrite dropped it, and `install_cli` tested `-L` before `-d`, so a destination that links to a directory took the link branch and `mv` put the temp file inside the target directory (confirmed with a scratch link). F15 to F19 are non-blocking and are left as recorded in `qc.md` round 3.

**Fixed** (1 commit, `d7e573e`): the prepare pass of `install_cli` tests `-d` before `-L`, so a symbolic link to a directory is refused exactly like a plain directory (`install: could not write <dest>: it is a directory`, exit 1, nothing written, no temp file left); a dangling link and a link to a regular file keep being replaced by a regular file. Two tests, `t_cli_helper_link_to_directory_is_refused` and `t_cli_launcher_link_to_directory_is_refused` (shared helper `expect_link_to_dir_refused`), assert the exit, the message, the link unchanged, the target directory empty and no file written under the home; both failed on the old code (exit 0, a `.NAME.XXXXXX` file in the target) and pass now.

**Documentation pages changed:** none (the pages do not describe a destination that is a link to a directory).

**Build:** the `shell` suite's `build` is `true`; it exited 0. Proof: `bash tests/run.sh install readme` ends `all cases passed`; `bash tools/shellcheck.sh` and `bash tests/changelog.test.sh` exit 0 (shellcheck re-run by me on the merged tree).

**Deviations from the plan:** none beyond the earlier rounds. F15 to F19, F10 to F13, F4 to F7 and the earlier deferred minors stay non-blocking and unfixed.

## Log

- 2026-12-18 — implemented docs/plans/2026-12-17-install-launcher-guard-452.md, 10 tasks · cost: codeo 1.3.0 · 156m · sonnet-5-5 1.3M in + 26.2M cached / 147k out · time: model 151m32s · tools 4m29s · network 0m03s · engineer 0m00s · idle 0m00s · wall 156m04s · on linux-x86_64
- 2026-12-18 — round 2: fixed qc.md round 1 F1-F3 and F8 · cost: codeo 1.3.0 · 26m · sonnet-5-5 149k in + 5M cached / 24k out · time: model 23m02s · tools 2m44s · network 0m01s · engineer 0m00s · idle 0m00s · wall 25m47s · on linux-x86_64
- 2026-12-18 — round 3: fixed qc.md round 2 F9 · cost: codeo 1.3.0 · 10m · sonnet-5-5 60k in + 2M cached / 6k out · time: model 8m29s · tools 1m26s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m55s · on linux-x86_64
- 2026-12-18 — round 4: fixed qc.md round 3 F14 · cost: codeo 1.3.0 · 9m · sonnet-5-5 64k in + 2.3M cached / 9k out · time: model 8m02s · tools 0m59s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m01s · on linux-x86_64

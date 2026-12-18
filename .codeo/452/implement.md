# Issue #452 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 |
| Branch | `fix/452-stop-install-sh-replacing-another` |
| Updated | 2026-12-18 |

## Where this stands

Round 1 is done: all ten tasks of `docs/plans/2026-12-17-install-launcher-guard-452.md` are built, reviewed and committed, the build passes, and nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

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

## Log

- 2026-12-18 — implemented docs/plans/2026-12-17-install-launcher-guard-452.md, 10 tasks · cost: codeo 1.3.0 · 156m · sonnet-5-5 1.3M in + 26.2M cached / 147k out · time: model 151m32s · tools 4m29s · network 0m03s · engineer 0m00s · idle 0m00s · wall 156m04s · on linux-x86_64

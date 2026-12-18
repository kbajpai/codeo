# Issue #452 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 |
| Branch | `fix/452-stop-install-sh-replacing-another` |
| Updated | 2026-12-18 |

## Where this stands

Round 1 is written: the build passes, the install and readme suites pass, but the review is back to `/codeo:implement` for three findings against acceptance criteria 4 and 6. Next: `/codeo:implement`, then `/codeo:qc` again.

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

## Log

- 2026-12-18 — qc round 1: build passed, whole suite 1 pre-existing failure, back to implement (F1-F3) · cost: codeo 1.3.0 · 19m · opus-5-5 632k in + 4.2M cached / 26k out · sonnet-5-5 167k in + 1.1M cached / 6k out · time: model 19m13s · tools 0m01s · network 0m12s · engineer 0m00s · idle 0m00s · wall 19m26s · on linux-x86_64

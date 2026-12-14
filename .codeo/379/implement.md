# Issue #379 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 done: Tasks 1-7 built and reviewed; Task 8 (the VS Code check on the engineer's host) waits for the engineer. Nothing is open. Next: `/codeo:qc`.

## Questions

### Q1 — #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `init`, waiting on its own plan questions) also changes `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** this plan edits `.devcontainer/README.md` in Task 5 (the command table, the cmd-mode paragraph, the environment table and a new section) and re-stamps `templates/containers.manifest` in Task 6. #381 changes `codeo-serve.sh` and documents it in the same README, so the README hunks differ; the manifest lines it re-stamps are `codeo-serve.sh`'s, not the ones this plan re-stamps (`codeo`, `codeo-container.sh`, `codeo.1`).
**Options:** *proceed and coordinate* (recommended: different hunks, and the stamp lines are resolved mechanically with `bash scripts/containers.sh --stamp` and `--force`) · *sequence after #381* · *re-scope*.

**Answer:**
Proceed and coordinate with #381 (matching #381's Q10): different sections of `.devcontainer/README.md` and different rows in `templates/containers.manifest`.

### Q2 — #387 (`fix/387-close-remaining-gaps-codeo-track`, kbajpai, at `init`, waiting on its own plan questions) also changes `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** the same two files as Q1, from #387's `codeo-track.sh` work. Its README hunk and its manifest line (`codeo-track.sh`) differ from this plan's.
**Options:** *proceed and coordinate* (recommended) · *sequence after #387* · *re-scope*.

**Answer:**
Proceed and coordinate with #387 (matching #387's Q7): different sections of `.devcontainer/README.md` and different rows in `templates/containers.manifest`.

## Notes

## Outcome

Round 1. Plan: `docs/plans/2026-12-13-codeo-open-attach-vscode-379.md`. Tasks 1-7 done through subagents (sonnet), each with a task review; Task 8 is the engineer's hand-run check and is not done.

**Built.**
- Task 1 (`89ac781`): `Google.google-antigravity` in both `devcontainer.json` files; guard cases for the extensions and for no `workspace.trust` key.
- Task 2 (`ea0522b`): `devcontainer_metadata` and `add_metadata` in `codeo-container.sh`; every image it builds gets a `devcontainer.metadata` label.
- Task 3 (`98e63a4`): `ready_container` (shared with `shell`), `hex_of`, `attach_uri`, `find_code`, `cmd_open` and the `open` verb of `codeo-container.sh`.
- Task 4 (`3142d6b`, `4ed2429`, `b3de7bb`): `codeo open home|<N>` routes containers to that verb, pool hosts get one line, the sandbox path is as before; help text, and two fix rounds.
- Task 5 (`b8b245f`): `.devcontainer/README.md` (command table row, cmd-mode paragraph, `CODEO_SSH_HOST` row, new section *Opening a container in VS Code* with a sequence diagram), `codeo.1`, `lib/issue-start.md`, `changelog.d/379.md`.
- Task 6 (`b4d9c2d`): man page embedded, stamps bumped (`codeo` 95, `codeo.1` 41, `codeo-container.sh` 34), copies refreshed.

**Documentation pages changed:** `.devcontainer/README.md`, `codeo.1` (and its copies), `lib/issue-start.md`, `changelog.d/379.md`. No wiki module.

**Build.** The shell suite's `build` is `true`: nothing to build. `bash scripts/containers.sh --check` exits 0.

**Task 7 (the plan's whole-suite proof).** `bash tests/run.sh` failed one case, `wiki-fingerprint.test.sh: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, a timing check under the load of the full parallel run; `bash tests/run.sh wiki-fingerprint` passes alone, and this branch changes none of the wiki files. Everything else passed. `/codeo:qc` grades the suites independently.

**Deviations from the plan.**
- `add_metadata` runs just before `cleanup_export`, not after, so a remote build (whose `devcontainer.json` is in the export directory) also gets the label.
- Task 4's `need_login` call before `detect_kind` is redundant (`detect_kind` already needs the login, as it did before this change); a test pins that a flagless sandbox open asks for the login as before. A reviewer finding to the contrary was refuted against the pre-change code.
- The `codeo-help` tests failed on Task 4's help text (found by Task 5, fixed in `b3de7bb`): the `open` example, the read-set the help test expects for `open` (`CODEO_OWNER`, `CODEO_REPO_URL`, `CODEO_SSH_HOST` added) and the wrapped exit-status phrase.
- The final whole-branch review of the sub-skill was not run here: `/codeo:qc` is the independent review.

**Deferred minors for QC.** No positive test that a remote-export build gets the label; jq's stderr is dropped from the note; `remoteUser` is `null` in the label when absent from `devcontainer.json`; one un-narrowed `build -t` grep in `crlf_dockerfile_hashes_like_lf`; `codeo-container.sh open` with no argument is an unbound-variable error rather than a usage error (unreachable through `codeo`); a bad `CODEO_SSH_HOST` is refused after `ready_container` has started a stopped container; no test for the other-repo refusal of `open`; no test for `open N --override` on a detected sandbox; the man page omits that `CODEO_SSH_HOST` must be a plain host name; `case_per_command_help_says_whose_containers_it_means` does not loop over `open`.

**Still to do.** Task 8 (plan): on the engineer's host, `bash .devcontainer/codeo issue 379 feat/379-make-codeo-open-attach-vs --rebuild --yes`, then `bash .devcontainer/codeo open 379`, then the Remote-SSH steps, and record each result here. It settles whether an attach reads the `devcontainer.metadata` label and the exact Remote-SSH URI form.

### Round 2 — 2026-12-14

(send-back from qc.md round 1)

Checked each finding against the code (`templates/containers/.devcontainer/codeo-container.sh`) before touching it; F1-F5 and F9 all hold. F6 and F8 are the plan's and F7 is for `/codeo:triage`: nothing to do here. Done directly, not through subagents: six small edits in one function group and their tests.

- **F1 (blocking)** — `cmd_open` read the label with a bare `docker inspect`, which prints `<no value>` for a missing label. It now reads it with `container_label`, which turns `<no value>` into empty; test `open_of_a_container_whose_label_docker_reports_as_no_value_prints_the_rebuild_note` feeds the stub `<no value>`.
- **F2** — `cmd_open` uses `${1:-}`, so `codeo-container.sh open` with no argument reaches `ready_container`'s usage error (exit 2, no docker); `open` is added to `usage_errors_exit_2_and_run_no_docker`.
- **F3** — the VS Code CLI is looked for first; with none, `open` skips the `CODEO_SSH_HOST` check and prints the fallback (test `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand`).
- **F4** — with a CLI in reach, `check_ssh_host` (split out of `attach_uri`) runs before `ready_container`, so a bad host starts nothing and records no override (test `open_with_a_bad_codeo_ssh_host_starts_nothing_and_records_nothing`: no docker call at all).
- **F5** — `find_code` checks `CODEO_CODE` with `command -v`; a name that is not a program gets the fallback (test `open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback`).
- **F9** — `devcontainer_metadata_filter_builds_the_label` in `tests/devcontainer.test.sh` pulls the real jq filter out of `codeo-container.sh` and runs it with the host `jq` over both `devcontainer.json` files.

Commits: `d5b5687` (fixes, tests, stamp `codeo-container.sh` 35), `c006f1e` (checked-in copy re-rendered to stamp 35). Documentation: none changed; the pages already promise what F1 now delivers.

**Build.** The `shell` suite's `build` is `true`: nothing to build. `bash scripts/containers.sh --check` exit 0. Touched files' own tests: `cmd-mode.test.sh` and `devcontainer.test.sh` print `all cases passed`; `owner.test.sh` too.

**Whole suite (not a grade, a regression check).** `bash tests/run.sh` again fails only `wiki-fingerprint.test.sh` (the F7 timing case); every other file passes. Once `cmd-mode.test.sh` failed `issue_rebuild_on_another_branch_is_refused` while a second copy of the suite ran beside it; run alone, with and without these edits, it passes.

**Still the engineer's.** Plan Task 8 (hand-run VS Code check) as before. Deferred minors from round 1 unchanged, minus the one on `open` with no argument and the one on a bad `CODEO_SSH_HOST`, which are fixed.

### Round 3 — 2026-12-14

(send-back from qc.md round 2)

Base sync: `sync-main.sh` conflicted on `templates/containers.manifest` (origin/main re-stamped `codeo-track.sh` to 12 and `codeo.1` to 40 for #387; this branch had `codeo.1` at 41). Resolved mechanically as the plan's coordination answer says: took the incoming lines, re-embedded the man page, re-rendered the copies and re-stamped; `containers.sh --check` exit 0. Merge commit `81dac40`. `also changed on origin/main` for #387: `.devcontainer/README.md`, `codeo-track.sh` and its template, `docs/home-checkout.md`, `tests/track.test.sh`, the #387 dossier and plan; none touches `open`, the ownership-gate paragraph, or the sections edited here (re-checked: the README merged without a conflict).

Checked each finding against the code before touching it. F10 and F11 hold (confirmed `cmd_open` calls `need_login` unless `--sandbox`, and `ready_container` applies `owner_gate`, so `codeo open` refuses an unlabelled container like `shell`). F12, F13 and F15 hold. F14 is not taken: the note suggests the plain rebuild, and what a rebuild of another owner's container needs is for the engineer to say; recorded as a deferred minor.

- **F10 (blocking)** — three statements (README **The ownership gate**, the man text, and its embedded copy in `codeo`) now read "`open` does not ask with `--sandbox`", and `open` joins `rm`, `shell` and `issue` in "these four except with `--sandbox`".
- **F11 (blocking)** — the README list of commands that refuse a container with no `codeo.owner` label now includes `codeo open`.
- **F12** — the `codeo open` exit-1 list in the help names an invalid `CODEO_SSH_HOST` and the no-CLI fallback; `CODEO_SSH_HOST` is "required" nowhere: it "must be set whenever a VS Code program is found" in the help, the man page and the README (the README row, the section bullet and the help line).
- **F13** — the README bullet on the no-CLI exit and the man page say it exits 1 after a stopped container is started, any `--override` recorded and the window title written.
- **F15** — the `CODEO_SSH_HOST` error says to use a host name from `~/.ssh/config`, not `user@host`. The dangling-image remark is cosmetic and left.

Commits: `81dac40` (merge), `e2a586a` (docs, the one code string in `codeo-container.sh`, stamps `codeo` 96, `codeo.1` 42, `codeo-container.sh` 36, copies re-rendered).

**Build.** The `shell` suite's `build` is `true`: nothing to build. `bash scripts/containers.sh --check` exit 0. Targeted files `codeo-help`, `cmd-mode`, `codeo-command`, the man-page test, `template-manifest`, `containers` and `devcontainer` each print `all cases passed`.

**Whole suite (a regression check, not a grade).** `bash tests/run.sh` fails only `wiki-fingerprint.test.sh`, the F7 timing case, as in every earlier full run.

**Deferred minors** (recorded for QC, unchanged): F14; the dangling unlabelled image; no positive test that a remote-export build gets the label; jq's stderr dropped from the note; `remoteUser` null when absent; the un-narrowed `build -t` grep in `crlf_dockerfile_hashes_like_lf`; no test for the other-repo refusal of `open` or `open N --override` on a sandbox. Plan Task 8 remains the engineer's.

### Round 4 — 2026-12-14

(after plan.md round 2)

Base sync: `sync-main.sh` conflicted on `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` and `templates/containers.manifest`: origin/main brought #367's timeout fallback and its re-stamp (`codeo` 95, `codeo-container.sh` 33) against this branch's 96 and 36. The only conflicting hunks were the stamp lines, so I took this branch's side, re-embedded the man page, re-rendered the copies and re-stamped (`codeo` 98, `codeo-container.sh` 37); `containers.sh --check` exit 0. Merge commit `c70c285`. Also changed on origin/main and unrelated to this branch's work: `scripts/wiki.sh`, `scripts/live.sh`, `hooks/live-signal.sh`, `scripts/doctor.sh`, `install.sh`, `codeo-serve.sh` and their tests.

Checked the QC round 3 findings against the code before touching anything: F16, F17, F18, F19 and F20 hold; F21 and F14 are left to `/codeo:triage` as the engineer answered at plan Q9.

- **Task 1 (F16, F17, F18, F19)** — one commit, `16beeaa`. `open` is listed unqualified among the commands that stop with "is a git checkout; set CODEO_HOME", and the "open works on sandboxes only" clause is gone, in `.devcontainer/README.md` (two places), `docs/container-templates.md` and `docs/setting-up.md`. `docs/quickstart.md` says `rm`, `shell` and `open` do not ask with `--sandbox`. `docs/troubleshooting.md` lists `open home` under the `codeo-container:` prefix. `.sbx/README.md` maps `codeo open <N> [--sandbox]` and says `open` opens the sandbox or the issue's dev container. The README override paragraph and the list of commands that read the owner labels name `codeo open`; its pool sentence says the refusal follows any `skipped <host>: did not answer` line. The `codeo` help line for `CODEO_SSH_HOST` says "must be set whenever a VS Code program is found". The new test `docs_describe_open_of_a_container` guards all of it.
- **Task 2 (F20)** — the note printed when `jq` cannot read `devcontainer.json` says the file must be plain JSON, without comments, and that VS Code installs no extensions until it is fixed and the container rebuilt; `metadata_is_skipped_with_one_note_when_jq_fails` asserts it.

**Deviation from the plan.** None in scope. The plan's Task 1 named a copy of the test; it went into `tests/devcontainer.test.sh` beside the other documentation cases, as specified.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0. `devcontainer`, `cmd-mode` and `codeo-help` print `all cases passed`.

**Whole suite (a regression check, not a grade).** `bash tests/run.sh` exit 1, only `wiki-fingerprint.test.sh: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, the F7 timing case that failed in every earlier full run here and passed when QC ran alone.

**Deferred** (recorded for QC, unchanged): F14 and F21 (Q9); the dangling unlabelled image; no positive test that a remote-export build gets the label; jq's stderr dropped from the note; `remoteUser` null when absent; the un-narrowed `build -t` grep in `crlf_dockerfile_hashes_like_lf`; no test for the other-repo refusal of `open` or `open N --override` on a sandbox. Plan Task 8 remains the engineer's.

### Round 5 — 2026-12-14

(send-back from close.md round 2)

The send-back is a conflict with `main`, not review feedback: PR #424 turned `CONFLICTING` after #366 (`35e07b3`, shellcheck in CI and a macOS portability job) merged. `sync-main.sh` exited 2 on three files; the conflicting hunks were the stamp lines only, so the rest of `codeo` merged cleanly as the plan's coordination answer (Q5) said it would.

- `.devcontainer/codeo` and `templates/containers/.devcontainer/codeo` — kept this branch's stamp line (`98`) and let #366's other changes in; the stamp was then re-derived below.
- `templates/containers.manifest` — took `main`'s side whole, not this branch's, because `main` also re-stamped `codeo-host.sh` (2), `codeo-pool.sh` (32), `codeo-serve.sh` (54) and `codeo-track.sh` (15), files this branch does not change. Taking this branch's lines would have reverted those stamps. Then `bash tools/man-embed.sh`, `--force`, `--stamp`, `--force`: `codeo` 98, `codeo-container.sh` 37, `codeo.1` 42, all above `main`'s; `bash scripts/containers.sh --check` exit 0 and `--stamp` prints `stamp ok`.

Merge commit `a7f2da8`. Also changed on `main` and re-checked against this branch's work: `.shellcheckrc`, `tools/shellcheck.sh`, `.github/workflows/ci.yml`, `tests/shellcheck.test.sh`, `tests/mac-check.sh`, `scripts/doctor.sh`, `lib/container-stamp.sh` and the `codeo-host.sh`, `codeo-pool.sh`, `codeo-serve.sh` and `codeo-track.sh` templates and copies. The new shellcheck gate covers `.devcontainer/` and `templates/containers/`, so it now covers this branch's `codeo` and `codeo-container.sh`: `bash tools/shellcheck.sh` on the four files (the two scripts and their templates) exits 0 with shellcheck 0.11.0, the pinned version. No code change was needed.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0. `shellcheck`, `codeo-help`, `cmd-mode`, `devcontainer` and `containers` test files each print `all cases passed`.

**Whole suite (a regression check, not a grade).** `bash tests/run.sh` fails only `wiki-fingerprint.test.sh: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, the F7 timing case, as in every earlier full run here.

**Deviation from the plan.** None. No overlap with another workflow (`overlap.sh 379` printed nothing).

**Deferred** (unchanged, for `/codeo:triage`): F6, F14, F21–F24 and the earlier minors; the stale `~/codeo/codeo-container.sh` note recorded in `close.md`. Plan Task 8 remains the engineer's.

### Round 6 — 2026-12-14

(send-back from close.md round 3)

The send-back is a moved base, not a conflict: after QC round 5, #381 (`99749b5`) merged to `main`, and `base-moved.sh 379` printed four graded files it changed: `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md` and `templates/containers.manifest`. `sync-main.sh` merged `origin/main` cleanly (1 commit, merge commit `2ec2444`), with no conflict and no overlap (`overlap.sh 379` printed nothing).

Re-checked each named file against the plan:

- `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md` — #381's hunks are in its own sections (`serve check` and the macOS docker-config); none of the lines it added or removed mentions `open`, and none of the sentences round 4 removed has come back (a grep of the six pages for `open works on sandboxes only`, `works on a sandbox only` and `the sandbox forms of \`open\`` prints 0 in each).
- `templates/containers.manifest` — merged without a conflict; `codeo-serve.sh` carries #381's stamp (61) and the three files this branch changes keep theirs (`codeo` 98, `codeo-container.sh` 37, `codeo.1` 42); `bash scripts/containers.sh --stamp` prints `stamp ok` and `--check` exits 0.

No code or documentation change was needed.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0; `bash tools/shellcheck.sh` exit 0. The `codeo-help`, `cmd-mode`, `devcontainer`, `containers` and `template-manifest` test files each print `all cases passed`. No full-suite run this round: the merge brought in one docs-and-serve commit, and `/codeo:qc` runs the whole suite on the merged tree.

**Deferred** (unchanged, for `/codeo:triage`): F6, F14, F21-F25 and the earlier minors; the stale `~/codeo/codeo-container.sh` note in `close.md`. Plan Task 8 remains the engineer's.

## Log

- 2026-12-13 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 879k cached / 3k out · time: model 0m06s · tools 0m25s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
- 2026-12-14 — implemented Tasks 1-7 (Task 8 is the engineer's hand-run check) · cost: codeo 1.1.1 · 69m · sonnet-5-5 607k in + 18.4M cached / 91k out · time: model 50m45s · tools 14m44s · network 0m00s · engineer 3m46s · idle 0m00s · wall 69m15s · on linux-x86_64
- 2026-12-14 — round 2: qc round 1 findings F1-F5, F9 fixed · cost: codeo 1.1.1 · 35m · sonnet-5-5 179k in + 3.8M cached / 14k out · time: model 17m42s · tools 17m40s · network 0m00s · engineer 0m00s · idle 0m00s · wall 35m22s · on linux-x86_64
- 2026-12-14 — round 3: qc round 2 findings F10-F13, F15 fixed; origin/main merged · cost: codeo 1.1.1 · 29m · sonnet-5-5 27k in + 3.4M cached / 8k out · time: model 12m19s · tools 16m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 28m33s · on linux-x86_64
- 2026-12-14 — round 4 (after plan.md round 2): Tasks 1-2, merge of origin/main · cost: codeo 1.1.1 · 26m · sonnet-5-5 170k in + 7.6M cached / 15k out · time: model 18m02s · tools 2m23s · network 0m00s · engineer 5m39s · idle 0m00s · wall 26m04s · on linux-x86_64
- 2026-12-14 — round 5 (send-back from close.md round 2): merged main (#366), resolved three stamp conflicts · cost: codeo 1.1.1 · 17m · sonnet-5-5 25k in + 4.3M cached / 7k out · time: model 16m58s · tools 0m17s · network 0m00s · engineer 0m00s · idle 0m00s · wall 17m15s · on linux-x86_64
- 2026-12-14 — round 6 (send-back from close.md round 3): merged main (#381), re-checked four pages and the manifest, no change needed · cost: codeo 1.1.1 · 348m · opus-5-5 436k in + 3.5M cached / 23k out · sonnet-5-5 402k in + 8.8M cached / 20k out · time: model 29m58s · tools 1m47s · network 0m00s · engineer 316m22s · idle 0m00s · wall 348m07s · on linux-x86_64

# Issue #456 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/456 |
| Branch | `feat/456-support-authenticated-github-fetches-clones` |
| Updated | 2026-12-17 |

## Where this stands

Round 5 is done: the merge of `origin/main` (which brought in #457's `codeo gate`) is resolved, and the send-back from `qc.md` round 4 (R4-1 blocking; R4-2, R4-3, R4-4, R4-5 and R4-7 taken while those files were open) is fixed. Nothing is open. The next step is `/codeo:qc`, which grades round 5 from step 0 and runs the full suite.

## Questions

None.

## Notes

- 2026-12-17 — the plan was committed (`60812c6`) before the work started; the base branch was already merged in (`sync-main.sh`), and `overlap.sh` printed nothing.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-private-repo-auth-456.md` (committed `60812c6`) |
| Commits | `b473c1d`..`76b0c66`, 10 commits on top of the plan |
| Build | the one configured suite, `shell`, has `build` = `true`: exit 0. Each task also ran its own test subset green (see Tasks). |
| Deployed revision | none: no shared environment is configured |

**Tasks.**
1. `b473c1d` — shared `# gh-auth:begin..end` block in `install.sh` (`gh_token_load`, `gh_curl_config`, `gh_git_env`, `gh_git_run`), `cli_url`/`cli_curl`/`cli_fetch_sums`, `tests/gh-auth.test.sh`.
2. `e647caa` — `remote_git` and every `claude` call run under `gh_git_run`.
3. `d7aab67`, `779aece` — the block copied into the host command template; `src_url`/`fetch_src` for `ensure_home`, `ensure_tracker`, `upd_fetch`, `upd_fetch_opt`, `upd_fetch_sums`; the authenticated `SHA256SUMS` 404 refusal; the parity test; one fix round pinning the branch-mode behaviour.
4. `c545bc5` — `upd_git`, `branches_for` and `proof_fetch` (the two in-container fetches of `codeo rm`).
5. `76d53a7` — the block in `codeo-container.sh`; `remote_ref` under the helper; `record_of` tries Docker's export first and falls back to `fetch_context_git` (host shallow sparse clone); `ensure_clone` forwards the token by name.
6. `e32f89b` — `git_auth` in `.devcontainer/scripts/plugins.sh`.
7. `e889a82` — `plugin-pin` remedy in `scripts/doctor.sh` gains the private `gh api` form.
8. `fb2db8c`, `76b0c66` — documentation, help text, man page, `changelog.d/456.md`; one fix round for three inaccuracies and the `gh api` quoting.

**Documentation pages changed:** `docs/setting-up.md`, `docs/installing.md`, `docs/updating.md` (with the `SHA256SUMS` flowchart), `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `.sbx/README.md`, the `codeo update` help text and `codeo.1` (template, embedded copy and rendered copies), and `changelog.d/456.md`. `docs/container-templates.md` was not in the plan's list (see deviations). No wiki module.

**Deviations from the plan, and why.**
- The block's `gh_msg_prefix=` line differs per script (`install:`, `codeo:`, `codeo-container:`); the parity test compares every other line and requires exactly one prefix line per block. The plan said "byte-identical"; one line has to differ. Cost if wrong: none beyond the test's wording.
- The authenticated `SHA256SUMS` 404 refusal applies in release mode only. In an adopted project's branch mode a base branch publishes no `SHA256SUMS`, so a 404 stays silent as before; `t_update_private_branch_mode_no_sums_is_silent` pins it. Cost if wrong: one condition.
- `docs/container-templates.md` was updated, and every user-facing `gh api` one-liner (including `doctor.sh`'s remedy) quotes its path argument for zsh; the plan did not list either.
- `rm`'s in-container proof fetches (`proof_fetch`) forward the token too (planned in Task 4). `codeo done`'s fetch was left alone: it runs in the home container or the host clone under that environment's own credentials.
- Task 9 (whole `tests/run.sh`, `tools/shellcheck.sh`, `containers.sh --check`) was not run here, because this step builds only and never grades its own work; `/codeo:qc` runs them. Each task's subset and `containers.sh --check` were green when the task landed.
- Stub fixes outside the task file lists: `tests/fixtures/codeo-command-lib.sh` (Tasks 3-4), and the `gh` stubs in `tests/host-launch.test.sh`, `tests/owner.test.sh` and `tests/cmd-mode.test.sh` (Task 5), so that `gh auth token` yields no token. No existing assertion was loosened.
- Every dispatch used the configured subagent model (sonnet), the whole-branch review included.

**Left over, for `/codeo:triage` and `/codeo:qc`.**
- Not covered, and not on the plan's out-of-scope list: `codeo-serve.sh` (`origin_has_branch`, ~line 325) runs `git ls-remote`/`fetch` against the repository with no credential helper, so on a private repository `codeo serve` relies on the service user's own git credentials. To be filed with `/codeo:issue`.
- `scripts/codeo-init.sh:112` still says the container route and the `codeo` command "fetch GitHub URLs without credentials and fail for a private repository". The text is now wrong, is pinned by `tests/setup.test.sh`, and is shown in an example in `docs/setting-up.md`. Out of scope by decision (Q6). To be filed with `/codeo:issue`, together with authenticating `codeo-init.sh` and `lib/codename.sh`.
- Unverified without real Docker and GitHub: that `docker build -o type=local,dest=<dir>` accepts a destination already holding `.export.err`; the Contents API for files over 1 MB; `gh auth git-credential` answering from `GH_TOKEN`.
- Minor, deferred (none must be fixed before merge, per the whole-branch review): the invalid-token note is lost in `ensure_home`, `ensure_tracker` and branch-mode `upd_fetch` (a `gh_token_load || true` outside the redirect fixes it); `gh_git_env` mishandles a non-numeric or zero-padded `GIT_CONFIG_COUNT`; `gh auth token` can run more than once per `codeo update`; the docs' "space, quote or newline" understates the accepted character set; a few test-polish items (the `VALUE_2` assertion, a `claude` environment case with `GITHUB_TOKEN` only, `home`-only coverage of the no-credential docker test, the fragile `while [[ "$2" == -e ]]` in the lib's docker stub, `pl_order_line`, the `ok` 0/1/2 states in `record_of`).

### Footprint check

`overlap.sh` printed nothing at the start of the round. `overlap.sh --outside 456` now prints three paths the branch changed that `plan.md`'s footprint does not list: `docs/container-templates.md` (a page the plan did not name, see the deviations), `tests/cmd-mode.test.sh` and `tests/codeo-command-update-2.test.sh` (stub and case additions the tasks needed). The footprint belongs to `plan.md`, which this step does not edit, so they are reported here: `/codeo:qc` will raise them as a finding, and the fix is to add the three paths to `files:` in a plan round.

### Round 2 — 2026-12-17

(send-back from qc.md round 1)

The base branch was already merged in (`sync-main: the branch already contains origin/main`, merge base `f9532ee`); `overlap.sh 456` printed nothing (#457 was answered *proceed and coordinate* in `qc.md` Q1). Every finding was checked against the code before work started (`superpowers:receiving-code-review`): all held. The plan has no tasks for a fix round, so three fix tasks were written as briefs and run through the same implementer, reviewer and fix loop, all on the subagent model (sonnet). Q2 in `qc.md` (a rejected token) was answered by the engineer as *retry once on the raw URL*, with no re-plan.

| | |
|---|---|
| Commits | `b77fa90`, `44d244e`, `b2d83df`, `2368582`, `b724881` (5 commits on top of round 1's `76b0c66`/`bbb9e8a`) |
| Build | the `shell` suite's `build` is `true`: exit 0. Each task also ran its own test subset green. The full suites were not run here. |
| Deployed revision | none: no shared environment is configured |

**What changed.**
- **F1** (`b77fa90`): the shared block calls `gh auth token --hostname github.com` in all three copies, both the `timeout` form and the plain form; `.devcontainer/scripts/plugins.sh` `git_auth` runs `gh auth status --hostname github.com` and `gh auth setup-git --hostname github.com`. New `tests/gh-auth.test.sh` cases use a `gh` stub that answers only the exact `github.com` form, and one that returns an enterprise token when no host is given.
- **F4** (`b77fa90`, `b724881`): with a token held, a 401/403 from the Contents API retries the same file once on the public raw URL with the no-token argv and no token; if the retry fails too, the original 401/403 and its token hint are kept (never a 404 "missing file"), and the authenticated `SHA256SUMS` 404 refusal is unchanged. Done in `install.sh` `cli_get` and in the template's `fetch_src` (through `fetch_src_auth`, which records the status and the URL). A rejected token followed by a raw 404 on `SHA256SUMS` fails with the hint in release mode and stays silent in branch mode (see the ruling).
- **F2, F3** (`b77fa90`): the two `grep -q` readers in `tests/codeo-command.test.sh` and `tests/codeo-command-update.test.sh` read to the end, and `tests/gh-auth.test.sh` builds its PATH with `tests/fixtures/system-mirror.sh`.
- **F8** (`44d244e`): `t_private_writes_no_gitconfig` fails when git or a stub is asked to write config; `t_ensure_home_private_rejected_then_raw_fails` and the tampered half of `t_private_sums_rejected_then_raw_200_verifies` assert the exit status and message; `t_block_is_bash32_clean` has a longer construct list (no bash 3.2 binary exists here).
- **F6, F7** (`b2d83df`, `2368582`, `b724881`): `install.sh --help`, `docs/installing.md`, `docs/updating.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, the `codeo update` help and `codeo.1` (template, embedded copy and rendered) describe the `SHA256SUMS` refusal with and without a token, `--cli-only` (never requires `jq`, `gh` or `claude`; `gh` is only asked for a token), the github.com login, the rejected-token fallback and the held-export hash. Messages name the URL actually requested and keep the token hint; the invalid-token note is shown once, and `ensure_home` looks for a token only when a download is about to happen; with a token, Docker exports into `$export_dir/ctx` and its held stderr (in `$export_dir/.export.err`, beside it) is printed, redacted, on a successful export.
- Rendered `.devcontainer/codeo`, `codeo-container.sh`, `codeo.1` and `templates/containers.manifest` were re-stamped and re-rendered with the templates (`containers.sh --check` printed only ok lines at every task).

**Rulings and deviations.**
- The branch-mode `SHA256SUMS` carve-out now also covers a rejected token followed by a public 404 (a base branch publishes no `SHA256SUMS`, and a dead token must not remove the public path); the release-mode failure and the authenticated API-404 refusal are unchanged. Cost if wrong: one condition. Parked: branch mode cannot tell a public 404 from a public 5xx or timeout after a rejection, so that transient continues unverified and silent (it needs an already-broken token, branch mode never verifies when the sums are absent, sums that are readable are still enforced).
- Task 1's implementer also fixed F2/F3 inside its commit, so the second task covered only F8 and two tighter assertions.
- Docs for the github.com login, the rejected token and the branch-mode sentence were added to pages beyond the four the issue names (`docs/container-templates.md`, `docs/troubleshooting.md`); both already carried private-repository text.
- The fix-round plan is not a file: the three task briefs and the ledger lived in the git-ignored `.superpowers/` workspace.
- Task reviews: Task 1, Task 2 approved first time; Task 3 needed one fix round (`ensure_home` looked for a token on every command; fixed in `2368582`, re-review clean); the final whole-round review found one Important (a documented token hint missing from the `SHA256SUMS` failure) and one ruling, fixed in `b724881`, re-review clean. The final review ran on sonnet, not escalated, as this step's rule requires.

**Left over (non-blocking, for `/codeo:triage`).**
- F5: the `codeo rm` proof fetch and `ensure_clone` reset the container's own git helpers and use only the host token, so a narrowly scoped host token makes `codeo rm N` refuse where it used to succeed (plan Q4's design).
- F9: `docs/container-templates.md`, `tests/cmd-mode.test.sh` and `tests/codeo-command-update-2.test.sh` are outside `plan.md`'s footprint; `overlap.sh --outside 456` still prints exactly those three, so `/codeo:qc` will raise them again. A plan round adds them to `files:`.
- Not covered and not on the out-of-scope list: `codeo-serve.sh`'s unauthenticated `ls-remote`/`fetch`; `scripts/codeo-init.sh:112`'s stale "without credentials" note. Neither is filed.
- Minor, deferred: after a successful public retry `upd_fetch_opt` can name the API URL in a later message (only `codeo-serve.sh` and `codeo-pool.sh` under `--version`); a 403 rate limit on an optional file becomes a failure instead of a skip (fails safe); the retry on a fetch without `-f` can leave a 404 body in the destination (every caller dies or removes it); the `bash 3.2` check only greps; the `config`-word grep in `t_private_writes_no_gitconfig` also matches a plain argument `config`; `docs/plans/*` still quote the bare `gh auth token`.
- Unverified without real Docker and GitHub: the export into the new `ctx` subdirectory on every builder, the Contents API for files over 1 MB, and `gh auth git-credential` answering from `GH_TOKEN`.

### Round 3 — 2026-12-17

(send-back from qc.md round 2)

The base branch was already merged in (`sync-main: the branch already contains origin/main`, merge base `58da6c3`); `overlap.sh 456` printed nothing. Every finding was checked against the code before work started; all held. The plan is not a file this round: three task briefs written by hand, each given to a sonnet implementer in turn, then one scoped review of the round's diff.

| | |
|---|---|
| Commits | `d1a5c3a`, `16c3866`, `f60fea1`, `9e0c561`, `956cd23` (5 commits on top of round 2's `57733de`) |
| Build | the `shell` suite's `build` is `true`: exit 0; `bash scripts/containers.sh --check` and `bash tools/shellcheck.sh` exit 0. Each task ran its own test files green. The full suites were not run here. |
| Deployed revision | none: no shared environment is configured |

**What changed.**
- **R2-1** (`d1a5c3a`): `fetch_src_auth` writes the public retry's own outcome ("<curl exit> <HTTP status>") to `src_retry_file`, a file that survives the `$( )`; `upd_fetch_sums` goes on without `SHA256SUMS` in branch mode only when that outcome is exit 0 and 404, and refuses with the token hint for a 5xx, a timeout (curl 28) or any other curl failure (6). New tests in `tests/codeo-command-update-2.test.sh`.
- **R2-2 / Q3** (`16c3866`, `956cd23`): `CODEO_NO_GH_AUTH` (non-empty and not `0`) is the first check in `gh_token_load` after the loaded flag: no token, no source read, no `gh` call, no stderr; the block stays identical in `install.sh` and both templates. The authenticated `SHA256SUMS` 404 message in `install.sh` and `upd_fetch_sums` names it. Documented in `docs/installing.md`, `docs/updating.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `codeo.1` (and its embedded copy), the `codeo --help` environment text and `changelog.d/456.md`, as an environment variable that applies to every codeo command that talks to GitHub; not in `lib/config-keys.tsv`, `lib/env.sh` or `docs/configuration.md`. Tests in `tests/gh-auth.test.sh`, `tests/install.test.sh` and `tests/codeo-command-update.test.sh`.
- **R2-4** (`f60fea1`): the `.devcontainer/README.md` image-build sentence no longer claims a per-file retry or a hint; the "space, quote or newline is ignored" statements say that leading and trailing whitespace is trimmed and only an interior space or a quote makes the value ignored.
- **R2-5** (`f60fea1`): with `CODEO_RAW_URL` set and no token, `ensure_home` and `ensure_tracker` request the URL and print the message as on `origin/main` (checked against `git show origin/main:...`); `upd_fetch_opt` returns 2 for a rejected token plus a public 404; `resolve_release` in `install.sh` appends the token hint when a token is held (no-token text unchanged).
- **R2-6** (`f60fea1`): `t_private_clone_forwards_the_token_by_name` takes the token only from the `gh auth token` stub and asserts `docker run` and `docker build` carry no `-e GH_TOKEN`, `--secret`, token build arg or label; `t_token_precedence` counts `gh` calls so a cached load differs from a fresh one.
- `9e0c561`: the man page embedded in the `codeo` template is regenerated by `tools/man-embed.sh`; the first two tasks had left it stale, which failed two cases in `tests/codeo-command.test.sh` (found by running the file, not by the implementers).

**Rulings and deviations.**
- `tests/codeo-help.test.sh` and `tests/fixtures/codeo-command-lib.sh` changed too: `codeo-help.test.sh` requires every `CODEO_*` variable the code reads to appear in `codeo --help`'s environment text, so the variable is named there and the fixture passes it through. No row was needed in `tests/env-allow.tsv`.
- `resolve_release` cannot tell an auth failure from other `git ls-remote` failures, so the token hint shows whenever a token is held and the lookup fails (also when git succeeds and finds no tags).
- Task review: the scoped review of the round's diff found no Critical or Important defect and two Minors (the changelog line and the docs scope of the variable), both fixed in `956cd23`.

**Left over (non-blocking, for `/codeo:triage`).**
- R2-3: the host token reaches a long-lived container's `docker exec` git process in `codeo rm` and `ensure_clone` (plan Q4's design).
- R2-7: git older than 2.31 ignores `GIT_CONFIG_COUNT`; no page names the floor.
- F5 and F9 from round 1 stand: `overlap.sh --outside 456` prints the three paths named in round 2 and, new this round, `tests/codeo-help.test.sh` (the help test that pins `CODEO_NO_GH_AUTH`); a plan round adds them to the footprint.
- Not covered and not filed: `codeo-serve.sh`'s unauthenticated `ls-remote`/`fetch`; `scripts/codeo-init.sh:112`'s stale "without credentials" note.

### Round 4 — 2026-12-17

(send-back from qc.md round 3)

The base branch was already merged in (`sync-main: the branch already contains origin/main`, merge base `a6a43ac`); `overlap.sh 456` printed nothing. Every finding was checked against the code before work started (R3-1, R3-2, R3-3 read in `install.sh`, the container script help and the template; all held). Two task briefs were written by hand and run in turn by sonnet implementers. No separate review dispatch this round: the diff is ten files and I read the `install.sh` change myself.

| | |
|---|---|
| Commits | `0b03253`, `7f39029`, `3e6ce4c` (3 commits on top of round 3's dossier `2ec1760`) |
| Build | the `shell` suite's `build` is `true`: exit 0; `bash scripts/containers.sh --check` and `bash tools/shellcheck.sh` exit 0 (run by each task). Each task ran its own test files green. The full suite was not run here. |
| Deployed revision | none: no shared environment is configured |

**What changed.**
- **R3-1** (`0b03253`): `codeo-container.sh` (template and rendered copy) names `CODEO_NO_GH_AUTH` and `GH_TOKEN, GITHUB_TOKEN` in its header comment and its `--help` ENVIRONMENT text, which clears the `script-help.test.sh` failure from the full suite. The manifest and rendered copies were restamped.
- **R3-2** (`0b03253`): `install.sh --help` ENVIRONMENT names `CODEO_NO_GH_AUTH`.
- **R3-8** (`0b03253`): `docs/setting-up.md` says the release files download from `raw.githubusercontent.com` without a token and through the API with one.
- **R3-9** (`0b03253`): the shared-block comment says the copies are shared apart from the `gh_msg_prefix=` line; it sits inside the block, so it changed identically in all three copies.
- **R3-3** (`7f39029`): `install.sh cli_get` returns 2 when a rejected token's public retry answers 404 (`cli_rc` and `cli_code` still hold the rejection), so `cli_stage` skips an optional file (`codeo-serve.sh`, `codeo-pool.sh`, `codeo.1`) the release lacks, as the no-token run and `codeo update` do. A public 5xx or curl failure still dies with the token hint; a file `SHA256SUMS` lists still dies when it 404s. New cases in `tests/install.test.sh`.
- **R3-5** (`3e6ce4c`): `git_auth` in `.devcontainer/scripts/plugins.sh` returns at once when `CODEO_NO_GH_AUTH` is set to anything but `0`; test in `tests/devcontainer.test.sh` (there is no `tests/plugins*.test.sh`). `plugins.sh` has no template, so the file was edited directly and restamped.

**Rulings and deviations.**
- `cli_fetch_sums` gained one line: with a token held, a rejected token whose public `SHA256SUMS` retry answers 404 now dies with `cli_why` (the token hint), as before, instead of the generic authenticated-404 message, because `cli_get` returns 2 there now. Verification is still never skipped.
- `t_private_rejected_file_then_raw_404_fails` in `tests/install.test.sh` changed its assertion from "not reported as listed in SHA256SUMS" to "not skipped": a listed file that 404s on the public retry now dies with the "is listed in SHA256SUMS" message plus the token hint, which is the intended rule for a listed file.
- No full suite here (QC's job); the three focused runs and the checks above are the evidence.

**Left over (non-blocking, for `/codeo:triage`).**
- R3-4 (with a token held, a curl failure or API 5xx has no public fallback; `CODEO_NO_GH_AUTH=1` is the documented way out), R3-6 (a fresh container needs a `gh auth login` before the in-container plugin install can read a private marketplace), R3-7 (`claude` runs with `GH_TOKEN` in its environment during plugin install/update).
- R2-3, R2-7, F5 and F9 stand as before.

### Round 5 — 2026-12-17

(send-back from qc.md round 4)

**Merge.** `sync-main.sh` exited 2: `origin/main` had merged #457 (`284ed52`, `codeo gate`), which changed the same host command, man page and manifest. Six files conflicted: `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1` and `tests/codeo-command.test.sh`. Git had merged the bodies of every template cleanly; only the lines that cannot merge by hand conflicted, so each was resolved on its intent: the `# codeo-template:` and `.\" codeo-template:` stamp lines and the manifest hashes were taken from this side and then regenerated (`bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `--force`, `--check`; the stamps are now 129 and 56), and `tests/codeo-command.test.sh` keeps both sides' case names (#457's `t_gate_*` and this branch's token cases). Committed as `540c25f`. After the merge `gh-auth`, `codeo-help`, `script-help` and `gate` tests passed; `codeo-command` failed only the 120-column case below.

Every finding was checked against the code before work started: R4-1 reproduced (`t_comments_within_120_columns` failed with line 30 at 170 columns), R4-2 and R4-3 read as stated.

| | |
|---|---|
| Commits | `540c25f` (merge), `77523db`, `8f251d3`, `695e5bf` |
| Build | the `shell` suite's `build` is `true`: exit 0; the task ran `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh` and `bash tools/man-embed.sh --check`, all exit 0, and `codeo-command`, `codeo-help`, `script-help`, `gh-auth`, `install`, `env-docs`, `manpage` and `template-manifest` tests, all exit 0. The full suite was not run here. |
| Deployed revision | none: no shared environment is configured |

**What changed.**
- **R4-1** (`77523db`, `8f251d3`): the shared-block comment is rewrapped to at most 120 columns, identically in `install.sh` and both templates, and re-rendered; `t_comments_within_120_columns` passes.
- **R4-2** (`695e5bf`): `install.sh --help`, the container script's header and help, and the `plugins.sh` comment say the variable must be set and not `0`/empty, as the `codeo` help and man page already did.
- **R4-3** (`695e5bf`): `docs/installing.md`, `docs/updating.md`, `docs/troubleshooting.md` and the comment above `fetch_src_auth` now say a required file or one `SHA256SUMS` lists ends with the 401 or 403 and its hint, while an optional file the release lacks is skipped as without a token.
- **R4-4, R4-5** (`695e5bf`): `docs/setting-up.md` says the install line downloads from `raw.githubusercontent.com` and points a private repository to the `gh api` line; the private `gh api ... > ~/.local/bin/codeo` lines in `docs/setting-up.md` and `.devcontainer/README.md` download to `codeo.new` and `mv` it into place only on success, so a failed request cannot overwrite a working `codeo`.
- **R4-7** (`8f251d3`): the main `codeo --help` and the `home`, `issue`, `rm`, `go` and `shell` pages name `GH_TOKEN, GITHUB_TOKEN` and `CODEO_NO_GH_AUTH`; `tests/codeo-help.test.sh`'s `want` lists name them too.

**Rulings and deviations.**
- The `open` and `done` pages still do not name the token variables (the brief listed only the five pages and the main page); `codeo.1` is unchanged.
- `77523db` alone does not pass `t_comments_within_120_columns`; the codeo template's rewrap is in `8f251d3`. The branch tip passes.
- No full suite and no separate review here (QC's job); the diff is thirteen files, mostly help text and docs.

**Left over (non-blocking, for `/codeo:triage`).** R4-6 (`codeo rm`'s proof fetch swaps the container's credentials for the host token; `CODEO_NO_GH_AUTH=1` is the way out), R3-4, R3-6, R3-7, R2-3, R2-7, F5, F9.

## Log

- 2026-12-17 — implemented: tasks 1-8 of docs/plans/2026-12-17-private-repo-auth-456.md, whole-branch review clean · cost: codeo 1.2.0 · 91m · sonnet-5-5 1.4M in + 40.4M cached / 255k out · time: model 89m26s · tools 0m21s · network 0m03s · engineer 1m28s · idle 0m00s · wall 91m18s · on linux-x86_64
- 2026-12-17 — round 2 implemented: F1-F4 fixed, F6-F8 taken; 5 commits, whole-round review clean · cost: codeo 1.2.0 · 96m · sonnet-5-5 837k in + 28M cached / 162k out · time: model 95m16s · tools 0m15s · network 0m01s · engineer 0m00s · idle 0m00s · wall 95m32s · on linux-x86_64
- 2026-12-17 — round 3 implemented: R2-1 and R2-2 (CODEO_NO_GH_AUTH) fixed, R2-4-R2-6 taken; 5 commits, scoped review clean · cost: codeo 1.2.0 · 49m · sonnet-5-5 431k in + 11.2M cached / 64k out · time: model 46m45s · tools 2m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 48m52s · on linux-x86_64
- 2026-12-17 — round 4 implemented: R3-1-R3-3 fixed, R3-5, R3-8, R3-9 taken; 3 commits · cost: codeo 1.2.0 · 19m · sonnet-5-5 154k in + 4.3M cached / 27k out · time: model 19m01s · tools 0m10s · network 0m01s · engineer 0m00s · idle 0m00s · wall 19m12s · on linux-x86_64
- 2026-12-17 — round 5 implemented: merge with main (#457) resolved, R4-1 fixed, R4-2-R4-5 and R4-7 taken; 4 commits · cost: codeo 1.2.0 · 8m · sonnet-5-5 115k in + 5.3M cached / 21k out · time: model 6m16s · tools 2m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m25s · on linux-x86_64

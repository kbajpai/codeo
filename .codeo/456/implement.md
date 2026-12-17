# Issue #456 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/456 |
| Branch | `feat/456-support-authenticated-github-fetches-clones` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is done. Tasks 1-8 of `docs/plans/2026-12-17-private-repo-auth-456.md` are built, each task-reviewed, and the whole branch was reviewed once with no Critical or Important defect in scope. Task 9 (the whole suites) is left to `/codeo:qc`, see the outcome. The next step is `/codeo:qc`.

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

## Log

- 2026-12-17 — implemented: tasks 1-8 of docs/plans/2026-12-17-private-repo-auth-456.md, whole-branch review clean · cost: codeo 1.2.0 · 91m · sonnet-5-5 1.4M in + 40.4M cached / 255k out · time: model 89m26s · tools 0m21s · network 0m03s · engineer 1m28s · idle 0m00s · wall 91m18s · on linux-x86_64

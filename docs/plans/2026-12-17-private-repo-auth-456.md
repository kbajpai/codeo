# Authenticated GitHub fetches and clones for private repositories (#456) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `install.sh`, `codeo update`, `ensure_home`, `codeo issue <N>`, `codeo go <N>`, the container image build, the in-container clone and the plugin marketplace installs work when `kbajpai/codeo` (or an adopting project) is a private GitHub repository, with the public unauthenticated path unchanged and `SHA256SUMS` verification never skipped.

**Architecture:** One small block of shell (token lookup and validation, a `curl -K -` config writer, a scoped git credential helper) is copied verbatim into the three scripts that cannot source each other (`install.sh`, the `codeo` host command, `codeo-container.sh`), and a test pins the copies byte-identical. With a token held, release files come from the GitHub Contents API with the token on `curl`'s stdin; git operations run under a credential helper set through `GIT_CONFIG_*` for that one process; the container clone gets the token through `docker exec -e GH_TOKEN` (no value in argv); an image whose remote build context Docker cannot fetch is built from a shallow sparse clone the host's git makes. With no token, every `curl`, `git` and `docker` argv is byte-identical to today's.

**Tech Stack:** bash (4.3 for `install.sh`; the shared block and the host scripts keep to bash 3.2 syntax, the `mac-check` job checks it), `curl` 7.58 or later, `git`, `gh`, `docker`; tests are the `tests/*.test.sh` files with PATH-shim stubs.

**Spec:** issue #456; decisions in `.codeo/456/plan.md` (Q1-Q6, all answered "(a)" with the engineer's tweaks, folded into *Decision record* and the Global Constraints below). No separate reference doc: the decision record is here and the user-facing behaviour lands in the documentation tasks.

## Decision record

**Context.** Every network access codeo makes assumes a public repository: `raw.githubusercontent.com` downloads (`install.sh` `cli_get`; the host command's `fetch_curl`, `upd_fetch`, `upd_fetch_sums`, `ensure_home`), unauthenticated `git ls-remote`/`clone`, a Docker daemon fetching a Git URL, and a container that clones before it has any credential helper. Taking `kbajpai/codeo` private is blocked on this. Tokens must never reach logs, `ps`, image layers, build arguments or labels.

**Decision.** Authenticate only when a token is held (`GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token`); otherwise change nothing. Files: Contents API (`Accept: application/vnd.github.raw`), token on stdin. Git: scoped `credential.https://github.com.helper`. Container clone: forward by name. Image: host-side fetch as a fallback.

| Decision | Chosen | Rejected, and why |
|---|---|---|
| File route (Q1) | Contents API when a token is held, public raw path when not | Try public first and retry on 404 (a private 404 looks like "no such file", and every private install pays a failed request); `gh api` only (`--cli-only` would need `gh`) |
| `SHA256SUMS` 404 (Q2) | Refuse when authenticated | Tolerate (a token without access also gives 404, which would silently turn verification off); probe `codeo` first (another request and branch for the same safety) |
| Host git (Q3) | `GIT_CONFIG_*` on the one process, `gh` helper or a `$GH_TOKEN` shell helper | `gh auth setup-git` on the host (edits `~/.gitconfig`) |
| Container clone (Q4) | `docker exec -e GH_TOKEN` plus helper variables | Sign in inside the container first (first private `codeo issue` fails); clone on the host and `docker cp` (bigger change, ownership fixes) |
| Image build (Q5) | Docker's export first, host shallow sparse clone on failure | BuildKit `--secret` (needs BuildKit, changes the pinned `docker build` argv); no fetch route (`codeo go <N>` stays broken) |

**Trade-offs.** Three copies of one block instead of a shared file: a shared file would have to join `SHA256SUMS`, `cli_paths`, `ensure_home` and `cmd_update`, and `codeo` is deliberately one self-contained file. The parity test is what keeps the copies honest. Trying Docker's export first costs one failed request on a private repository and keeps the public argv untouched.

**Consequences.** Easier: private adoption, no `~/.gitconfig` edits. Harder: three files to change together (the parity test fails when they drift). Revisit: `ensure_home` still does not check `SHA256SUMS` (it never did); the sandbox route still depends on the host's own git credentials; `codeo-init.sh` and `lib/codename.sh` stay unauthenticated (Q6).

```mermaid
flowchart TD
  A[a download or git operation] --> B{token held?<br/>GH_TOKEN, GITHUB_TOKEN, gh auth token}
  B -- no --> P[today's path, argv unchanged]
  B -- yes --> C{what}
  C -- release file --> D{CODEO_RAW_URL set?}
  D -- yes --> P
  D -- no --> E[Contents API, curl -K - on stdin]
  E --> F{SHA256SUMS 404?}
  F -- yes --> X[refuse, exit 1, nothing changed]
  F -- no --> V[verify every file as today]
  C -- git op --> G[subshell with GIT_CONFIG_* helper<br/>gh helper, or shell helper without gh]
  C -- container clone --> H[GH_TOKEN=... docker exec -e GH_TOKEN<br/>plus helper variables]
  C -- image build --> I[docker export first]
  I -- fails --> J[host shallow sparse clone, build from local dir]
```

## Global Constraints

- **Invariants:** `.invariants` is unset, so there is no document to check against.
- **No token, no change.** With no token held, `curl`, `git`, `docker`, `claude` and `gh` argv and environments are byte-identical to today's; the existing argv assertions (`tests/install.test.sh:342,351,1935`, `tests/codeo-command*.test.sh`, `tests/host-launch.test.sh`, `tests/owner.test.sh`) keep passing unedited, except where a stub must learn `-K -` or `gh auth token`.
- **Token handling (Q1, Q3, Q4).** Sources in order `GH_TOKEN`, `GITHUB_TOKEN`, `gh auth token` (only when `gh` is on `PATH`, 10 s bound, stderr discarded). A token is trimmed of surrounding whitespace and CR/LF and accepted only if it matches `^[A-Za-z0-9_.~+/=-]+$`; one that does not is ignored with one stderr line that names the variable and never its value, and the next source is tried (reject, not strip, so a token is never silently altered and no header or config line can be injected). The token reaches `curl` only as stdin to `-K -`, git only through a subshell's `export` (never `env VAR=value cmd`), and `docker exec` only as `GH_TOKEN="$gh_tok" docker exec -e GH_TOKEN` (no value in argv).
- **Where the token may go.** `api.github.com` (files) and `github.com` (git helper, scoped `credential.https://github.com.helper`, empty first value so no earlier helper runs first). Never to a `CODEO_RAW_URL` host: with it set, files are fetched unauthenticated as today.
- **Verification (Q2).** An authenticated `404` on `SHA256SUMS` is a refusal, exit 1, before any file is written, and says that a token without access to the repository also gives 404. The unauthenticated 404 note is unchanged. Every other rule of `cli_verify`/`upd_verify` is unchanged.
- **Nothing persists.** No write to the host's `~/.gitconfig`; no `docker build --build-arg` or `--secret`; no label, `docker run` argument or image layer carries a token; `docker exec -e` is used with a bare name only.
- **Shared block.** Delimited by `# gh-auth:begin` and `# gh-auth:end`; byte-identical in `install.sh`, `templates/containers/.devcontainer/codeo` and `templates/containers/.devcontainer/codeo-container.sh`; bash 3.2 syntax only (no `declare -A`, `mapfile`, `readarray`, `${x,,}`, `${x^^}`, `local -n`, `[[ -v`); message prefix from `gh_msg_prefix`; idempotent (`gh_token_load` loads once). `tests/gh-auth.test.sh` pins all three.
- **Rendered files.** Templates and `.devcontainer/scripts/*` are the sources. After editing a template: `bash scripts/containers.sh --stamp`, then `--force`, then `--check` (`tests/template-manifest.test.sh` and `tests/containers.test.sh` fail otherwise). `SHA256SUMS` is not edited (`tools/release.sh` writes it at release).
- **Out of scope, kept out:** flipping `kbajpai/codeo` private; non-GitHub hosts; #455 and #457; `scripts/codeo-init.sh`, `lib/codename.sh`, `scripts/wiki.sh`, `tools/release.sh` (Q6); the sandbox route's code (`.sbx/codeo-sandbox.sh` clones with the host's own git, documented only).
- **Proofs.** The one configured suite, `shell`, has no `filter`, so a task's proof is the suite's own command narrowed by file patterns, `bash tests/run.sh <pattern…>`; Task 9 runs it whole. No task needs a shared environment (`.environment.resource` is unset) or runs on the engineer's own host, so no task carries `Needs lease:` or `Runs on:`.
- **Documentation moved:** `docs/setting-up.md`, `docs/installing.md`, `docs/updating.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `.sbx/README.md`, the `codeo` and `install.sh` help text and `codeo.1` (Task 8). No wiki module is configured, so there are no wiki pages. `docs/quickstart.md` is deliberately untouched (`tests/install.test.sh:1676,1691` pin its install line).

## Review Focus

- A `GH_TOKEN` holding a newline, a quote or a second header line: ignored with a note, never echoed, no header injected (Task 1).
- `GITHUB_TOKEN` alone with no `gh` on `PATH` (`install.sh --cli-only`): files and `git ls-remote` both authenticate, via the shell helper (Tasks 1, 2).
- A caller who already exports `GIT_CONFIG_COUNT=1` with their own entry: that entry survives and ours is appended after it (Task 2).
- `CODEO_RAW_URL` set while a token is held: the token goes nowhere, and the run says unverified as today (Task 3).
- A token that cannot see the repository: `SHA256SUMS` 404 refuses before the first file is written, in both `install.sh` and `codeo update` (Tasks 1, 3).
- A private repository whose Docker export fails: the failed attempt's stderr is not shown unless the host fetch fails too, and the temporary clone is removed on every path (Task 5).

---

## File structure

- Modify `install.sh`: shared block; `cli_url`, `cli_curl`, `cli_why`, `cli_fetch_sums`; `remote_git`, `claude_at`/`claude_step`; `main` loads the token (Tasks 1-2).
- Modify `templates/containers/.devcontainer/codeo` (+ rendered `.devcontainer/codeo`): shared block; `src_url`, `fetch_src`; `ensure_home`, `ensure_tracker`, `upd_fetch`, `upd_fetch_opt`, `upd_fetch_sums`, `upd_git`, `branches_for`, and the two in-container `git fetch` calls of `rm`; help text and embedded man page (Tasks 3-4, 8).
- Modify `templates/containers/.devcontainer/codeo-container.sh` (+ rendered): shared block; `remote_ref`, `record_of`, `fetch_context_git`, `ensure_clone` (Task 5).
- Modify `.devcontainer/scripts/plugins.sh` (a source, edited in place) (Task 6) and `scripts/doctor.sh` (Task 7).
- Modify `templates/containers/.devcontainer/codeo.1` and `templates/containers.manifest` (stamp), and the rendered copies (Tasks 3, 5, 8).
- Create `tests/gh-auth.test.sh`; modify `tests/install.test.sh`, `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command.test.sh`, `tests/codeo-command-update.test.sh`, `tests/host-launch.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`.
- Documentation (Task 8) and `changelog.d/456.md`.

### Task 1: The shared block, and `install.sh` file downloads

**Files:**
- Modify: `install.sh`
- Create: `tests/gh-auth.test.sh`
- Test: `tests/gh-auth.test.sh`, `tests/install.test.sh`

**Interfaces:**
- Produces (in the block, used by Tasks 2-5), all taking `gh_msg_prefix` (e.g. `install:`) for messages:
  - `gh_token_load` — sets global `gh_tok` (empty when none); return 0 when a valid token is held; a second call does nothing.
  - `gh_curl_config` — prints the `curl -K -` config: `header = "Authorization: Bearer <tok>"`, `header = "Accept: application/vnd.github.raw"`, `header = "X-GitHub-Api-Version: 2022-11-28"`.
  - `gh_git_env <kind> [<first-index>]` — prints `NAME=VALUE` lines, never the token: `GIT_CONFIG_KEY_i`/`VALUE_i` = `credential.https://github.com.helper` / empty, `KEY_i+1`/`VALUE_i+1` = that key / the helper, `GIT_CONFIG_COUNT=i+2`; `kind` is `gh` (`!gh auth git-credential`) or `token` (`!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f`); `i` defaults to `${GIT_CONFIG_COUNT:-0}`.
  - `gh_git_run <cmd> [args…]` — runs `cmd` unchanged when `gh_tok` is empty; otherwise in a subshell that exports `GH_TOKEN="$gh_tok"` and `gh_git_env` (kind `gh` when `gh` is on `PATH`, else `token`).
- Produces in `install.sh`: `cli_url <repo-path>` (API URL `https://api.github.com/repos/kbajpai/codeo/contents/<path>?ref=<tag>` when `gh_tok` is set, today's raw URL otherwise); `cli_curl` feeds `gh_curl_config` to `curl -K -` when `gh_tok` is set and otherwise runs today's argv with `</dev/null`.

- [ ] **Step 1: Write the failing tests.** `tests/gh-auth.test.sh` extracts the block from `install.sh` (between the markers) and sources it in a scratch environment: `t_token_precedence` (`GH_TOKEN` beats `GITHUB_TOKEN` beats a stub `gh auth token`; none → `gh_tok` empty, return 1), `t_token_trimmed_and_validated` (trailing newline trimmed; embedded newline, `"` and space rejected with a stderr line that names `GH_TOKEN` and does not contain the value; the next source is then tried), `t_curl_config_shape` (exactly the three header lines; the token appears once), `t_git_env_shape` (COUNT 2, empty VALUE_0, helper for both kinds, no token in the output), `t_git_env_continues_count` (`GIT_CONFIG_COUNT=1` in the environment gives indices 1 and 2, COUNT 3), `t_git_run_scopes_the_token` (inside `gh_git_run bash -c 'printf %s "$GH_TOKEN"'` the token is visible, afterwards the caller's environment has no `GH_TOKEN`; with `gh_tok` empty the command is run bare), `t_block_is_bash32_clean` (none of the forbidden constructs in the block). In `tests/install.test.sh`: extend the `curl` stub to read `-K -` stdin into `$STUB_DIR/curl-stdin` (never to stdout) and to serve `https://api.github.com/repos/kbajpai/codeo/contents/<path>?ref=<tag>` from the same release fixture; add `t_private_cli_install_authenticated` (`GH_TOKEN` set, `--cli-only`: every `curl-calls` URL is the API form and none is `raw.githubusercontent.com`, `curl-stdin` holds the bearer header, the files are installed and verified against `SHA256SUMS`), `t_private_token_never_leaks` (a failing run with `HTTP 500` and a tampered-hash run: the token is in none of stdout, stderr, `curl-calls`, `git-calls`, `calls`), `t_private_sums_404_refuses` (no `SHA256SUMS` in the fixture: exit 1, message names the 404 and a token without access, nothing written under `~/.local` or `CODEO_HOME`), `t_private_401_hints_at_the_token` (`HTTP 401` message ends with a hint to check `GH_TOKEN`, `GITHUB_TOKEN` or `gh auth login`), `t_private_bad_token_falls_back_public` (token with a quote: one note, the run is the public run), `t_public_run_sends_no_auth` (no token: `curl-stdin` absent and argv as before). Add the cases to each file's `cases=( … )`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh gh-auth install`. Expected: FAIL for the new cases (block missing, no API URLs).
- [ ] **Step 3: Implement** the block in `install.sh` (a section between `# gh-auth:begin` and `# gh-auth:end` placed before `resolve_release`, `gh_msg_prefix=install:`), then `cli_url`, `cli_curl`, `cli_get` (builds the URL with `cli_url`), `cli_why` (appends the token hint on 401 and 403 when `gh_tok` is set), and `cli_fetch_sums` (when `gh_tok` is set and `cli_get` answers 404: `die "could not fetch SHA256SUMS: HTTP 404 (a token without access to kbajpai/codeo also gives 404); nothing changed"` instead of returning 1). `main` calls `gh_token_load` before `resolve_release`. An optional helper's 404 stays "not in <tag>; skipped": the sums were fetched, so the token has access. The help text gains a `GH_TOKEN`/`GITHUB_TOKEN` line under ENVIRONMENT.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh gh-auth install script-help`. Expected: no FAIL lines, exit 0.
- [ ] **Step 5: Commit** `install.sh tests/gh-auth.test.sh tests/install.test.sh` as `feat(install): fetch release files from private repositories (#456)`.

**Proof of done:** `bash tests/run.sh gh-auth install script-help` exits 0.

### Task 2: `install.sh` git operations and plugin installs

**Files:**
- Modify: `install.sh` (`remote_git`, `claude_at`, `claude_step`)
- Test: `tests/install.test.sh`

**Interfaces:**
- Consumes: `gh_git_run` (Task 1).
- Produces: `remote_git` and every `claude` invocation run under `gh_git_run`, so `git ls-remote` and the clone `claude plugin marketplace add` makes inherit the scoped helper.

- [ ] **Step 1: Write the failing tests** in `tests/install.test.sh`; the `git` and `claude` stubs record the `GIT_CONFIG_*` and presence of `GH_TOKEN` in their environment to `$STUB_DIR/git-env` and `$STUB_DIR/claude-env` (the token itself is written to those two files only, and the leak assertions exclude them): `t_private_git_uses_scoped_helper` (token held, `gh` stub on `PATH`: `ls-remote` ran with COUNT 2, an empty VALUE_0 and `!gh auth git-credential`), `t_private_git_without_gh_uses_shell_helper` (`PATH` without `gh`, `GITHUB_TOKEN` only, `--cli-only`: helper is the `$GH_TOKEN` shell helper), `t_private_git_keeps_callers_config` (`GIT_CONFIG_COUNT=1` plus a `GIT_CONFIG_KEY_0`/`VALUE_0` pair of the caller's: both survive, ours are indices 1 and 2), `t_private_marketplace_add_sees_the_helper` (the `claude` stub, run for `plugin marketplace add kbajpai/codeo@<tag>`, sees the helper variables and `GH_TOKEN`), `t_private_writes_no_gitconfig` (the scratch `HOME` has no `.gitconfig` and no `.config/git` afterwards), `t_public_git_env_untouched` (no token: no `GIT_CONFIG_*` in either stub's environment, `git-calls` and `calls` argv as before).
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh install`. Expected: the six cases FAIL.
- [ ] **Step 3: Implement** `remote_git` as `gh_git_run` around its existing `timeout … git` call, and `claude_at`/`claude_step` as `gh_git_run` around their existing `claude` call (working directory and `</dev/null` unchanged).
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh install`. Expected: exit 0.
- [ ] **Step 5: Commit** `install.sh tests/install.test.sh` as `feat(install): authenticate git and plugin installs for private repositories (#456)`.

**Proof of done:** `bash tests/run.sh install` exits 0.

### Task 3: The host command's file downloads

**Files:**
- Modify: `templates/containers/.devcontainer/codeo`, `templates/containers.manifest`, the rendered `.devcontainer/codeo` and `.devcontainer/codeo.1` (by `containers.sh`), `tests/gh-auth.test.sh`
- Modify: `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command.test.sh`, `tests/codeo-command-update.test.sh`
- Test: the same files

**Interfaces:**
- Consumes: the Task 1 block, copied verbatim with `gh_msg_prefix=codeo:`.
- Produces: `src_url <ref> <repo-path>` (`CODEO_RAW_URL` set → `${CODEO_RAW_URL%/}/<path>`; `gh_tok` held → `https://api.github.com/repos/@REPO_SLUG@/contents/<path>?ref=<ref>`; else `https://raw.githubusercontent.com/@REPO_SLUG@/<ref>/<path>`); `fetch_src <ref> <repo-path> <curl-args…>` (runs `fetch_curl` with the URL last, adding `-K -` and `gh_curl_config` on stdin only when `gh_tok` is held and `CODEO_RAW_URL` is unset); `gh_token_load` is called lazily by `src_url`.

- [ ] **Step 1: Write the failing tests.** Extend the lib's `curl` stub: capture `-K -` stdin to `$cm_dir/curl-stdin`, serve the API URL form from the same `body_<file>` fixtures, and make its `gh` stub answer `auth token` with nothing and exit 1 unless the test sets a token. Cases: `t_update_private_fetches_through_the_api` (token held: `codeo update` fetches `SHA256SUMS`, the seven scripts and `codeo.1` from `api.github.com/repos/acme/widgets/contents/<f>?ref=<tag>`, verifies them, the token is in no `calls` line), `t_update_private_sums_404_refuses` (exit 1, `nothing changed`, no file replaced, message names the 404), `t_update_raw_url_never_gets_the_token` (`CODEO_RAW_URL` set, token held: no `-K`, no `curl-stdin`, note "downloads were not verified" as before), `t_ensure_home_private` (missing helper downloaded through the API with `ref` the base branch, mode 755), `t_ensure_tracker_private`, `t_public_downloads_unchanged` (no token: the existing `^curl --connect-timeout 10 --max-time 60 -fsSL -o …raw.githubusercontent.com…` assertions are untouched and pass). In `tests/gh-auth.test.sh` add `t_block_matches_install_sh` (the template's block equals `install.sh`'s, byte for byte).
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh gh-auth codeo-command`. Expected: the new cases FAIL.
- [ ] **Step 3: Implement** the block, `src_url` and `fetch_src` in the template and switch `ensure_home`, `ensure_tracker`, `upd_fetch`, `upd_fetch_opt` and `upd_fetch_sums` to `fetch_src` (refs: the base branch for `ensure_home`/`ensure_tracker`, `$upd_tag` or the branch for `upd`). In `upd_fetch_sums`, a 404 with `gh_tok` held and `CODEO_RAW_URL` unset dies as in `cli_fetch_sums` (message prefix `codeo update:`). `upd_base` stays for messages. Then `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh gh-auth codeo-command template-manifest containers`. Expected: exit 0.
- [ ] **Step 5: Commit** the template, `templates/containers.manifest`, the rendered files and the tests as `feat(codeo): download and update from private repositories (#456)`.

**Proof of done:** `bash tests/run.sh gh-auth codeo-command template-manifest containers` exits 0 and `bash scripts/containers.sh --check` prints no line other than `ok`.

### Task 4: The host command's git operations

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (+ rendered, manifest)
- Test: `tests/codeo-command-update.test.sh`, `tests/codeo-command.test.sh`

**Interfaces:**
- Consumes: `gh_git_run` (Task 1).
- Produces: `upd_git` and the `git clone --bare`/`git fetch` of `branches_for` run under `gh_git_run`; the two `docker exec … git -C … fetch` calls in `rm`'s proof checks, when they contact `origin`, run as `GH_TOKEN="$gh_tok" docker exec -e GH_TOKEN <-e pairs from gh_git_env gh 0>` when `gh_tok` is held.

- [ ] **Step 1: Write the failing tests** (the git stub records `GIT_CONFIG_*` and `GH_TOKEN` presence to `$cm_dir/git-env`): `t_update_ls_remote_uses_scoped_helper`, `t_issue_branch_lookup_uses_scoped_helper` (`branches_for` clone and fetch), `t_rm_proof_fetch_forwards_the_token_by_name` (the recorded `docker exec` argv contains `-e GH_TOKEN` and no token), `t_git_paths_unchanged_without_a_token` (argv and environment as before).
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh codeo-command`. Expected: the new cases FAIL.
- [ ] **Step 3: Implement** the wrappers; keep the 20 s bound and `GIT_TERMINAL_PROMPT=0`. Re-render (`--stamp`, `--force`).
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh codeo-command template-manifest containers`. Expected: exit 0.
- [ ] **Step 5: Commit** as `feat(codeo): authenticate the host command's git operations (#456)`.

**Proof of done:** `bash tests/run.sh codeo-command template-manifest containers` exits 0.

### Task 5: Container builds and in-container clones

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh` (+ rendered, manifest), `tests/gh-auth.test.sh`
- Test: `tests/host-launch.test.sh`, `tests/owner.test.sh`, `tests/gh-auth.test.sh`

**Interfaces:**
- Consumes: the block (`gh_msg_prefix=codeo-container:`).
- Produces: `fetch_context_git <ref> <dest-dir>` (shallow sparse clone, `git clone --depth 1 --filter=blob:none --sparse --branch "$ref" "$repo_url" "$dest/src"` then `git -C "$dest/src" sparse-checkout set .devcontainer`, both under `gh_git_run` with `GIT_TERMINAL_PROMPT=0`; return 0 and leave `$dest/src/.devcontainer/Dockerfile`, else non-zero).

- [ ] **Step 1: Write the failing tests** (docker stub logs every argv to `calls` and records its environment for `exec` to `docker-env`): `t_private_remote_ref_uses_the_helper`; `t_private_build_falls_back_to_a_host_clone` (docker export fails, token held: a `git clone --depth 1 --filter=blob:none --sparse` ran, `docker build` was given the local `.devcontainer` directory, the three `--label` options are as before, the Dockerfile hash label is set, and the clone's temporary directory no longer exists); `t_private_build_hides_the_failed_export` (stderr of the failed export is absent when the host clone succeeds, present when it also fails); `t_public_build_keeps_the_remote_context` (docker export succeeds: no `git clone` ran); `t_private_clone_forwards_the_token_by_name` (the clone's `docker exec` argv has `-e GH_TOKEN` and the four `-e GIT_CONFIG_*=` pairs, `docker-env` has the token, nothing in `calls` does); `t_no_token_clone_argv_unchanged`; `t_no_credential_in_any_docker_argument` (`--build-arg`, `--secret`, labels, `run` arguments carry no token). In `tests/gh-auth.test.sh` extend the parity case to this file.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh gh-auth host-launch owner`. Expected: the new cases FAIL.
- [ ] **Step 3: Implement.** `remote_ref` runs its `git ls-remote` under `gh_git_run`. `record_of` keeps the Docker export first; when it fails and `gh_tok` is held it holds back the export's stderr, calls `fetch_context_git "$ref" "$export_dir"`, and on success sets `build_context` to `$export_dir/src/.devcontainer` and hashes its Dockerfile as today; on failure it prints the held stderr. `cleanup_export` removes the whole `export_dir` (including `src`). `ensure_clone` runs `GH_TOKEN="$gh_tok" docker exec -e GH_TOKEN` with `-e` pairs from `gh_git_env gh 0` when `gh_tok` is held, otherwise its present argv. Re-render.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh gh-auth host-launch owner image-check template-manifest containers`. Expected: exit 0.
- [ ] **Step 5: Commit** as `feat(container): build and clone private repositories without persisting credentials (#456)`.

**Proof of done:** `bash tests/run.sh gh-auth host-launch owner image-check template-manifest containers` exits 0.

### Task 6: `plugins.sh` configures git auth first

**Files:**
- Modify: `.devcontainer/scripts/plugins.sh`, `templates/containers.manifest` (stamp)
- Test: `tests/devcontainer.test.sh`

**Interfaces:**
- Produces: `git_auth` in `plugins.sh`: when `gh auth status` succeeds (output discarded) run `gh auth setup-git`, failure not fatal; called before the first network call (`base_config`, the `plugin.sha` check, the pin check, `claude_out plugin marketplace add`).

- [ ] **Step 1: Write the failing tests** in `tests/devcontainer.test.sh` (the stub `gh` logs to `gh-calls`, the stub `claude` and `git` log to `calls` with a shared sequence number): `t_plugins_sets_up_git_auth_before_the_first_fetch` (`gh auth setup-git` precedes the first `git ls-remote` and the first `plugin marketplace add`), `t_plugins_skips_setup_when_gh_is_not_logged_in` (no `setup-git`, run continues), `t_plugins_survives_a_failing_setup_git`.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh devcontainer`. Expected: the new cases FAIL.
- [ ] **Step 3: Implement** `git_auth` and its call; then `bash scripts/containers.sh --stamp` (the script is a managed source).
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh devcontainer template-manifest plugin-allow`. Expected: exit 0.
- [ ] **Step 5: Commit** as `feat(plugins): set up git credentials before installing from a private marketplace (#456)`.

**Proof of done:** `bash tests/run.sh devcontainer template-manifest plugin-allow` exits 0.

### Task 7: The `plugin-pin` remedy

**Files:**
- Modify: `scripts/doctor.sh` (line 306)
- Test: `tests/doctor.test.sh`

**Interfaces:** the remedy text keeps its public command and gains, on the same report line, `; for a private repository: gh api repos/${pin_repo:-kbajpai/codeo}/contents/install.sh?ref=main -H 'Accept: application/vnd.github.raw' | bash -s -- --plugin-only --version $pin_ref`.

- [ ] **Step 1: Write the failing test** `doctor_plugin_pin_remedy_has_a_private_form`: the line holds the public substring unchanged, `for a private repository: gh api repos/kbajpai/codeo/contents/install.sh?ref=main`, and with a configured repo `repos/acme/codeo/contents/`; the report's line count stays 21.
- [ ] **Step 2: Run to verify it fails.** Run: `bash tests/run.sh doctor`. Expected: the new case FAILs.
- [ ] **Step 3: Implement** the text change.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh doctor`. Expected: exit 0.
- [ ] **Step 5: Commit** as `feat(doctor): private-repository form of the plugin-pin remedy (#456)`.

**Proof of done:** `bash tests/run.sh doctor` exits 0.

### Task 8: Documentation, help text, man page and changelog

**Files:**
- Modify: `docs/setting-up.md`, `docs/installing.md`, `docs/updating.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `.sbx/README.md`, the `codeo update`/`install.sh` help and `templates/containers/.devcontainer/codeo.1` with its embedded copy in the `codeo` template (regenerate with the tool `tests/man-embed.test.sh` names), rendered copies
- Create: `changelog.d/456.md`
- Test: `tests/man-embed.test.sh`, `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, `tests/links.test.sh`, `tests/readme.test.sh`, `tests/install.test.sh`

**Interfaces:** documents what Tasks 1-7 produce; names no new option. Cases added: `t_docs_describe_private_repositories` in `tests/install.test.sh` (each of the four pages the issue names contains `GH_TOKEN`, `GITHUB_TOKEN`, `gh auth token` and `SHA256SUMS`; `docs/setting-up.md` no longer says the repository must be public or that the downloads "use no credentials"), `t_help_names_the_token_variables` (`install.sh --help` and `codeo update --help`).

- [ ] **Step 1: Write the failing tests** above, then run `bash tests/run.sh install codeo-help man-embed` and see them fail.
- [ ] **Step 2: Write the documentation** (what each page must say afterwards):
  - `docs/setting-up.md`, the *The repository is public* bullet (line 118): becomes *Private repositories work when you are signed in*. It states: a token is `GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token`; with one, release files come from the GitHub Contents API, git runs under a scoped credential helper, the container clone gets the token for that one command, and the image is built from a clone the host's git makes when Docker cannot fetch the Git URL; with none, the public path is unchanged; `CODEO_RAW_URL` never receives the token; the token never reaches image layers, build arguments, labels or logs; the sandbox route clones with the host's own git and needs its credentials (`gh auth setup-git` or a helper). The `codeo-init.sh` private-repository note and the `curl … | bash` lines (128, 190) get the `gh api … | bash` form beside them.
  - `docs/installing.md`: prerequisites say `gh` is optional for `--cli-only`; a *Private repositories* subsection with the authenticated one-liner (`gh api repos/<owner>/<repo>/contents/install.sh?ref=<tag> -H 'Accept: application/vnd.github.raw' | bash -s -- --cli-only`), the token order, and the refusal on a `SHA256SUMS` 404; the trust-table rows for `install.sh` and `codeo update` (234-235) say what authenticated runs verify.
  - `docs/updating.md`: the `SHA256SUMS` flowchart (line 154) gains the token branch and the refusal (Mermaid: token held? → API route → `SHA256SUMS` 404? → refuse); line 221 says an authenticated 404 refuses and `CODEO_RAW_URL` is unauthenticated.
  - `docs/troubleshooting.md`: the `plugin-pin` example (line 335) shows the private form; a new entry *`could not fetch SHA256SUMS: HTTP 404` with a token set* (token lacks access: check `gh auth status`, `GH_TOKEN`, repository access).
  - `.devcontainer/README.md` (671-681): *Where the `codeo` command downloads from* and *The repository must be public* become the private-repository behaviour; the label table (line 162) states no label carries a credential; the build-context section (`which Dockerfile a build uses`) gains the host-clone fallback.
  - `.sbx/README.md`: one paragraph that the sandbox clone uses the host's git credentials, alongside the existing `sbx secret set github` text.
  - `changelog.d/456.md`: `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes, with a step: run `bash <plugin>/scripts/containers.sh --force` in each project, then `codeo update` on every host` (the rendered container files change), then one bullet per user-visible change ending `(#456)`.
- [ ] **Step 3: Regenerate** the man page embed and render: `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`.
- [ ] **Step 4: Run to verify it passes.** Run: `bash tests/run.sh install codeo-help man-embed manpage links readme env-docs template-manifest containers changelog`. Expected: exit 0.
- [ ] **Step 5: Commit** as `docs: private-repository support (#456)`.

**Proof of done:** `bash tests/run.sh install codeo-help man-embed manpage links readme env-docs template-manifest containers changelog` exits 0.

### Task 9: Whole-suite verification

**Files:** none changed unless a check fails.

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: exit 0, no `FAIL` line.
- [ ] **Step 2: Run** `bash tools/shellcheck.sh`. Expected: exit 0 (the block is in three files; fix any finding in all three copies and re-run the parity test).
- [ ] **Step 3: Run** `bash scripts/containers.sh --check`. Expected: every line `containers: ok <path>`, exit 0.
- [ ] **Step 4: Check the acceptance criteria by hand against the tests:** criterion 1 → Tasks 1-2; 2 → Task 3; 3 → Tasks 4-5; 4 → Tasks 2 and 6; 5 → Task 8; 6 → this task.
- [ ] **Step 5: Commit** any fixes as `fix: …`; otherwise nothing to commit.

**Proof of done:** `bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check` exits 0.

## Self-review

- **Acceptance criteria:** (1) `install.sh` in all three modes against a stubbed private repository, without leaks: Tasks 1-2 (`t_private_cli_install_authenticated`, `t_private_token_never_leaks`; `--plugin-only` is covered by `t_private_marketplace_add_sees_the_helper`). (2) `codeo update` and `ensure_home` with the public fallback: Task 3. (3) Container builds and in-container clones without credentials in layers, build arguments or labels: Task 5 (`t_no_credential_in_any_docker_argument`). (4) `plugins.sh` and `install.sh` configure git auth first: Tasks 2 and 6. (5) The four documents: Task 8. (6) The three commands: Task 9.
- **Documentation moved:** the pages in Task 8 only; no wiki module, no page under `docs/quickstart.md`.
- **Consistent names:** `gh_tok`, `gh_msg_prefix`, `gh_token_load`, `gh_curl_config`, `gh_git_env`, `gh_git_run`, `cli_url`, `src_url`, `fetch_src`, `fetch_context_git`, `git_auth` are defined where first produced and used unchanged after.
- **My calls to check at review (not asked):** an invalid token is rejected, not stripped; the Docker export is tried first and the host clone is its fallback; `ensure_home` stays unverified as today; `rm`'s in-container fetches also get the forwarded token (Task 4); the sandbox route gets documentation only.

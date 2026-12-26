# Plan: Bundle Host CLI Scripts in Verified Releases & Read Executable Config/Overlays from Base Branch (#609)

## Goal

Close host-side arbitrary code execution vectors when working in multi-developer or untrusted repositories:

1. **Bundle and checksum-verify all host CLI scripts (`codeo-worktree.sh` included), stop per-project downloads from adopter repositories, and require explicit registration before CWD host execution.**
2. **Read executable skill overlays (`.codeo/overlays/<skill>.md`) and intake lease/environment hooks (`.environment.hooks.*`, `.hooks.onLeaseChange`) strictly from committed `origin/<baseBranch>` by default.**
3. **Make `/codeo:doctor` read-only by default, restrict `review.*.command` to bare executable names on `PATH` (forbidding `/`), and require user-local opt-in rather than working-tree `review.crossEngine: true`.**

## Architecture & Key Decisions

### 1. Host CLI Script Bundling, Parameterization, and Project Registration

- **Include `.devcontainer/codeo-worktree.sh` in release verification:**
  - Add `.devcontainer/codeo-worktree.sh` to `COVERED` in `tools/release.sh` (10 covered files total), `cli_paths` in `install.sh` (9 CLI files, skipping on 404 for older releases only when absent from `SHA256SUMS`), and `cmd_update` (`for f in ...`, `cmp_names`, `upd_swap`, `fetch_total=9`) in `templates/containers/.devcontainer/codeo`.
  - Update `templates/containers/.devcontainer/codeo.1` and `install.sh` help text (seven helper scripts including `codeo-worktree.sh`) and re-embed the man page via `tools/man-embed.sh`.
- **Stop downloading/executing per-project host scripts from external/adopter repositories:**
  - Parameterize `templates/containers/.devcontainer/codeo-container.sh` (`CODEO_PROJECT_CODENAME`, `CODEO_BASE_BRANCH`, existing `CODEO_REPO_URL`) and `templates/containers/.sbx/codeo-sandbox.sh` (`CODEO_PROJECT_CODENAME`, existing `CODEO_REPO_URL`) cleanly (Bash 3.2 portable, validating codename/branch), matching `codeo-worktree.sh`.
  - In `templates/containers/.devcontainer/codeo`:
    - Separate `script_home()` (where verified release-bundled scripts live: `CODEO_HOME` when explicitly pinned, else `default_home_for "$proj_builtin_codename"`) from `home_dir()` (per-project isolated data/state directory: `CODEO_HOME` if set, else `default_home_for "$proj_codename"`).
    - `run_script` always executes scripts from `script_home()` (never an adopter repo's per-project copy), passing `CODEO_PROJECT_CODENAME="$proj_codename"`, `CODEO_BASE_BRANCH="$proj_base_branch"`, `CODEO_REPO_URL="${CODEO_REPO_URL:-https://github.com/$proj_repo_slug.git}"`, and `CODEO_HOME="$(home_dir)"`, while running in `$(home_dir)` for isolated state/clones.
    - `ensure_home` and `ensure_tracker` never download scripts from external project repositories (`proj_codename != proj_builtin_codename`): for external projects they verify the required script exists in `script_home()` and die pointing to `codeo update` / `install.sh` if missing.
    - `cmd_update` always updates the verified release-bundled `codeo` CLI and its seven helper scripts in `script_home()` from `codeo`'s own verified release (`proj_builtin_*`), never downloading unverified helper scripts from adopter repositories.
  - In `templates/containers/.devcontainer/codeo-serve.sh`:
    - Remove `ensure_project_scripts()` completely.
    - `project_lookup` keeps `conf_container_script` pointing to the host's own verified `codeo-container.sh` (from `serve.conf`, or beside `codeo-serve.sh`), never a per-project downloaded copy.
    - `do_start` invokes the verified `conf_container_script` with `CODEO_PROJECT_CODENAME="$req_codename"`, `CODEO_BASE_BRANCH="$proj_base_branch"`, `CODEO_REPO_URL="$conf_repo_url"`, `CODEO_SERVE_HOME="$(serve_home)"`.
- **Require explicit project registration (`projects.json`) for CWD auto-detection:**
  - In `project_detect_cwd()` (`templates/containers/.devcontainer/codeo`):
    - Match enclosing `.codeo/config.json` directory against registered `projects.json` entries (by normalized `path`, or by `codename` + matching `repo` / `origin` when registered bare without `path`), loading `codename`, `repo`, and `baseBranch` strictly from `projects.json` (never trusting working-tree edits on an unmerged PR branch).
    - Allow unregistered built-in checkout only when its config and git `origin` match `@CODENAME@` / `@REPO_SLUG@`, always using built-in constants.
    - Refuse unregistered repositories that contain `.codeo/config.json` (or PR branches that hijack `codename`/`repo`) with an actionable error telling the user to review `.codeo/config.json` and run `codeo project add <dir>`.

### 2. Base-Branch Overlays and Intake Hooks

- **`scripts/overlay.sh`:**
  - Read `.codeo/overlays/<skill>.md` from committed `origin/<baseBranch>` by default (resolving base branch from `origin/HEAD` when available so an unmerged PR editing `.codeo/config.json`'s `baseBranch` cannot redirect the lookup, falling back to `.codeo/config.json`'s `baseBranch` only when `origin/HEAD` is unset).
  - Support explicit developer opt-in `--allow-working-tree` or `CODEO_ALLOW_WORKING_TREE_OVERLAYS=1` to read the working-tree overlay when testing overlay edits on a branch.
  - When reading from `origin/<baseBranch>`:
    - If `origin/<baseBranch>` holds the overlay and the working tree differs, print a warning on stderr and still output the committed `origin/<baseBranch>` section.
    - If `origin/<baseBranch>` lacks the overlay but the working tree has one, warn on stderr and exit 3 (do not return unmerged working-tree content).
    - If `origin/<baseBranch>` does not exist and a working-tree overlay exists, fail closed (exit 1) with guidance rather than reading the unverified file.
- **`scripts/intake.sh`:**
  - Read `.environment.hooks.*` (`run_hook`) and `.hooks.onLeaseChange` (`lease_changed`) from committed `origin/<baseBranch>:.codeo/config.json` by default (resolving base branch via `origin/HEAD` first).
  - Warn on stderr when the working-tree hook differs from `origin/<baseBranch>`, and fail closed (refuse to execute) when `origin/<baseBranch>:.codeo/config.json` is unavailable while a working-tree hook is configured.
  - Support explicit developer opt-in `CODEO_ALLOW_WORKING_TREE_HOOKS=1` to test local hook edits.

### 3. Read-Only `/codeo:doctor`, Bare `review.*.command`, and User-Local `crossEngine` Opt-In

- **`scripts/doctor.sh`:**
  - Add `--run-probes` flag (`usage: doctor.sh [--markdown] [--run-probes]`).
  - Do not execute `.suites[].preflight` by default (read-only mode); skip with an explicit note/unverified status unless `--run-probes` is passed.
  - Do not execute working-tree `.devcontainer/scripts/home-launch.sh` or `.devcontainer/scripts/image-check.sh` unless `--run-probes` is passed OR the file's blob hash matches committed `origin/<baseBranch>:.devcontainer/scripts/<name>`; otherwise report `unverified` explaining how to opt in.
  - Validate both `review.agy.command` and `review.claude.command` (rejecting any `/` path).
- **Restrict `review.*.command` to bare executable names on `PATH`:**
  - In `scripts/review.sh` (`backend_command`), reject any `review.<backend>.command` containing `/` (as well as `.`, `..`, whitespace, or control chars) with exit 2.
  - In `scripts/gate.sh` (`review_prepare`), reject any `/` in `review.<backend>.command` (both relative and absolute paths).
- **Require user-local opt-in for cross-engine execution:**
  - In `lib/engine.sh` (`codeo_cross_engine_status`), ignore working-tree `.codeo/config.json`'s `review.crossEngine: true` as an authorization grant (while still validating its boolean type if present so malformed configs fail doctor).
  - Authorize cross-engine calls only via user-local `CODEO_CROSS_ENGINE` env var or `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/review.json` (`{"crossEngine": true}`).
  - Update refusal messages in `lib/engine.sh` and `scripts/doctor.sh` accordingly.

## Implementation Steps

1. Update `tools/release.sh`, `install.sh`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-worktree.sh`, and `templates/containers/.sbx/codeo-sandbox.sh`. Run `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
2. Update `scripts/overlay.sh` and `scripts/intake.sh` for base-branch overlay/hook reads and explicit opt-ins.
3. Update `lib/engine.sh`, `scripts/review.sh`, `scripts/gate.sh`, and `scripts/doctor.sh` for read-only doctor probes, bare `review.*.command`, and user-local cross-engine opt-in.
4. Update docs (`docs/configuration.md`, `docs/extension-points.md`, `docs/review-engine.md`, `docs/updating.md`, `docs/installing.md`), `tests/env-allow.tsv` (if needed), and add `changelog.d/609.md`.
5. Update affected tests and add thorough security regression tests across `tests/install.test.sh`, `tests/release.test.sh`, `tests/codeo-command*.test.sh`, `tests/serve-multiproject.test.sh`, `tests/overlay.test.sh`, `tests/intake-lease.test.sh`, `tests/doctor*.test.sh`, `tests/review*.test.sh`, `tests/agy-host-mode.test.sh`, `tests/gate.test.sh`, etc.
6. Verify full test suites, `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh` / BSD checks, `tests/env-docs.test.sh`, `tests/git-env.test.sh`, `scripts/overlap.sh --outside 609 --base origin/main`, and `scripts/dossier-check.sh .codeo/609`.

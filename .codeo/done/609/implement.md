# Issue #609 — implement

| | |
|---|---|
| Issue | [#609](https://github.com/kbajpai/codeo/issues/609) — Bundle host CLI scripts in verified releases and read executable config/overlays from base branch |
| Branch | `feat/609-bundle-host-cli-scripts-verified` |
| Updated | 2026-12-26 |

## Where this stands

Implemented and verified across all requirements and acceptance criteria. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Summary of changes:

1. **Bundle and checksum-verify all host CLI scripts (`SHA256SUMS`, `install.sh`, `codeo`, `codeo-serve.sh`, `tools/release.sh`):**
   - Added `.devcontainer/codeo-worktree.sh` to `COVERED` in `tools/release.sh`, `cli_paths` in `install.sh`, and `cmd_update` in `templates/containers/.devcontainer/codeo` (with 404 skip only when omitted from `SHA256SUMS` on older releases).
   - Parameterized `templates/containers/.devcontainer/codeo-container.sh` (`CODEO_PROJECT_CODENAME`, `CODEO_BASE_BRANCH`, `CODEO_REPO_URL`) and `templates/containers/.sbx/codeo-sandbox.sh` (`CODEO_PROJECT_CODENAME`, `CODEO_REPO_URL`) with Bash 3.2 validation and documented them in `ENVIRONMENT`.
   - Removed per-project remote script downloading from `templates/containers/.devcontainer/codeo` (`ensure_home`, `run_script`, `cmd_update`) and removed `ensure_project_scripts` from `templates/containers/.devcontainer/codeo-serve.sh`; both execute the verified release-bundled helpers from `script_home()` parameterized by project config.
   - Hardened `project_detect_cwd()` in `templates/containers/.devcontainer/codeo` to require explicit registration in `projects.json` (`codeo project add`), reading `codename`, `repo`, and `baseBranch` from `projects.json` rather than working-tree `.codeo/config.json`, while preserving the built-in `codeo` checkout when its config and origin match.
   - Updated `templates/containers/.devcontainer/codeo.1`, re-embedded the man page via `tools/man-embed.sh`, and stamped/rendered container templates via `scripts/containers.sh --stamp && --force && --check`.

2. **Read executable overlays and hooks from committed `origin/<baseBranch>` (`scripts/overlay.sh`, `scripts/intake.sh`):**
   - Updated `scripts/overlay.sh` to read `.codeo/overlays/<skill>.md` from committed `origin/<baseBranch>` (resolving base via `origin/HEAD` first), warning on working-tree drift, ignoring unmerged working-tree-only overlays, failing closed when `origin/<baseBranch>` is absent with a working-tree overlay present, and supporting explicit developer opt-in via `--allow-working-tree` or `CODEO_ALLOW_WORKING_TREE_OVERLAYS=1`.
   - Updated `scripts/intake.sh` to read `.environment.hooks.*` and `.hooks.onLeaseChange` from committed `origin/<baseBranch>:.codeo/config.json` by default, with explicit opt-in via `CODEO_ALLOW_WORKING_TREE_HOOKS=1`.

3. **Make `/codeo:doctor` read-only by default & lock down `review.*.command` and `review.crossEngine` (`scripts/doctor.sh`, `scripts/review.sh`, `scripts/gate.sh`, `lib/engine.sh`):**
   - Updated `scripts/doctor.sh` to skip `.suites[].preflight` by default (reporting unverified unless `--run-probes` is passed) and skip working-tree `.devcontainer/scripts/{home-launch,image-check}.sh` unless `--run-probes` is passed or the working-tree blob matches `origin/<trusted_base>`.
   - Restricted `review.agy.command` and `review.claude.command` to bare executable names on `PATH` (forbidding `/`, `.`, `..`, whitespace, and control characters) in `scripts/review.sh`, `scripts/doctor.sh`, and `scripts/gate.sh`.
   - Updated `lib/engine.sh` so working-tree `review.crossEngine: true` never authorizes cross-engine execution; cross-engine review requires user-local opt-in via `CODEO_CROSS_ENGINE=1` or `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/review.json`.

4. **Documentation, changelog, and tests:**
   - Updated `docs/configuration.md`, `docs/extension-points.md`, `docs/review-engine.md`, `docs/updating.md`, `docs/installing.md`, and added `changelog.d/609.md`.
   - Added security regression tests across `tests/install.test.sh`, `tests/release.test.sh`, `tests/codeo-command-project.test.sh`, `tests/serve-multiproject.test.sh`, `tests/overlay.test.sh`, `tests/intake-lease.test.sh`, `tests/doctor.test.sh`, `tests/doctor-2.test.sh`, `tests/doctor-3.test.sh`, `tests/review.test.sh`, `tests/review-claude.test.sh`, `tests/agy-host-mode.test.sh`, and `tests/gate.test.sh`, and updated existing tests for bare executable names on `PATH` and base-branch overlays.

Verification run after final edits:
- `bash scripts/containers.sh --check` — pass
- `bash tools/shellcheck.sh` — pass
- `bash tests/mac-check.sh` — 30/30 suites passed (`mac-check: suites ok`)
- `bash tests/run.sh` — 169/169 suites passed (`all cases passed`)

## Log

- 2026-12-26 — implemented and verified all #609 changes; 169/169 test suites, mac-check, shellcheck, and containers check green · cost: unavailable · time: unavailable

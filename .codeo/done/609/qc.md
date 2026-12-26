# Issue #609 — qc

| | |
|---|---|
| Issue | [#609](https://github.com/kbajpai/codeo/issues/609) — Bundle host CLI scripts in verified releases and read executable config/overlays from base branch |
| Branch | `feat/609-bundle-host-cli-scripts-verified` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 QC passed with zero blocking findings. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

Graded base: `bae65c68723d948a045c82e6298645741e34fe9a`

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| `SHA256SUMS`, `install.sh`, and `codeo update` include and verify `.devcontainer/codeo-worktree.sh`, and neither `codeo` nor `codeo-serve.sh` downloads or executes host scripts from external project repositories. | met | `tools/release.sh` (`COVERED`), `install.sh` (`cli_paths`), and `templates/containers/.devcontainer/codeo` (`cmd_update`) all include and checksum-verify `.devcontainer/codeo-worktree.sh`. `codeo` executes release-bundled scripts from `script_home()` parameterized by `CODEO_PROJECT_CODENAME`, `CODEO_BASE_BRANCH`, and `CODEO_REPO_URL`; `codeo-serve.sh` removed `ensure_project_scripts` and passes those vars to the host's bundled `codeo-container.sh`. Verified by `tests/release.test.sh`, `tests/install.test.sh`, `tests/codeo-command-update*.test.sh`, `tests/codeo-command-project.test.sh`, and `tests/serve-multiproject.test.sh`. |
| Running `codeo` commands in an unregistered repository or on an unmerged PR branch that edits `.codeo/config.json` does not download or execute unverified host scripts. | met | `project_detect_cwd()` in `templates/containers/.devcontainer/codeo` refuses unregistered repositories with `.codeo/config.json` (directing to `codeo project add`), loads `codename`/`repo`/`baseBranch` from `projects.json` for registered projects (ignoring PR working-tree `.codeo/config.json` edits), and only allows an unregistered built-in `codeo` checkout when config and origin match. Verified by new regression cases in `tests/codeo-command-project.test.sh`. |
| `scripts/overlay.sh` reads `.codeo/overlays/<skill>.md` from `origin/<baseBranch>` rather than an unmerged working tree, with automated test coverage. | met | `scripts/overlay.sh` resolves base branch via `origin/HEAD` first and reads `origin/<base>:.codeo/overlays/<skill>.md` by default, warning on working-tree drift, ignoring unmerged working-tree overlays, failing closed when `origin/<base>` is missing with a working-tree overlay present, and gating local edits behind `--allow-working-tree` / `CODEO_ALLOW_WORKING_TREE_OVERLAYS=1`. `scripts/intake.sh` similarly reads `.environment.hooks.*` and `.hooks.onLeaseChange` from `origin/<base>:.codeo/config.json` unless `CODEO_ALLOW_WORKING_TREE_HOOKS=1`. Verified by `tests/overlay.test.sh` and `tests/intake-lease.test.sh`. |
| `/codeo:doctor` does not execute modified working-tree `suites[].preflight` or repo-relative `review.*.command` paths, and rejects `/` in `review.*.command`. | met | `scripts/doctor.sh` skips `.suites[].preflight` by default (unless `--run-probes`), skips working-tree `.devcontainer/scripts/{home-launch,image-check}.sh` unless `--run-probes` or blob matches `origin/<trusted_base>`, and rejects `/` in `review.agy.command` and `review.claude.command` (matching `scripts/review.sh` and `scripts/gate.sh`). `lib/engine.sh` also requires user-local opt-in (`CODEO_CROSS_ENGINE` or `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/review.json`) rather than working-tree `review.crossEngine: true`. Verified by `tests/doctor*.test.sh`, `tests/review*.test.sh`, `tests/agy-host-mode.test.sh`, and `tests/gate.test.sh`. |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met | All four checks ran cleanly against the final tree (`scripts/containers.sh --check` exit 0, `tools/shellcheck.sh` exit 0, `tests/mac-check.sh` 30/30 ok, `tests/run.sh` 169/169 `all cases passed`). |

#### Verification Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (all container templates stamped and matched) |
| `bash tools/shellcheck.sh` | exit 0 (zero warnings) |
| `bash tests/mac-check.sh` | exit 0 (30/30 portability suites passed) |
| `bash tests/run.sh` | exit 0 (169/169 suites passed; `all cases passed`) |
| `bash scripts/overlap.sh --outside 609 --base origin/main` | exit 0 (empty output — zero files outside plan footprint) |
| `bash scripts/dossier-check.sh .codeo/609` | exit 0 (zero FAIL findings) |

#### Findings

Blocking findings: none.

Non-blocking notes:
- Reviewed full `git diff origin/main...HEAD` across all host CLI scripts, container templates, `lib/engine.sh`, `scripts/{overlay,intake,doctor,review,gate}.sh`, `install.sh`, `tools/release.sh`, docs, changelog, and tests.
- Confirmed Bash 3.2 and macOS/BSD portability (all 30 `tests/mac-check.sh` suites pass, including `gnu-free.test.sh`), zero new undocumented `CODEO_*` variables (`tests/env-docs.test.sh` and `tests/script-help.test.sh` pass), and `tests/owner.test.sh` confirms byte-identical helper parity between `codeo` and `codeo-container.sh`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — qc round 1: all acceptance criteria met, zero blocking findings, all 169 test suites and portability/lint/footprint/dossier checks pass · cost: unavailable · time: unavailable

# Issue #612 — implement

| | |
|---|---|
| Issue | [#612](https://github.com/kbajpai/codeo/issues/612) — Close home-guard.sh, role.sh, and agy hook bypasses and add agent merge-prevention guard |
| Branch | `fix/612-close-home-guard-sh-role` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and verified across all targeted suites, `scripts/containers.sh --check`, and `tools/shellcheck.sh`. Ready for QC.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-harden-guards-hooks-role-612.md`:

- **`.devcontainer/scripts/role.sh`** (stamped `# codeo-template: 6` and synced into `templates/containers.manifest` via `scripts/containers.sh --stamp && --force && --check`):
  - Reads `codename` and `baseBranch` from `origin/<defaultBranch>:.codeo/config.json` (falling back to `HEAD:.codeo/config.json`, then working-tree `.codeo/config.json` only when absent from git refs) so working-tree deletion or tampering cannot disarm the guard.
  - Never falls back `codename` to folder basename; returns `stray` (not `unguarded`) when `codename` is unset/unreadable or when a container folder matches neither `<codename>-home` nor `<codename>-<digits>`.
  - Reads `.codeo/active` directly for the lock issue number and emits clear single-line `stray` refusals for missing `codename`, unshaped container folders, and stray host checkouts.
- **`hooks/home-guard.sh`**, **`hooks.json`**, **`hooks/hooks.json`**:
  - Narrowed the `.codeo/` write and git-pathspec exemption strictly to `.codeo/intake/*` and `.codeo/<digits>/*` with `..` and symlink-escape rejection (never exempting `.codeo/active`, `.codeo/config.json`, `.codeo/overlays/*`, or bare `.codeo/`).
  - Guarded `mismatch:*` and `stale:*` roles alongside `home` and `stray`, and added default base-branch protection (`base:<baseBranch>`) when `.devcontainer/scripts/role.sh` is absent but `.codeo/config.json` exists (`--env none`).
  - Closed `bash_guard` parser bypasses: handled `--git-dir`, `--work-tree`, `--namespace`, `--super-prefix`, `--config-env`, `--attr-source` (two-arg and `=` forms), `git commit --al`, empty-index commits, and unresolvable `-C` targets (targeting cwd rather than skipping).
  - Closed Antigravity (`agy`) hook gaps: added `multi_replace_file_content` to `hooks.json` and `hooks/home-guard.sh`, added `AbsolutePath`/`TargetFile` fallbacks, respected `Cwd`/`cwd`/`WorkingDirectory` for `run_command`, and evaluated all entries in `.workspacePaths[]` for multi-root workspaces.
  - Added the `PreToolUse` agent merge-prevention guard (independent of checkout role and `CODEO_HOME_EDITS=allow`, with `CODEO_ALLOW_AGENT_MERGE=allow` as explicit human break-glass): blocks `gh pr merge`, `gh pr review --approve` (`-a`), `gh api .../pulls/.../merge`, `codeo gate queue` (`gate.sh queue`), and direct `git push` targeting `<baseBranch>`.
- **`scripts/doctor.sh`**:
  - Required `codename` whenever `.devcontainer/scripts/role.sh` is present.
  - Added conditional `home-guard` check flagging committed `CODEO_HOME_EDITS=allow` or `CODEO_ALLOW_AGENT_MERGE=allow` in settings/container files.
- **`scripts/codeo-init.sh`** & **`lib/codename.sh`**:
  - Enabled `plugin.repo`, `plugin.ref`, and `plugin.sha` (when resolvable) pinning in `.codeo/config.json` regardless of `--env` (`none` or `containers`), and added `GIT_TERMINAL_PROMPT=0` to `codeo_latest_release`.
- **Docs, changelog, and tests**:
  - Updated `docs/home-checkout.md` and `.devcontainer/README.md`, added `changelog.d/612.md`, and updated/expanded `tests/role.test.sh`, `tests/home-guard.test.sh`, `tests/agy-host-mode.test.sh`, `tests/init.test.sh`, and `tests/doctor-2.test.sh`.
- **Verification:** `tests/run.sh` over all 12 targeted suites (`role`, `role-guard`, `home-guard`, `agy-host-mode`, `init`, `doctor`, `doctor-2`, `doctor-3`, `containers`, `docs-branch`, `git-env`, `gnu-free`), `bash scripts/containers.sh --check`, and `bash tools/shellcheck.sh` all passed.

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-harden-guards-hooks-role-612.md (12 targeted test suites, containers --check, and shellcheck green) · cost: unavailable · time: unavailable

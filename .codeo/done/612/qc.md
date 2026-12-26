# Issue #612 — qc

| | |
|---|---|
| Issue | [#612](https://github.com/kbajpai/codeo/issues/612) — Close home-guard.sh, role.sh, and agy hook bypasses and add agent merge-prevention guard |
| Branch | `fix/612-close-home-guard-sh-role` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. Diff audit, Bash 3.2 portability review, targeted test suites, `scripts/containers.sh --check`, `tools/shellcheck.sh`, `scripts/overlap.sh --outside`, and `scripts/dossier-check.sh` all pass. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

- Graded base: `96940372533d57bf35ac916c3da266003f148415`
- Commit graded: `db7b417347527b00c032fbb83f15ff39e3768e45`
- Suites verified:
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`, `.devcontainer/scripts/role.sh` stamped rev 6)
  - `bash tools/shellcheck.sh` — pass (zero warnings across full repo scope)
  - `bash tests/run.sh ^role.test ^role-guard.test ^home-guard.test ^agy-host-mode.test ^init.test ^doctor.test ^doctor-2.test ^doctor-3.test ^containers.test ^docs-branch.test ^git-env.test ^gnu-free.test` — pass (`12` suites, `all cases passed`)
  - `bash scripts/overlap.sh --outside 612 --base 96940372533d57bf35ac916c3da266003f148415` — pass (exit 0, zero out-of-footprint files)
  - `bash scripts/dossier-check.sh .codeo/612` — pass (exit 0, zero FAILs)
- Diff audit (`git diff 96940372533d57bf35ac916c3da266003f148415..HEAD`):
  - `hooks/home-guard.sh`, `hooks.json`, and `hooks/hooks.json`: `.codeo/` exemption narrowed strictly to `.codeo/intake/*` and `.codeo/[0-9]+/*` with `..` and symlink checks (`own_file_p`, `under_codeo_file_p`, `under_codeo_p`); `guarded_role()` covers `home`, `stale:*`, `mismatch:*`, `stray`, and `--env none` base-branch protection (`base:<baseBranch>`); `bash_guard` handles `--git-dir`, `--work-tree`, `--namespace`, `--super-prefix`, `--config-env`, `--attr-source`, `git commit --al`, empty-index commits, and unresolvable `-C` targeting cwd; Antigravity (`agy`) coverage adds `multi_replace_file_content`, `TargetFile`/`AbsolutePath`, `Cwd`/`cwd`/`WorkingDirectory`, and multi-root `.workspacePaths[]`; agent merge-prevention guard blocks `gh pr merge`, `gh pr review --approve`/`-a`, `gh api .../pulls/.../merge`, `codeo gate queue`/`gate.sh queue`, and direct `<baseBranch>` pushes independently of role and `CODEO_HOME_EDITS=allow` (with explicit `CODEO_ALLOW_AGENT_MERGE=allow` break-glass).
  - `.devcontainer/scripts/role.sh`: reads `codename` and `baseBranch` from `origin/<defaultBranch>:.codeo/config.json` (fallback to `HEAD:.codeo/config.json`, then working-tree only when absent from refs), never falls back `codename` to folder basename, and returns `stray` (not `unguarded`) for unexpected container folders or unset `codename`; stamped and synced to `templates/containers.manifest`.
  - `scripts/doctor.sh`: requires `codename` when `.devcontainer/scripts/role.sh` is present and flags committed `CODEO_HOME_EDITS=allow` / `CODEO_ALLOW_AGENT_MERGE=allow` in settings/container files (guarded on `CODEO_PROJECT_ROOT` non-empty).
  - `scripts/codeo-init.sh` and `lib/codename.sh`: pins `plugin.repo`, `plugin.ref`, and `plugin.sha` (when resolvable) regardless of `--env`, with `GIT_TERMINAL_PROMPT=0` in `codeo_latest_release`.
  - Bash 3.2 and BSD/macOS portable (no `declare -A`, `${var,,}`, `mapfile`, negative array indexing, or GNU-only `sed`/`date`/`sha256sum` forms in portable scripts).
  - Blocking findings: none.

| Acceptance Criterion | Verdict | Evidence |
|---|---|---|
| Attempting to write `.codeo/active`, `.codeo/config.json`, or `.codeo/overlays/*` in a guarded `home` checkout is denied by `home-guard.sh`, and `mismatch:*` / `stale:*` roles are guarded. | Met | Verified in `hooks/home-guard.sh` (`under_codeo_file_p`, `under_codeo_p`, `guarded_role`) and tested in `narrow_codeo_exemption_blocks_self_disarm_and_symlinks` and `guarded_roles_include_mismatch_and_stale_n` in `tests/home-guard.test.sh` and `tests/agy-host-mode.test.sh`. |
| `role.sh` returns `stray` (not `unguarded`) for unexpected container folders or unset `codename`. | Met | Verified in `.devcontainer/scripts/role.sh` (rev 6) and tested in `container_unshaped_is_stray`, `unset_codename_is_stray`, and `reads_trusted_config_over_working_tree_tampering` in `tests/role.test.sh`, plus `doctor_codename_fails_when_not_set_and_role_sh_present` in `tests/doctor-2.test.sh`. |
| `home-guard.sh` catches `multi_replace_file_content`, `run_command` with `Cwd`, multi-root `workspacePaths`, `git --git-dir ... push`, `git --work-tree ... commit`, and `git commit --al`. | Met | Verified in `hooks.json` and `hooks/home-guard.sh`, and tested in `bash_git_global_flags_and_commit_al`, `bash_unresolvable_targets_target_cwd`, and `agy_multi_replace_cwd_and_multi_root_workspace` in `tests/home-guard.test.sh` and `tests/agy-host-mode.test.sh`. |
| Agent `PreToolUse` hooks block `gh pr merge`, `gh pr review --approve`, `codeo gate queue`, and direct pushes to `<baseBranch>`. | Met | Verified in `hooks/home-guard.sh` (`merge_guard_non_git`, `git_push_targets_base_p`) across both `hooks/hooks.json` and `hooks.json`, and tested in `agent_merge_prevention_guard` in `tests/home-guard.test.sh` and `tests/agy-host-mode.test.sh`. |
| `codeo-init.sh --env none` pins `plugin.*` and enables base-branch edit protection. | Met | Verified in `scripts/codeo-init.sh` (unconditional `codeo_pin_missing`), `hooks/home-guard.sh` (`base:<baseBranch>` fallback in `guarded_role`), and tested in `the_wizard_pins_plugin_for_env_none` (`tests/init.test.sh`) and `home_guard_env_none_protects_base_branch_and_non_codeo_stays_silent` (`tests/home-guard.test.sh`). |
| `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | Not yet checkable | `scripts/containers.sh --check`, `tools/shellcheck.sh`, and 12 targeted suites (`role`, `role-guard`, `home-guard`, `agy-host-mode`, `init`, `doctor`, `doctor-2`, `doctor-3`, `containers`, `docs-branch`, `git-env`, `gnu-free`) all pass; full `tests/run.sh` and macOS `tests/mac-check.sh` run in `codeo gate` / CI. |

- Documentation pages changed under `docs/`: `docs/home-checkout.md` (plus `.devcontainer/README.md` and plan doc in `docs/plans/2026-12-25-harden-guards-hooks-role-612.md`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: clear (diff audit, Bash 3.2 review, containers --check, shellcheck, overlap --outside, dossier-check, and 12 targeted test suites green); forwarded to `/codeo:close` · cost: unavailable · time: unavailable

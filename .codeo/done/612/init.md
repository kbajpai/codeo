# Issue #612 — init

| | |
|---|---|
| Issue | [#612](https://github.com/kbajpai/codeo/issues/612) — Close home-guard.sh, role.sh, and agy hook bypasses and add agent merge-prevention guard |
| Step | init |
| Branch | `fix/612-close-home-guard-sh-role` |
| Owner | `kbajpai` |
| Base | `main` at `96940372533d57bf35ac916c3da266003f148415` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/612-close-home-guard-sh-role` off `main` at `96940372533d57bf35ac916c3da266003f148415`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Fix self-disarming bypasses in `hooks/home-guard.sh` and `.devcontainer/scripts/role.sh`, close Antigravity (`agy`) hook coverage gaps, add a `PreToolUse` safety guard blocking agent-initiated merges and direct base-branch pushes, and ensure non-container (`--env none`) projects still receive base-branch protection and `plugin.ref` pinning.
- **Acceptance Criteria:**
  - [ ] Attempting to write `.codeo/active`, `.codeo/config.json`, or `.codeo/overlays/*` in a guarded `home` checkout is denied by `home-guard.sh`, and `mismatch:*` / `stale:*` roles are guarded.
  - [ ] `role.sh` returns `stray` (not `unguarded`) for unexpected container folders or unset `codename`.
  - [ ] `home-guard.sh` catches `multi_replace_file_content`, `run_command` with `Cwd`, multi-root `workspacePaths`, `git --git-dir ... push`, `git --work-tree ... commit`, and `git commit --al`.
  - [ ] Agent `PreToolUse` hooks block `gh pr merge`, `gh pr review --approve`, `codeo gate queue`, and direct pushes to `<baseBranch>`.
  - [ ] `codeo-init.sh --env none` pins `plugin.*` and enables base-branch edit protection.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Enforcing OS-level read-only permissions on the home checkout filesystem (server-side GitHub rulesets in S7 remain the hard enforcement boundary). - Changing `agy`'s upstream host fail-open hook behavior (handled via server-side rulesets in S7).
- **Unresolved Questions:** None.
- **Branch:** `fix/612-close-home-guard-sh-role` off `origin/main` (`96940372533d57bf35ac916c3da266003f148415`).
- **Adopted Intake Dossier:** `.codeo/612/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/612-close-home-guard-sh-role off main at 96940372533d57bf35ac916c3da266003f148415 · cost: unavailable · time: unavailable

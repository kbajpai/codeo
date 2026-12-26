# Issue #612 — plan

| | |
|---|---|
| Issue | [#612](https://github.com/kbajpai/codeo/issues/612) — Close home-guard.sh, role.sh, and agy hook bypasses and add agent merge-prevention guard |
| Branch | `fix/612-close-home-guard-sh-role` |
| Updated | 2026-12-25 |

## Where this stands

Planned. Plan saved at `docs/plans/2026-12-25-harden-guards-hooks-role-612.md`. All open questions resolved. Next: implement with TDD.

## Questions

### Q1: Consolidate agent merge-prevention guard inside `hooks/home-guard.sh` or add a dedicated `hooks/workflow-guard.sh`?

**Answer:** Consolidate inside `hooks/home-guard.sh`. Keeping one `PreToolUse` hook process per tool call avoids extra startup latency on every `Bash`/`run_command`/`Edit`/`Write` call, shares command normalization, `claude`/`agy` host-format detection, multi-root `workspacePaths[]` / `Cwd` resolution, and trusted `baseBranch` lookup, and preserves existing `hooks/hooks.json` matcher structure. The merge-prevention guard runs independently of `CODEO_HOME_EDITS=allow` and checkout role.

### Q2: How should `/codeo:release` (`#608`) and explicit human break-glass escape hatches interact with the `PreToolUse` merge guard?

**Answer:** `/codeo:release` requires no exemption because agent turns only run `scripts/release.sh --prepare-only` (pushing `release/vX.Y.Z`, opening a PR, and running `codeo gate --no-merge`) and hand off merging and publishing to the human engineer running `codeo release <TAG>` on their own interactive host terminal outside agent `PreToolUse` hooks. For explicit human break-glass outside normal workflow, `CODEO_ALLOW_AGENT_MERGE=allow` in the engineer's launch environment lifts only the merge-prevention guard (never lifted by `CODEO_HOME_EDITS=allow`, and flagged by `scripts/doctor.sh` if committed in settings or container files).

## Outcome

Plan: `docs/plans/2026-12-25-harden-guards-hooks-role-612.md`.

Decisions:

- Narrow `.codeo/` exemption in `hooks/home-guard.sh` strictly to `.codeo/intake/*` and `.codeo/[0-9]+/*` with `..` and symlink-escape rejection (never exempting `.codeo/active`, `.codeo/config.json`, `.codeo/overlays/*`, or bare `.codeo/`).
- Include `mismatch:*` and `stale:*` in `guarded_role()`, and add default base-branch protection (`base:<baseBranch>`) when `.devcontainer/scripts/role.sh` is absent but `.codeo/config.json` exists (`--env none`).
- Handle `--git-dir`, `--work-tree`, `--namespace`, `--super-prefix`, `--config-env`, `--attr-source`, and `git commit --al` in `bash_guard`, and treat unresolvable `-C` targets as targeting the current directory rather than skipping.
- Fail closed in `.devcontainer/scripts/role.sh`: read `codename` and `baseBranch` from `origin/<defaultBranch>:.codeo/config.json` (fallback to `HEAD:.codeo/config.json`, then working-tree `.codeo/config.json` only when absent from git refs), never fall back `codename` to folder basename, and return `stray` (not `unguarded`) for unexpected container folders or unset `codename`.
- Update `scripts/doctor.sh` to require `codename` whenever `.devcontainer/scripts/role.sh` is present and add a conditional `home-guard` check flagging committed `CODEO_HOME_EDITS=allow` or `CODEO_ALLOW_AGENT_MERGE=allow` in settings/container files.
- Close Antigravity (`agy`) hook gaps in `hooks.json` and `hooks/home-guard.sh`: add `multi_replace_file_content`, support `TargetFile`/`AbsolutePath` fallbacks, respect `Cwd`/`cwd`/`WorkingDirectory` for `run_command`, and evaluate all entries in `.workspacePaths[]` for multi-root workspaces.
- Enforce agent merge-prevention in `hooks/home-guard.sh` (registered in both `hooks/hooks.json` and `hooks.json`): block `gh pr merge`, `gh pr review --approve`/`-a`, `gh api .../pulls/.../merge`, `codeo gate queue` / `gate.sh queue`, and direct `git push` targeting `<baseBranch>`.
- Update `scripts/codeo-init.sh` to pin `plugin.repo`, `plugin.ref`, and `plugin.sha` (when resolvable) regardless of `--env`.

Documentation pages changed under `docs/`: `docs/home-checkout.md` (plus `.devcontainer/README.md` and plan doc in `docs/plans/`).

### Footprint

```
files:      hooks/home-guard.sh, hooks/hooks.json, hooks.json, .devcontainer/scripts/role.sh, templates/containers.manifest, scripts/doctor.sh, scripts/codeo-init.sh, lib/codename.sh, docs/home-checkout.md, .devcontainer/README.md, tests/home-guard.test.sh, tests/role.test.sh, tests/agy-host-mode.test.sh, tests/init.test.sh, tests/doctor-2.test.sh, tests/meta.test.sh, changelog.d/612.md, docs/plans/2026-12-25-harden-guards-hooks-role-612.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-harden-guards-hooks-role-612.md · cost: unavailable · time: unavailable

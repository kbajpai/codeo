# Issue — issue

## Status

Drafted for Review Gate (Phase 2 — Workflow Guards & Lease/Identity Integrity, plan item `S4`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Close home-guard.sh, role.sh, and agy hook bypasses and add agent merge-prevention guard
- **Issue Type:** none (user-owned repository)
- **Labels:** `bug`, `enhancement`
- **Priority:** `priority: high` — Fixes self-disarming bypasses of home-guard.sh and role.sh and missing Antigravity tool coverage that allow unintended writes to main and agent merges.

## Draft Body

### Description

Fix self-disarming bypasses in `hooks/home-guard.sh` and `.devcontainer/scripts/role.sh`, close Antigravity (`agy`) hook coverage gaps, add a `PreToolUse` safety guard blocking agent-initiated merges and direct base-branch pushes, and ensure non-container (`--env none`) projects still receive base-branch protection and `plugin.ref` pinning.

### Motivation / Context

Security review of `codeo`'s local workflow hooks uncovered critical bypasses:
- `hooks/home-guard.sh` exempts *all* paths under `.codeo/*`. An agent in a `home` checkout can write `.codeo/active` (turning `role.sh` into `issue:999` on host or `mismatch:999:...` in a home container — neither of which `guarded_role` blocks!) or edit `.codeo/config.json` (removing `codename` so `role.sh` outputs `unguarded`), completely disarming both `home-guard.sh` and `role.sh`.
- `role.sh` returns `unguarded` inside containers with unexpected folder names or unset `codename`, and `CLAUDE_CODE_REMOTE=true` or `CODEO_DOCKERENV` trivially flips it to `unguarded`.
- Under Antigravity (`agy`), `hooks.json` and `home-guard.sh` omit `multi_replace_file_content`, ignore `run_command`'s `Cwd`/`WorkingDirectory` argument, and only inspect `workspacePaths[0]` in multi-root workspaces.
- `bash_guard` in `home-guard.sh` misses two-argument git global flags (`--git-dir`, `--work-tree`, `--namespace`, `--config-env`), misses `git commit --al`, and silently skips segments when `-C "$var"` fails to resolve.
- Prohibitions against agents running `gh pr merge`, `gh pr review --approve`, `codeo gate queue`, or `git push origin <baseBranch>` are currently prompt-only ("honor system"), and `--env none` projects skip `home-guard.sh` and `plugin.ref` pinning entirely.

### Key Requirements

1. **Close `home-guard.sh` self-disarm and parser bypasses:**
   - Narrow the `.codeo/` exemption in `hooks/home-guard.sh` to `.codeo/intake/*` and `.codeo/[0-9]*/*` only — never exempt `.codeo/active`, `.codeo/config.json`, or `.codeo/overlays/*`.
   - Include `mismatch:*` and `stale:*` in `guarded_role()`.
   - Handle `--git-dir`, `--work-tree`, `--namespace`, `--super-prefix`, `--config-env`, and `git commit --al` in `bash_guard`, and treat unresolvable `-C` targets as targeting the current directory rather than skipping.
   - Add a `doctor.sh` check flagging `CODEO_HOME_EDITS=allow` in committed settings/container files.
2. **Fail closed in `role.sh`:**
   - Inside a container whose folder matches neither `<codename>-home` nor `<codename>-<digits>`, return `stray` (not `unguarded`), and require `codename` in `doctor.sh` whenever `role.sh` is present.
   - Read `codename` and `baseBranch` from `origin/<defaultBranch>:.codeo/config.json` (fallback carefully without letting working-tree deletion disarm the guard).
3. **Close Antigravity (`agy`) hook coverage gaps:**
   - Add `multi_replace_file_content` (plus `AbsolutePath`/`TargetFile` fallbacks) to `hooks.json` and `hooks/home-guard.sh`.
   - Respect `.toolCall.args.Cwd // .toolCall.args.cwd // .toolCall.args.WorkingDirectory` for `run_command`, and evaluate all entries in `.workspacePaths[]` for multi-root workspaces.
4. **Add `PreToolUse` merge-prevention guard & `--env none` baseline protection:**
   - Block `gh pr merge`, `gh pr review --approve`, `gh api .../pulls/.../merge`, `codeo gate queue`, and `git push origin <baseBranch>` in agent tool calls via `PreToolUse` hooks (both `hooks/hooks.json` and `hooks.json`).
   - Update `scripts/codeo-init.sh` to write `plugin.repo`/`plugin.ref`/`plugin.sha` regardless of `--env`, and provide default base-branch protection in `home-guard.sh` even when `.devcontainer/scripts/role.sh` is absent (`--env none`).

### Acceptance Criteria

- [ ] Attempting to write `.codeo/active`, `.codeo/config.json`, or `.codeo/overlays/*` in a guarded `home` checkout is denied by `home-guard.sh`, and `mismatch:*` / `stale:*` roles are guarded.
- [ ] `role.sh` returns `stray` (not `unguarded`) for unexpected container folders or unset `codename`.
- [ ] `home-guard.sh` catches `multi_replace_file_content`, `run_command` with `Cwd`, multi-root `workspacePaths`, `git --git-dir ... push`, `git --work-tree ... commit`, and `git commit --al`.
- [ ] Agent `PreToolUse` hooks block `gh pr merge`, `gh pr review --approve`, `codeo gate queue`, and direct pushes to `<baseBranch>`.
- [ ] `codeo-init.sh --env none` pins `plugin.*` and enables base-branch edit protection.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Enforcing OS-level read-only permissions on the home checkout filesystem (server-side GitHub rulesets in S7 remain the hard enforcement boundary).
- Changing `agy`'s upstream host fail-open hook behavior (handled via server-side rulesets in S7).

### Open Questions

For `/codeo:plan`:
- Should the agent merge-prevention guard live inside `hooks/home-guard.sh` (one fast hook process per tool call) or in a dedicated `hooks/workflow-guard.sh`?
- How should `/codeo:release` (`#608`) or explicit human break-glass escape hatches interact with the `PreToolUse` merge guard (since `/codeo:release` runs host `codeo release` after explicit approval)?

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `hooks/home-guard.sh`, `hooks/hooks.json`, `hooks.json`, `hooks/subagent-model.sh`
- `.devcontainer/scripts/role.sh`, `.devcontainer/scripts/container-name.sh`
- `scripts/codeo-init.sh`, `scripts/doctor.sh`
- Coordinate with: `#607` (`role.sh`), `#608` (`/codeo:release`)

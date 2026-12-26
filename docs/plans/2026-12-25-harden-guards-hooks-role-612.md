# Issue #612 — Close `home-guard.sh`, `role.sh`, and `agy` Hook Bypasses and Add Agent Merge-Prevention Guard

## Goal

Close self-disarming and parser bypasses in `hooks/home-guard.sh` and `.devcontainer/scripts/role.sh`, close Antigravity (`agy`) hook coverage gaps in `hooks.json` and `hooks/home-guard.sh`, enforce agent merge-prevention and direct base-branch push blocking via `PreToolUse` hooks, and ensure `--env none` projects receive plugin pinning and default base-branch edit/git protection.

## Design Decisions (Resolving Issue Open Questions)

1. **Single consolidated `PreToolUse` guard in `hooks/home-guard.sh` (rather than a separate `hooks/workflow-guard.sh`).**
   - Keeps one fast bash + one `jq` process per `PreToolUse` invocation for both Claude Code (`hooks/hooks.json`) and Antigravity (`hooks.json`).
   - Preserves existing `hooks/hooks.json` structure (one hook command on `Edit|Write|NotebookEdit|Bash`) and shares command normalization, host-format detection (`claude` vs `agy`), multi-root `workspacePaths[]` / `Cwd` resolution, and trusted `baseBranch` lookup.
   - Runs the merge-prevention check on `Bash`/`run_command` independently of `CODEO_HOME_EDITS=allow` and independently of checkout role (so agents in `issue:<N>`, `home`, `--env none`, and hosted web checkouts are all prevented from merging or pushing directly to `<baseBranch>`).

2. **`/codeo:release` (`#608`) and explicit human break-glass interaction.**
   - `/codeo:release` runs `scripts/release.sh --prepare-only` (which pushes `release/vX.Y.Z`, opens a PR, and runs `codeo gate --no-merge`) and hands off the actual merge/publish to the human engineer running `codeo release <TAG>` on their own interactive host terminal (outside agent `PreToolUse` hooks). Therefore `/codeo:release` requires **no** exemption from the agent merge-prevention guard.
   - An explicit human break-glass environment variable `CODEO_ALLOW_AGENT_MERGE=allow` (set in the engineer's process environment when launching Claude Code or `agy`, never settable by an agent inside a shell command) lifts only the merge-prevention guard. `CODEO_HOME_EDITS=allow` never lifts the merge-prevention guard, and `scripts/doctor.sh` flags either variable if committed in settings or container files.

## Implementation Plan

### Task 1: Fail closed in `.devcontainer/scripts/role.sh` and require `codename` in `scripts/doctor.sh`

- **`.devcontainer/scripts/role.sh`** (Bash 3.2 + BSD portable):
  - Read `codename` and `baseBranch` from trusted git refs first:
    1. `origin/<defaultBranch>:.codeo/config.json` (where `<defaultBranch>` comes from `refs/remotes/origin/HEAD`, else `origin/main`, else `origin/master`).
    2. Fallback to `HEAD:.codeo/config.json` when no `origin/<defaultBranch>` config exists (prevents working-tree deletion/editing from disarming the guard in local repos without a remote).
    3. Fallback to working-tree `$root/.codeo/config.json` only when neither git ref holds `.codeo/config.json` (e.g., unborn test clones).
  - Never fall back `codename` to `$(basename "$root")`. When `codename` is unset or unreadable, return `stray` (not `unguarded`).
  - Read `.codeo/active` lock directly via the same `issue:` line regex as `container-name.sh` so lock parsing never depends on `codename` prefix stripping.
  - Inside a container (`CODEO_DOCKERENV` or `CODEO_CONTAINERENV` exists) whose folder matches neither `<codename>-home` nor `<codename>-<digits>`, return `stray` (not `unguarded`).
  - Preserve `CLAUDE_CODE_REMOTE=true` (hosted web session) returning `unguarded` and `CODEO_DOCKERENV` / `CODEO_CONTAINERENV` test markers.
  - Provide clear single-line `stray` refusal messages for missing `codename`, unshaped container folders, and stray host checkouts.
  - Stamp and verify via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (updates `# codeo-template:` and `templates/containers.manifest`).
- **`scripts/doctor.sh`**:
  - In the `codename` check: fail when `codename` is not set and `.devcontainer/scripts/role.sh` exists (`fail codename: not set, but .devcontainer/scripts/role.sh is present ...`); keep `ok codename: not set` when `role.sh` is absent.
  - Add conditional `home-guard` check scanning committed settings/container files (`.claude/settings.json`, git-tracked `.claude/settings.local.json`, `.gemini/settings.json`, `.agents/settings.json`, `.devcontainer/devcontainer.json`, `.devcontainer/Dockerfile`, `templates/containers/.devcontainer/devcontainer.json`, `templates/containers/.devcontainer/Dockerfile`, `.sbx/codeo-sandbox.sh`) for non-comment `CODEO_HOME_EDITS=allow` or `CODEO_ALLOW_AGENT_MERGE=allow`, failing when found and printing nothing when clean.

### Task 2: Harden `hooks/home-guard.sh`, `hooks.json`, and `hooks/hooks.json`

- **Narrow `.codeo/` exemption (file tools & git writes):**
  - Replace broad `.codeo/*` exemption with `under_codeo_file_p` (strictly `.codeo/intake/*` and `.codeo/[0-9]+/*`, requiring `own_file_p` with no `..` traversal and no file/directory symlink escape) and `under_codeo_p` for git pathspecs (strictly `.codeo/intake`, `.codeo/intake/*`, `.codeo/[0-9]+`, `.codeo/[0-9]+/*`, rejecting symlinks at `.codeo` or its immediate child, rejecting `.codeo`, `.codeo/`, `.codeo/active`, `.codeo/config.json`, `.codeo/overlays/*`, `.codeo/.gitignore`).
  - Normalize `root` with `pwd -P` so symlinked repo prefixes resolve consistently.
- **Broaden `guarded_role()` and add `--env none` base-branch protection:**
  - Guard `home | stale:* | mismatch:* | stray` (closing `mismatch:*` and `stale:<N>` bypasses).
  - When `.devcontainer/scripts/role.sh` is absent but `.codeo/config.json` exists (`--env none`), guard edits and git writes whenever the checkout's current branch equals `base_branch_of <root>` (read from `origin/<defaultBranch>:.codeo/config.json` → `HEAD:.codeo/config.json` → working-tree `.codeo/config.json` → `main`), returning role `base:<baseBranch>` (unless `CLAUDE_CODE_REMOTE=true`).
  - Keep non-codeo repositories (neither `role.sh` nor `.codeo/config.json`) completely unguarded and silent.
- **Close `bash_guard` parser bypasses (Bash 3.2 + BSD portable):**
  - Handle two-argument and `=` git global flags: `--git-dir`, `--work-tree`, `--namespace`, `--super-prefix`, `--config-env`, `--attr-source` (in addition to `-C` and `-c`), resolving `--work-tree` and `--git-dir` targets to their repository root and preserving quoted paths in `normalize_cmd`.
  - Treat unresolvable `-C` targets as targeting the current directory (`$d`) rather than clearing `$d` and skipping the segment.
  - Handle `git commit --al` (and `--all`) via unambiguous prefix check `[[ ${#o} -ge 2 && all == "$o"* ]]` while keeping `--all-x` non-matching.
  - Refuse `.codeo/` exemptions on `git add/rm/mv/restore/commit` when an explicit `--work-tree` points outside the repository root.
- **Close Antigravity (`agy`) hook coverage gaps:**
  - Add `multi_replace_file_content` to `hooks.json` `PreToolUse` matcher and `hooks/home-guard.sh` tool dispatch.
  - Extract file paths using `.toolCall.args.TargetFile // .toolCall.args.AbsolutePath // .toolCall.args.Path // .toolCall.args.file_path // .toolCall.args.path // .toolCall.args.notebook_path` and `run_command` working directory using `.toolCall.args.Cwd // .toolCall.args.cwd // .toolCall.args.WorkingDirectory // .cwd // .workspacePaths[0] // ""`.
  - Collect all directories from `.workspacePaths[]` (plus `.cwd`) into `proj_dirs` (preserving `CLAUDE_PROJECT_DIR` / `ANTIGRAVITY_PROJECT_DIR` precedence when set to a valid directory) so multi-root workspaces guard every codeo workspace in the list.
- **Add `PreToolUse` agent merge-prevention guard:**
  - Widen the `Bash`/`run_command` fast-path filter to `*git* | *gh* | *codeo* | *gate.sh*`.
  - In `normalize_cmd`, keep quoted arguments inside `gh api`, `git push`, and `bash/sh ... gate.sh` segments (with spaces encoded as `\001` and without splitting on `;`/`&&`/`|` inside quotes) while still blanking quoted strings in unrelated commands (such as `echo "gh pr merge"` or `git commit -m "gh pr merge"`).
  - Unless `CODEO_ALLOW_AGENT_MERGE=allow`, block:
    - `gh pr merge` (any flags/args, including path-qualified `gh`)
    - `gh pr review` with `--approve`, `--approve=true`, or short flag `-a` (respecting `-b`/`-F`/`-R` value-taking flags)
    - `gh api` targeting any endpoint matching `(^|/)pulls/[^/]+/merge($|[/?#])`
    - `codeo gate queue` (including `--project` / `-p` / `-q` global flags) and `gate.sh queue` (direct or via `bash`/`sh`)
    - Direct `git push` targeting `<baseBranch>` of any project checkout in `proj_dirs` (`git push origin <base>`, `git push origin HEAD:<base>`, `git push origin HEAD:refs/heads/<base>`, `git push origin :<base>`, `git push origin --delete <base>`, `git push --all`, `git push --mirror`, or bare `git push` / `git push origin` while checked out on `<base>` without `--tags`)
  - Emit host-appropriate deny JSON (`claude` `hookSpecificOutput` vs `agy` `{decision:"deny",reason:...}`) naming the blocked action and noting `CODEO_ALLOW_AGENT_MERGE=allow`.
  - Update `hooks/hooks.json` description accordingly.

### Task 3: Pin `plugin.*` in `scripts/codeo-init.sh` regardless of `--env`

- Remove the `[[ $env != containers ]] ||` guard around `pin_missing=$(codeo_pin_missing .codeo/config.json)` in `scripts/codeo-init.sh` so `--env none` writes `plugin.repo`, `plugin.ref`, and `plugin.sha` (when resolvable) into `.codeo/config.json` just like `--env containers`.
- Adjust the `init: ok config: plugin pin ...` message so `--env none` does not claim `(the container installs it)`.

### Task 4: Update docs, changelog, and tests (TDD)

- Update `docs/home-checkout.md` and `.devcontainer/README.md` to match the hardened role table, narrowed `.codeo/` exemption, `bash_guard` parser coverage, `agy` hook coverage, `--env none` base-branch protection, and merge-prevention guard.
- Update and expand:
  - `tests/role.test.sh` (unshaped container → `stray`, unset `codename` → `stray`, `origin/<defaultBranch>` and `HEAD` config precedence against working-tree deletion/tampering)
  - `tests/home-guard.test.sh` (narrowed `.codeo/` exemption & symlinks, `mismatch:*`/`stale:<N>`, git global flags & `--al` & unresolvable `-C`, `--env none` base-branch protection, `agy` `multi_replace_file_content`/`AbsolutePath`/`Cwd`/`WorkingDirectory`/multi-root `workspacePaths[]`, and full merge-prevention guard matrix + `CODEO_ALLOW_AGENT_MERGE=allow` vs `CODEO_HOME_EDITS=allow`)
  - `tests/agy-host-mode.test.sh` (narrowed `.codeo/`, `multi_replace_file_content`, `Cwd`, multi-root `workspacePaths`, merge-prevention guard under `agy`)
  - `tests/init.test.sh` (`--env none` writes `plugin.repo`/`plugin.ref`/`plugin.sha` without network calls)
  - `tests/doctor-2.test.sh` (`codename` required when `role.sh` exists; `home-guard` check flagging `CODEO_HOME_EDITS=allow` and `CODEO_ALLOW_AGENT_MERGE=allow` in committed settings/container files)
- Add `changelog.d/612.md`.

## Verification

- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash tests/home-guard.test.sh`
- `bash tests/role.test.sh`
- `bash tests/role-guard.test.sh`
- `bash tests/agy-host-mode.test.sh`
- `bash tests/init.test.sh`
- `bash tests/doctor.test.sh`, `bash tests/doctor-2.test.sh`, `bash tests/doctor-3.test.sh`
- `bash tests/containers.test.sh`
- `bash tests/docs-branch.test.sh`
- `bash tests/git-env.test.sh`
- `bash tests/gnu-free.test.sh`
- `bash scripts/dossier-check.sh .codeo/612`

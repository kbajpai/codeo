# Plan: Phase 4 — Pool Host Capability Tags & OS-Neutral Native Git-Worktree Issue Workspaces (#594)

## Goal

Add optional host capability tags to `pool.conf` / `codeo serve add` / `codeo serve hosts`, route issue starts only to workers matching required capabilities (or explicit `--host <name>`), and implement OS-neutral native git-worktree issue workspaces (`--runtime worktree`, working on macOS and Linux) with full codeo lifecycle parity (`issue`, `go`, `shell`, `open`, `ls`, `rm`, `done`, `role.sh`, ownership checks, `--override`, safe-removal proofs, and tracking comments).

## Architecture

```mermaid
flowchart TD
    A["codeo issue|go N [--runtime container|worktree] [--host <h>] [--caps <c>]"] --> B{"Resolve runtime & caps<br/>(CLI flag > .codeo/config.json workspace.*)"}
    B --> C["home-launch.sh / pool routing"]
    C --> D["Filter pool.conf by --host / capabilities<br/>(fail clearly if no matching host reachable)"]
    D --> E{"runtime == worktree?"}
    E -- no --> F["codeo-serve.sh start -> codeo-container.sh (Docker)"]
    E -- yes --> G["codeo-serve.sh start-worktree -> codeo-worktree.sh (git worktree)"]
    G --> H["bare .mirror.git + worktree <root>/<codename>-<N> + .codeo/active + .meta + track add worktree"]
```

## Components

1. **Config schema (`lib/config-keys.tsv`, `lib/env.sh`, `scripts/doctor.sh`, `docs/configuration.md`):**
   - Register `workspace`, `workspace.runtime` (`"container"` default or `"worktree"`), and `workspace.capabilities` / `workspace.capabilities.[]` (validated lowercase tags `^[a-z][a-z0-9_-]{0,23}$`).
   - Validate `workspace.*` in `/codeo:doctor` when `.workspace` is present (silent when absent).
2. **Pool host capability tags (`codeo-pool.sh`, `codeo-serve.sh`, `home-launch.sh`, `codeo`):**
   - Extend `pool.conf` to accept optional 5th field `<cap1,cap2,...>` while remaining 100% backward compatible with existing 4-field lines.
   - Support `codeo serve add <name> <user>@<address>[:<port>] [--caps <cap1,cap2,...>]`, optional `capabilities=<caps>` in `serve.conf` for `local`, and display `[<caps>]` in `codeo serve hosts`.
   - Update `home-launch.sh` to accept `--runtime container|worktree`, `--caps <c1,c2>`, and `--host <name>` (and matching `CODEO_LAUNCH_*` env vars), filtering pool workers by required capabilities / host name and failing clearly when no matching worker exists or answers.
3. **OS-neutral native git-worktree runtime (`templates/containers/.devcontainer/codeo-worktree.sh`):**
   - Bash 3.2 & BSD/macOS portable managed template script (stamped & registered in `templates/containers.manifest`, `scripts/containers.sh`, and `tests/mac-check.sh`).
   - Maintains one bare mirror clone `<wt_root>/.mirror.git` per project (under `${CODEO_WORKTREE_ROOT:-$(home_dir)/worktrees}`) and creates isolated per-issue worktrees at `<wt_root>/@CODENAME@-<N>` with out-of-tree metadata `<wt_root>/.meta-@CODENAME@-<N>` (mode `0600`, recording `owner`, `repo`, `issue`, `branch`, `created`).
   - Supports `issue` (creates worktree, writes `.codeo/active` passing `role.sh` as `issue:<N>`, records `worktree` row in `codeo-track.sh`), `shell` (interactive shell in worktree), `open` (local VS Code open), `check` (uncommitted/unpushed safe-removal proof), `rm` (ownership gate + `--override` + safe-removal proof + `git worktree remove` + `git worktree prune` + marks tracking row `removed`), `list` (caller-owned worktree rows for `codeo ls` and `--pool-rows`), `holds`, `status`, and `path`.
4. **Full lifecycle integration (`codeo`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo-track.sh`, `codeo.1`):**
   - `codeo-track.sh`: add `worktree` kind (`add`, `mark`, `confirm`, `holder`).
   - `codeo-serve.sh`: add `start-worktree <N> <branch> [<project>]` request verb; check both containers and worktrees in `do_status` and `cmd_holds` (tolerating missing Docker when a worktree exists or on worktree-only hosts); fetch `codeo-worktree.sh` in `ensure_project_scripts`.
   - `codeo-pool.sh`: detect local worktrees in `local_has`, support `run <host> shell|rm|open-path <N> [--runtime worktree] [--force]` and `start <host> <N> <branch> [--runtime worktree]`.
   - `codeo`: add `--runtime container|worktree`, `--host <name>`, `--caps <c1,c2>` on `issue` and `go`, `--runtime container|worktree` on `shell`/`open`/`rm`/`done`, VS Code Remote-SSH (`code --remote ssh-remote+<user>@<addr> <path>`) for remote worktree `open`, and include worktrees in `codeo ls` (local + pooled) even without Docker.
5. **Tests & docs:**
   - Add `tests/worktree-pool.test.sh` (Linux + macOS / `tests/mac-check.sh`) covering capability-tagged `pool.conf`, `codeo serve add --caps` / `hosts`, capability & `--host` routing in `home-launch.sh`, full `codeo-worktree.sh` & `codeo` worktree lifecycle (`issue`, `go`, `shell`, `open`, `ls`, `rm`, `done`, `role.sh` = `issue:<N>`, ownership gate, `--override`, unsaved-work refusal, `git worktree remove` leaving sibling worktrees intact, tracking add/mark).
   - Update `tests/containers.test.sh`, `tests/readme.test.sh`, `tests/mac-check.sh`, `docs/configuration.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `templates/containers/.devcontainer/codeo.1`, and `changelog.d/594.md`.

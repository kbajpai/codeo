# Issue #623 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/623 |
| Branch | none (intake) |
| Updated | 2026-12-25 |

## Where this stands

Filed as #623, approved by the engineer. Reproduced on `main` 08abfd8 with a stub `codeo-pool.sh` whose holder lookup answers `spark worktree`:

- `codeo rm 5 --container` runs `run --runtime worktree spark rm 5`
- `codeo rm 5 --container --force` runs `run --runtime worktree spark rm 5 --force`
- `codeo shell 5 --container` runs `run --runtime worktree spark shell 5`

Cause: `pool_run` in `.devcontainer/codeo` passes `--runtime worktree` when the kind flag is `worktree` or the holder's kind is `worktree`, so an explicit `--container` is overridden. Not tried against a real pool host. From triage 2026-12-25 Q1 (#606 `implement.md`). No open issue covers it.

## Questions

### Q1 — What should `rm <N> --container` do when the pool holder reports a worktree?

**Why it matters:** decides the main acceptance criterion.
**Options:** send `--container` to the pool host, so it removes only a container there, and fails with "nothing to remove" when it has none (recommended) · refuse on the controller, remove nothing, and name `--worktree`.

**Answer:**
Send `--container` to the pool host (1a).


### Q2 — Does the issue cover `shell` and `open` too?

**Why it matters:** `shell --container` is overridden the same way; it opens the wrong workspace but deletes nothing.
**Options:** every command that takes the kind flag (recommended) · `rm` only.

**Answer:**
Every command that takes the kind flag (2a).


## Draft

**Title:** `codeo rm --container` removes a pool host's worktree, unsaved work too with `--force`
**Type:** none (user-owned repository) · **Labels:** bug, priority: high

    ### Description

    When a pool host holds an issue's worktree, `codeo` overrides an explicit `--container` flag and acts on the worktree. `codeo rm <N> --container` removes the worktree, and with `--force` removes it even when it holds unsaved work.

    Observed on `main` (08abfd8), with a stand-in `codeo-pool.sh` whose holder lookup answers `spark worktree`:

    | Command | What is sent to the pool script |
    |---|---|
    | `codeo rm 5 --container` | `run --runtime worktree spark rm 5` |
    | `codeo rm 5 --container --force` | `run --runtime worktree spark rm 5 --force` |
    | `codeo shell 5 --container` | `run --runtime worktree spark shell 5` |

    It has not been run against a real pool host. From reading the code, `codeo open <N> --container` likewise takes the worktree path.

    Expected: the kind the engineer named is the kind acted on.

    ### Motivation / Context

    A command that names a container can delete a worktree, and unsaved work with it. The `codeo(1)` page and help describe the current `rm` behaviour (#606); the behaviour itself was left unchanged.

    ### Key Requirements

    - An explicit `--container` or `--runtime container` is passed to the pool host as given, whatever kind the holder lookup reports.
    - This holds for every command that takes the kind flag: `rm`, `shell` and `open`.
    - When the pool host has no container for the issue, the command fails and says so, and nothing is removed, with or without `--force`.
    - When the host holds both a container and a worktree for the issue, `--container` acts on the container only.
    - With no kind flag, and with `--worktree`, behaviour is unchanged.
    - The `codeo(1)` page and command help describe the new behaviour.

    ### Acceptance Criteria

    - [ ] With a pool holder reporting a worktree, `codeo rm <N> --container`, with and without `--force`, never sends a worktree removal.
    - [ ] With only a worktree on the pool host, `codeo rm <N> --container --force` exits non-zero and the worktree remains.
    - [ ] With both on the pool host, `codeo rm <N> --container` removes the container and leaves the worktree.
    - [ ] `codeo shell <N> --container` never opens a worktree shell on a pool host.
    - [ ] `codeo open <N> --container` never opens a pool host's worktree; it reports that the container cannot be opened there.
    - [ ] `codeo rm`, `shell` and `open` with no flag or with `--worktree` behave as before.
    - [ ] A test covers the flag against a holder of the other kind.
    - [ ] The man page and help no longer say that `--container` acts on a pool host's worktree.

    ### Out of Scope

    - Adding `open` support for containers on pool hosts.
    - Other flags a remote pool start drops (`--rebuild`, `--allow-privileged`, `--engine`, `--verbose`).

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

    - `.devcontainer/codeo`: `pool_run`, `cmd_rm`, and the remote branch of `open`; the shipped template under `templates/containers/.devcontainer/`.
    - `.codeo/done/606/implement.md` and `qc.md` (finding F20), where this surfaced; triage 2026-12-25 Q1.

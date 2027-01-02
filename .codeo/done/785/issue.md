# Issue #785 — issue

## Questions

### Q1 — Approve the draft, and should one lookup rule apply to every caller?

- **Context:** from triage run 2027-01-02 Q1 (#757 leftovers). The draft requires the pool commands and the behind hint to find the same `codeo` as `codeo update`. The narrower choice is to document the differences only.
- **Recommendation:** one rule for every caller, as drafted.

**Answer:**
approved as drafted (engineer, in the conversation, 2027-01-02).

## Draft

**Title:** fix(pool): the callers of a worker's codeo look in different places

**Labels:** bug, priority: medium (there is a workaround, putting `codeo` on the worker's login PATH, and the effect is limited)

### Description

The parts of codeo that reach a pool worker over ssh look for the worker's `codeo` in different places, so one worker can be updated successfully and still be unusable or reported wrongly.

| Caller | `path=` of the worker's `serve.conf` | Login `PATH` | `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin` |
|---|---|---|---|
| `codeo update` (real run and `--check`) | yes | yes | yes |
| Behind-version hint after a plain update | no | yes | yes |
| `codeo-pool.sh` (`list`, `issue`, `shell`, `open`, `rm`) | yes | yes | no |

### Motivation / Context

- A worker whose `codeo` is only in one of the install directories is reported as updated, but the pool commands cannot run it.
- A worker whose only `codeo` is in a `path=` directory is reported as `could not check pool worker <name>` although nothing is wrong (found by reading the code, not run).
- A worker with one `codeo` in a `path=` directory and another outside it can be named as behind after an update brought it current, and the advice never clears. This is documented today as a limitation.

### Key Requirements

- Every caller that runs `codeo` on a pool worker finds the same one, in the same order: `path=` directories, login `PATH`, then the install directories.
- The documentation that states the current limitation is updated to match.
- Host scripts stay Bash 3.2 and BSD safe.

### Acceptance Criteria

- [ ] A worker whose only `codeo` is in an install directory outside its login `PATH` can be used by `codeo list`, `issue`, `shell`, `open` and `rm` from the controller.
- [ ] A worker whose only `codeo` is in a `path=` directory is version-checked by the behind hint, with no `could not check` note.
- [ ] On a worker with two installs, the behind hint reports the version of the `codeo` that a pool update updates.
- [ ] Tests cover each of the three cases.

### Out of Scope

- What a pool update itself does; `path=` handling for a real run was settled in #768.
- A shell function or alias named `codeo` in a worker's profile, which still wins for `codeo-pool.sh`.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` or `agy` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` or `agy` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container (Claude only; `agy` uses `--container`).** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.devcontainer/codeo`: `upd_remote` and the behind hint; `.devcontainer/codeo-pool.sh`: the remote `run` verb and listing calls.
- `.codeo/done/757/implement.md`, and #757, #768. Found by triage on 2027-01-02.

## Outcome

Filed as #785.

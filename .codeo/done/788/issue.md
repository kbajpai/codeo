# Issue #788 — issue

## Questions

### Q1 — Approve the draft?

- **Context:** from triage run 2027-01-02 Q5 (#760 leftover).
- **Recommendation:** approve as drafted.

**Answer:**
approved as drafted (engineer, in the conversation, 2027-01-02).

## Draft

**Title:** fix(release): a subshell can kill the parent's progress watcher

**Labels:** bug, priority: low (preventive, no failure seen)

### Description

The progress watcher in `scripts/release.sh` records its process id (`_rel_watch_pid`) but not which shell started it, so a subshell that runs the stop function would kill the parent's watcher.

### Motivation / Context

#760 fixed this class of bug for the spinner in `lib/ui.sh`, which records an owner (`_ui_spin_owner`). The release watcher was left without the same guard. No failure has been seen from it.

### Key Requirements

- Only the shell that started the watcher can stop it.
- The script stays Bash 3.2 and BSD safe.

### Acceptance Criteria

- [ ] Calling `rel_dry_test_watch_stop` from a subshell leaves the parent's watcher running.
- [ ] The parent still stops its watcher and restores the cursor, on normal exit and on interrupt.
- [ ] A test covers both.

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

- `scripts/release.sh` (`rel_dry_test_watch_stop`), `lib/ui.sh`, #760.
- `.codeo/done/760/qc.md`, F1. Found by triage on 2027-01-02.

## Outcome

Filed as #788.

# Issue — issue

| | |
|---|---|
| Draft | `new-go-home-pick-fallback-host.kbajpai` |
| Updated | 2026-12-31 |

## Where this stands

Draft ready for review gate before filing on `kbajpai/codeo`.

## Questions

No open questions — both defects were confirmed against `.devcontainer/codeo` (`home_pick`, `resolve_name`, `go_start_container`) and live `codeo list` state on `linux.lan` (`codeo 1.15.0`).

## Notes

- **Title:** `fix(go): home_pick misses legacy owner-slug home containers and go fallback reports host: local`
- **Issue Type:** none (user-owned repository has no Issue Types)
- **Labels:** `bug`, `priority: medium`
- **Priority:** `medium` — worth doing; `codeo go --host <worker>` still starts the container on the requested worker (`codeo shell <N>` connects to it) and rebuilding the home container avoids the fallback, so there is a workaround.

### Draft Body

### Description

Running `codeo go 757 --host spark` on a Linux controller host (`linux.lan`, `codeo 1.15.0`) that has an existing pre-hash home container (`codeo-kbajpai-home`) and a local home checkout (`~/Source/codeo-home`) exhibited two related defects in `codeo go`:

1. **`home_pick` missed the running `codeo-kbajpai-home` container.**
   - `resolve_name` recognizes all three container naming generations: hashed owner slug (`codeo-kbajpai-2a51ad2e-home`), legacy owner slug (`codeo-kbajpai-home` via `legacy_owner_slug`), and legacy unscoped (`codeo-home` via `legacy_name`).
   - `home_pick` only checks `container_name home` and `legacy_name home`, skipping `legacy_owner_slug`. Because the running home container was named `codeo-kbajpai-home`, `home_pick` failed to detect it and fell back to `hm_mode=clone` (`~/Source/codeo-home` on the host), running host `claude` instead of the home container and missing the home container's `~/.config/codeo-serve/pool.conf`.
2. **`go_start_container` reported `host: local` even though the container started on `spark`.**
   - Because `home-launch.sh` exited `3` in the host checkout (no `~/.config/codeo-serve` on the host), `go_start_container` fell back to invoking `codeo issue 757 <branch> --host spark`.
   - `codeo issue` delegated to `codeo-pool.sh start spark 757 <branch>` and successfully started `codeo-kbajpai-2a51ad2e-757` on `spark` (confirmed by `codeo list`).
   - However, `go_start_container` initialized `go_host=local` and never updated `go_host` after the `codeo issue` fallback, so `codeo go` printed:
     ```text
       ✓ [7/7] container  started codeo-kbajpai-2a51ad2e-757 on local (36s)
     ...
     host: local
     ```

**Expected:**
- `home_pick` recognizes a caller-owned `legacy_owner_slug` home container (e.g. `codeo-<owner>-home`) just as `resolve_name` does, rather than missing it and falling back to a host checkout.
- Whenever `go_start_container` falls back to `codeo issue` (for example with `CODEO_HOME_CLONE`, no home container, or no host service in the home container) and `codeo issue` starts the container or worktree on a remote pool host (via `--host`, `--caps`, or controller fallback scheduling), `codeo go` reports that actual host in both the `[7/7] container` step summary and the final `host:` output line.

### Motivation / Context

Hosts that created their home container before owner-slug hashing was introduced (or any user running `codeo go --host <worker>` from a host home checkout with `CODEO_HOME_CLONE`) hit misleading `host: local` output and unexpected host-checkout fallbacks. Accurate host reporting is also important because `codeo go`'s `host:` line is part of its stdout contract and is used by callers and `go_notices` spillover filtering.

### Key Requirements

- `home_pick` must detect an existing home container across all naming generations that `resolve_name` supports (`container_name home`, `legacy_owner_slug` when owned by the caller, and `legacy_name home`), without matching another owner's container.
- When `go_start_container` falls back to `codeo issue` and that invocation starts the container or worktree on a pool worker (via `--host`, `--caps`, or automatic pool selection), `go_host` must reflect the worker where it actually started rather than staying hardcoded to `local`.
- When the `codeo issue` fallback genuinely starts on the local host (or for a sandbox), `go_host` must continue to report `local`.

### Acceptance Criteria

- [ ] When a caller-owned `codeo-<legacy_owner_slug>-home` container exists (and `CODEO_HOME_CLONE` is unset), `home_pick` selects `hm_mode=container` rather than falling back to a host clone or failing.
- [ ] A `codeo-<legacy_owner_slug>-home` container belonging to a different owner is not selected by `home_pick`.
- [ ] When `codeo go <N> --host <worker>` (or `--caps` / fallback scheduling) takes the `codeo issue` fallback path and starts the container or worktree on `<worker>`, both the `[7/7] container` step line and the stdout `host:` line report `<worker>`, not `local`.
- [ ] When the `codeo issue` fallback path starts locally (or starts a sandbox), both lines continue to report `local`.
- [ ] Automated tests cover both `home_pick` with a legacy owner-slug home container and `codeo go` fallback host reporting when `codeo issue` starts on a remote pool worker.

### Out of Scope

- Automatically renaming existing `codeo-<owner>-home` containers to the hashed owner-slug format.
- Changing how `codeo-pool.sh` picks or schedules workers.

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

- `.devcontainer/codeo` (`home_pick`, `resolve_name`, `go_start_container`, `cmd_issue`, `cmd_go`)
- `.devcontainer/codeo-pool.sh` (`cmd_start`)
- Observed during `codeo go 757 --host spark` on `linux.lan` (`codeo 1.15.0`)

## Log

- 2026-12-31 — Phase 1 root-cause investigation confirmed `home_pick` skips `legacy_owner_slug` and `go_start_container` fallback leaves `go_host=local`; full draft recorded for review gate · cost: unavailable · time: unavailable

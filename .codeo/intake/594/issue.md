# Issue #594 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/594 |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 4 (pool host capability tags and native macOS worktree workspaces for iOS). Filed as https://github.com/kbajpai/codeo/issues/594. Ready for `/codeo:triage` (to mark Ready) and `/codeo:init #594`.

## Questions

### Q1 — How should pool host capability routing work between Linux and macOS workers?

**Why it matters:** `pool.conf` currently treats all hosts as interchangeable Docker hosts (`<name> <user> <address> <port>`). With Linux (`spark.lan`, local) and macOS (`studio.lan`), iOS issues must route to a `macos,xcode` host while Linux Docker/KVM issues should stay on `linux,docker` hosts.
**Options:**
- (a) (Recommended) Add optional capability tags to `pool.conf` entries (e.g., `macos,xcode` vs `linux,docker,kvm`), let `.codeo/config.json` declare default runtime (`container` or `worktree`) and required capabilities (overridable per run with `--runtime` / `--host`), and filter eligible pool hosts accordingly.
- (b) Route only by explicit `--host <name>` flag without capability tags in `pool.conf`.

**Answer:**
(a) Add optional capability tags to `pool.conf` (`macos,xcode`, `linux,docker,kvm`) plus default runtime (`container` / `worktree`) and required capabilities in `.codeo/config.json`, overridable via `--runtime` / `--host`.

### Q2 — What lifecycle parity should native worktree workspaces have with issue containers?

**Why it matters:** Determines whether `codeo shell`, `codeo ls`, `codeo rm`, `codeo done`, `codeo go`, and issue tracking comments treat a native macOS worktree as a first-class issue workspace.
**Options:**
- (a) (Recommended) Full lifecycle parity — `codeo issue <N> --runtime worktree` creates an isolated git worktree on the target host (under a dedicated worktree root, off a shared repo mirror), writes `.codeo/active`, passes `role.sh` (`issue:<N>`), supports `codeo shell <N>` (SSH into that worktree), `codeo open <N>` (VS Code / Remote-SSH hint), `codeo ls`, `codeo rm <N>`, `codeo done <N>`, and issue tracking comments.
- (b) Minimal MVP — only `codeo issue <N> --runtime worktree`, `codeo shell <N>`, and `codeo rm <N>` (skip `codeo go` and tracking comment rows for worktrees).

**Answer:**
(a) Full lifecycle parity (`issue`, `go`, `shell`, `open`, `ls`, `rm`, `done`, `.codeo/active`, `role.sh`, tracking comments) using git worktrees off a host mirror clone.

### Q3 — Should native worktree workspaces work on both macOS and Linux hosts, or macOS only?

**Why it matters:** Native git worktrees are standard git + bash 4.3+, so keeping the implementation OS-neutral lets Linux hosts also use `--runtime worktree` when desired and makes automated testing on Linux straightforward.
**Options:**
- (a) (Recommended) Keep the worktree workspace implementation OS-neutral (works on both macOS and Linux hosts), while `pool.conf` capability tags (`macos,xcode`) handle routing iOS workloads specifically to Mac hosts.
- (b) Restrict `--runtime worktree` to macOS hosts only.

**Answer:**
(a) Keep the worktree workspace implementation OS-neutral (macOS + Linux), using `pool.conf` capability tags (`macos,xcode`) to route iOS workloads specifically to Mac hosts.

## Notes

- Phase 4 of 4 to enable first-class native iOS (Xcode/Simulators) development on `studio.lan` within `codeo`'s workflow and pool model.
- Related code: `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/scripts/role.sh`.

### Draft for review gate

- **Title:** Phase 4: Add pool host capability tags and OS-neutral native git-worktree issue workspaces for macOS/iOS
- **Issue Type:** _(none — user-owned repository)_
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Gap with no acceptable workaround for developing native iOS (Xcode/Simulators) apps within codeo's pool and issue workflow.

```markdown
### Description

Add host capability tags to `pool.conf` (such as `macos,xcode` vs `linux,docker,kvm`) and implement OS-neutral native git-worktree issue workspaces (`--runtime worktree`) with full codeo lifecycle parity, enabling native iOS (Xcode/Simulators) development on macOS pool workers like `studio.lan` alongside Linux Docker containers.

### Motivation / Context

`codeo issue <N>` currently assumes every issue runs inside a Linux Docker container, and `pool.conf` treats all pool workers as identical Docker hosts (`<name> <user> <address> <port>`). Native iOS development requires macOS, Xcode, and iOS Simulators, which cannot run inside Linux Docker containers, while Linux backend/Android builds require Docker (and optionally `/dev/kvm`). Without host capability routing and native worktree workspaces, a `frontend` monorepo containing iOS and Android apps cannot use `codeo`'s full pool and issue workflow natively.

### Key Requirements

- Extend `pool.conf` and `codeo serve add` / `codeo serve hosts` to support optional host capability tags (for example `macos,xcode`, `linux,docker,kvm`) while keeping existing 4-field `pool.conf` entries backward compatible.
- Allow `.codeo/config.json` to specify a project's default issue runtime (`container` or `worktree`, defaulting to `container`) and required host capabilities (overridable per invocation via `--runtime container|worktree` and `--host <name>` on `codeo issue` / `codeo go`).
- Update pool host selection (`home-launch.sh`, `codeo-pool.sh`, `codeo-serve.sh`) to filter eligible workers by required capabilities and fail clearly when no matching worker answers.
- Implement OS-neutral native git-worktree workspaces (`--runtime worktree`, working on both macOS and Linux hosts):
  - Maintain a per-repository bare/mirror clone on the target host and create one isolated git worktree per issue under a dedicated worktree root (e.g., `<worktree-root>/<codename>-<N>`).
  - Bind the workflow lock (`.codeo/active`), satisfy `role.sh` (`issue:<N>`), and record ownership/host metadata cleanly.
  - Provide full lifecycle parity with containers across `codeo issue`, `codeo go`, `codeo shell <N>` (SSH into the worktree directory on the holding host), `codeo open <N>` (VS Code Remote-SSH / local open), `codeo ls`, `codeo rm <N>`, `codeo done <N>`, and issue tracking comments.

### Acceptance Criteria

- [ ] `pool.conf` accepts optional capability tags per host while remaining backward compatible with untagged entries, and `codeo serve hosts` displays each host's capabilities.
- [ ] Pool selection routes issue starts only to workers whose capability tags satisfy the project's/flag's requirements (e.g., `macos,xcode` routes to `studio.lan` and skips Linux-only workers) and reports a clear error if no matching host is reachable.
- [ ] `codeo issue <N> --runtime worktree` (and `codeo go <N>` when configured or flagged for `worktree`) creates an isolated git worktree on the target host (macOS or Linux), checks out the issue branch, writes `.codeo/active`, passes `role.sh` as `issue:<N>`, and records an active row on the issue's tracking comment.
- [ ] `codeo shell <N>`, `codeo open <N>`, `codeo ls`, `codeo rm <N>`, and `codeo done <N>` find and operate on native worktree workspaces across local and remote pool hosts with the same ownership checks, `--override`, and safe-removal proofs as containers.
- [ ] Removing a worktree workspace (`codeo rm <N>` / `codeo done <N>`) cleanly runs `git worktree remove`, prunes metadata, leaves other issues' worktrees intact, and marks the tracking row removed.
- [ ] Worktree workspace lifecycle and capability routing are covered by automated tests on both Linux and macOS (`gnu-free` / BSD-safe).

### Out of Scope

- Automated Xcode / Simulator provisioning or Apple signing certificate management inside `codeo` (assumed pre-installed on the macOS worker).
- Running macOS containers or virtual machines on Linux hosts.
- Cross-repository multi-PR orchestration between `backend` and `frontend` monorepos.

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

- `templates/containers/.devcontainer/codeo-pool.sh`
- `templates/containers/.devcontainer/codeo-serve.sh`
- `templates/containers/.devcontainer/codeo-container.sh`
- `templates/containers/.devcontainer/codeo-track.sh`
- `templates/containers/.devcontainer/scripts/home-launch.sh`
- `templates/containers/.devcontainer/scripts/role.sh`
```

## Outcome

- **Issue:** https://github.com/kbajpai/codeo/issues/594
- **Title:** Phase 4: Add pool host capability tags and OS-neutral native git-worktree issue workspaces for macOS/iOS
- **Labels:** `enhancement`, `priority: high`

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
- 2026-12-24 — Q1-Q3 answered and draft prepared for Step 6 review gate · cost: codeo 1.8.0
- 2026-12-24 — filed as #594 (https://github.com/kbajpai/codeo/issues/594) · cost: codeo 1.8.0

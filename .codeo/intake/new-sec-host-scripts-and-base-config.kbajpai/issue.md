# Issue — issue

## Status

Drafted for Review Gate (Phase 1 — Host & Container Trust Boundary, plan item `S1`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Bundle host CLI scripts in verified releases and read executable config/overlays from base branch
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Closes host remote code execution vectors via unverified repo-hosted script downloads and working-tree config/overlay execution, with no acceptable workaround in multi-developer repos.

## Draft Body

### Description

Eliminate host-side execution of unverified scripts and executable config/overlays sourced from arbitrary repositories or unmerged working trees. Bundle all host CLI helper scripts inside `codeo`'s checksum-verified release artifacts (`SHA256SUMS`), require explicit project registration before CWD host actions run, read executable `.codeo/overlays/*.md` and config hooks from committed `origin/<baseBranch>`, and make `/codeo:doctor` read-only by default.

### Motivation / Context

In a multi-developer project, checking out a colleague's PR branch or cloning a third-party repository should never grant arbitrary host code execution. Today:
- `.devcontainer/codeo` (`project_detect_cwd` + `ensure_home`) and `.devcontainer/codeo-serve.sh` (`ensure_project_scripts`) download `.devcontainer/codeo-container.sh`, `codeo-worktree.sh`, and sibling scripts from mutable raw GitHub URLs with no checksum verification and execute them directly on the host.
- `codeo-worktree.sh` is omitted from `SHA256SUMS`, `install.sh`, and `codeo update`.
- `/codeo:doctor` executes working-tree `.suites[].preflight`, repo-relative `.review.*.command` paths, and `.devcontainer/scripts/{home-launch,image-check}.sh`.
- `scripts/overlay.sh` reads `.codeo/overlays/<skill>.md` from the working tree (not `origin/<baseBranch>`), letting an unmerged branch inject shell commands into skills before any lock or review.

### Key Requirements

1. **Bundle and checksum-verify all host CLI scripts:**
   - Include `.devcontainer/codeo-worktree.sh` alongside the other host CLI scripts in `SHA256SUMS`, `install.sh`, `codeo update`, and `tools/release.sh`.
   - Stop downloading and executing per-project copies of `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-worktree.sh`, or `codeo-serve.sh` from adopter repositories; run the verified release-bundled copies parameterized by project config (`codename`, `repo`, `baseBranch`).
   - Require explicit project registration (`projects.json` via `codeo project add`) before CWD auto-detection triggers host script execution.
2. **Read executable overlays and hooks strictly from committed `origin/<baseBranch>`:**
   - Update `scripts/overlay.sh` to read `.codeo/overlays/<skill>.md` from `origin/<baseBranch>` by default (failing or warning clearly rather than executing unmerged working-tree overlays).
   - Read `.environment.hooks.*` and `.hooks.onLeaseChange` in `scripts/intake.sh` from `origin/<baseBranch>:.codeo/config.json` by default (or require explicit opt-in when the working tree differs from `origin/<baseBranch>`).
3. **Make `/codeo:doctor` read-only by default & lock down `review.*.command`:**
   - Do not execute working-tree `.suites[].preflight` or working-tree `.devcontainer/scripts/*` during `/codeo:doctor` unless explicitly opted in (e.g., `--run-probes` or verified match against `origin/<baseBranch>`).
   - Restrict `review.*.command` in `.codeo/config.json` to bare executable names on `PATH` (forbidding `/` or relative `./` paths in repo config).
   - Require user-local opt-in rather than working-tree `review.crossEngine: true` before invoking cross-engine commands.

### Acceptance Criteria

- [ ] `SHA256SUMS`, `install.sh`, and `codeo update` include and verify `.devcontainer/codeo-worktree.sh`, and neither `codeo` nor `codeo-serve.sh` downloads or executes host scripts from external project repositories.
- [ ] Running `codeo` commands in an unregistered repository or on an unmerged PR branch that edits `.codeo/config.json` does not download or execute unverified host scripts.
- [ ] `scripts/overlay.sh` reads `.codeo/overlays/<skill>.md` from `origin/<baseBranch>` rather than an unmerged working tree, with automated test coverage.
- [ ] `/codeo:doctor` does not execute modified working-tree `suites[].preflight` or repo-relative `review.*.command` paths, and rejects `/` in `review.*.command`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Signing `SHA256SUMS` with external key infrastructure (cosign/minisign) and pinning third-party GitHub Actions or `superpowers` (tracked in S10).
- Container runtime/volume/Compose hardening (tracked in S2).

### Open Questions

For `/codeo:plan`:
- How should developers editing overlays on `codeo` itself (or adopter repos modifying overlays in a PR) opt in to testing a branch's overlay changes safely (e.g., an explicit env/flag)?
- Should `codeo` remove per-project host script syncing entirely in one release or keep a clear deprecation error if an old pool worker expects per-project scripts?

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

- `.devcontainer/codeo` (`project_detect_cwd`, `ensure_home`, `run_script`, `cmd_update`)
- `.devcontainer/codeo-serve.sh` (`ensure_project_scripts`)
- `install.sh`, `SHA256SUMS`, `tools/release.sh`
- `scripts/overlay.sh`, `scripts/doctor.sh`, `scripts/review.sh`, `scripts/intake.sh`, `lib/engine.sh`
- Coordinate with: `#606` (`.devcontainer/codeo` / `templates/containers.manifest`)

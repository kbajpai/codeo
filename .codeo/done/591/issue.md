# Issue #591 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/591 |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 1 (multi-project host CLI, multi-repo `serve`/`gate`, and `codeo-init.sh` onboarding fixes). Filed as https://github.com/kbajpai/codeo/issues/591. Ready for `/codeo:triage` (to mark Ready) and `/codeo:init #591`.

## Questions

### Q1 — How should `codeo` resolve the target project when run outside a git checkout?

**Why it matters:** Today every adopted project overwrites `~/.local/bin/codeo` with its own hardcoded `@CODENAME@` and `@REPO_SLUG@`. Moving to one project-aware `codeo` CLI requires a clear lookup rule when the engineer runs `codeo home`, `codeo ls`, or `codeo go <N>` from `~` instead of inside a repo clone.
**Options:**
- (a) (Recommended) Detect from cwd `.codeo/config.json` first; outside a repo, use `--project <codename>`, else a saved default (`codeo project use <codename>`), else the sole registered project; error clearly if multiple projects are registered with no default set.
- (b) Always require `--project <codename>` whenever outside a project checkout (no saved default).
- (c) Keep one wrapper command per project (`~/.local/bin/<codename>`) instead of a single `codeo` binary.

**Answer:**
(a) Auto-detect from cwd `.codeo/config.json`; outside a repo use `--project <codename>`, else saved default (`codeo project use <codename>`), else sole registered project, erroring clearly if ambiguous.

### Q2 — How far should Phase 1 go on multi-project `codeo serve` and `codeo gate`?

**Why it matters:** Sharing one controller and pool workers (`studio.lan`, `spark.lan`) across `codeo`, `backend`, and `frontend` changes how `serve.conf`/`pool.conf` and `gate watch` are structured.
**Options:**
- (a) (Recommended) One host `codeo` binary with per-project isolated state (`$CODEO_HOME/<codename>`), plus a shared host service / `pool.conf` so one `codeo serve install` + `codeo serve add` serves all registered projects without re-installing per repo; run `codeo gate` per project (`--project <codename>`, compatible with systemd template units `codeo-gate@<codename>.timer`) and leave a unified single-process `codeo gate watch --all` daemon to a follow-up.
- (b) Keep `codeo serve` and `codeo gate` strictly per-project (separate service setup per project), only solving `~/.local/bin/codeo` multiplexing here.
- (c) Include a unified multi-repo `codeo gate watch --all` daemon in Phase 1 as well.

**Answer:**
(a) One `~/.local/bin/codeo` with isolated per-project state (`$CODEO_HOME/<codename>`), shared host service / `pool.conf` across registered projects, and per-project `codeo gate --project <codename>`; leave unified `gate watch --all` daemon to a follow-up.

### Q3 — Should Phase 1 also include the `codeo-init.sh` onboarding fixes (`--engine` flag and removing the stale private-repo failure note)?

**Why it matters:** `scripts/codeo-init.sh` still prints a stale note claiming private repos fail with containers and does not accept `--engine claude|agy|both` (causing `--scope project` to fail on `agy`-only hosts). Fixing both here unblocks onboarding new private repos cleanly.
**Options:**
- (a) (Recommended) Include both `codeo-init.sh` fixes in Phase 1.
- (b) File `codeo-init.sh` fixes as a separate issue.

**Answer:**
(a) Include `--engine claude|agy|both` and removing the stale private-repo warning in Phase 1.

## Notes

- Phase 1 of 4 for using `codeo` across `kbajpai/codeo` plus external `backend` (.NET/Python on GCP) and `frontend` (iOS/Android) monorepos on the same hosts.
- Related docs/code: `docs/container-templates.md`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `scripts/codeo-init.sh`.

### Draft for review gate

- **Title:** Phase 1: Make `codeo` host CLI project-aware across multiple repositories and fix `codeo-init.sh` onboarding
- **Issue Type:** _(none — user-owned repository)_
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Gap affecting normal multi-repo host use with no acceptable workaround, and work that adopting codeo on the backend and frontend monorepos depends on.

```markdown
### Description

Make `~/.local/bin/codeo` project-aware so a single host installation can manage multiple codeo-adopted repositories side by side (for example, `kbajpai/codeo`, a `backend` monorepo, and a `frontend` monorepo) without overwriting `~/.local/bin/codeo`, man pages, shell completions, or host-service config. Include the two `scripts/codeo-init.sh` onboarding fixes needed when adopting new private or `agy`-only repositories.

### Motivation / Context

Today every adopted repository renders its own `.devcontainer/codeo` with hardcoded `@CODENAME@` and `@REPO_SLUG@` and installs it to `~/.local/bin/codeo`. Adopting a second repository on the same machine overwrites the first project's CLI, and sharing pool workers (`studio.lan`, `spark.lan`) across projects requires separate per-project host-service setups. In addition, `scripts/codeo-init.sh` still prints a stale warning claiming private repositories fail with containers (even though authenticated `gh` token fetches/clones now work) and does not accept `--engine claude|agy|both`, causing `--scope project` to fail on `agy`-only hosts.

### Key Requirements

- Replace the per-repo overwrite model with a single project-aware `~/.local/bin/codeo` host command backed by a per-user project registry (while keeping per-project state isolated under each project's own `$CODEO_HOME/<codename>` directory).
- Resolve the target project automatically in deterministic order:
  1. Explicit `--project <codename>` flag when provided.
  2. The repository enclosing the current working directory (`.codeo/config.json`) when inside a codeo project checkout.
  3. Saved default project (`codeo project use <codename>`), or the sole registered project when only one exists.
  4. Fail with a clear actionable error listing registered projects when outside a checkout and multiple projects exist with no default set.
- Provide project management subcommands (registering/listing/selecting/removing projects) while keeping existing single-project workflows backward compatible.
- Support a shared host service and `pool.conf` so one `codeo serve install` on a controller and one `codeo serve add` per worker serves all registered projects without reinstalling the service per repository.
- Support `--project <codename>` on `codeo gate` (compatible with per-project systemd template units such as `codeo-gate@<codename>.timer`).
- Update `scripts/codeo-init.sh` to remove the stale private-repository failure warning and add `--engine claude|agy|both` support (omitting `--scope project` when targeting `agy`).

### Acceptance Criteria

- [ ] Two or more distinct codeo repositories (including `kbajpai/codeo` and an adopted repo) can be registered and operated (`home`, `issue`, `shell`, `ls`, `rm`, `go`, `done`, `gate`) from one `~/.local/bin/codeo` installation without clobbering binaries, man pages, completions, or state.
- [ ] Running `codeo` inside a registered project checkout automatically targets that project; running outside a checkout uses `--project <codename>`, else the saved default, else the sole registered project, and exits non-zero with a clear message when ambiguous.
- [ ] One `codeo serve install` on a controller and one `codeo serve add` per pool worker can launch issue containers for any registered project without re-enrolling the worker per repository.
- [ ] `codeo gate --project <codename>` (and `codeo gate` inside a project checkout) operates against that project's config, lock, and queue cleanly without colliding with other projects.
- [ ] `scripts/codeo-init.sh` no longer prints the stale warning that private repositories fail with containers, and accepts `--engine claude|agy|both` cleanly on `agy`-only and dual-engine hosts.
- [ ] Existing single-project `codeo` usage, `install.sh`, `codeo update`, and `/codeo:doctor` remain backward compatible and pass the full test suite (Linux and macOS).

### Out of Scope

- A single unified multi-repo `codeo gate watch --all` daemon process (per-project `codeo gate --project <codename>` and systemd template units cover multi-repo gating in this issue).
- Multi-version simultaneous host plugin installs (Claude Code / `agy` host plugin pinning across repos).
- Configurable container runtime options (Phase 2), suite-driven `codeo gate` execution (Phase 3), and native macOS worktrees / pool capability tags (Phase 4).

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

- `docs/container-templates.md` ("One `codeo` command per machine")
- `templates/containers/.devcontainer/codeo`
- `templates/containers/.devcontainer/codeo-serve.sh`
- `templates/containers/.devcontainer/codeo-pool.sh`
- `scripts/codeo-init.sh`
```

## Outcome

- **Issue:** https://github.com/kbajpai/codeo/issues/591
- **Title:** Phase 1: Make codeo host CLI project-aware across multiple repositories and fix codeo-init.sh onboarding
- **Labels:** `enhancement`, `priority: high`

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
- 2026-12-24 — Q1-Q3 answered and draft prepared for Step 6 review gate · cost: codeo 1.8.0
- 2026-12-24 — filed as #591 (https://github.com/kbajpai/codeo/issues/591) · cost: codeo 1.8.0

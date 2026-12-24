# Plan: Phase 1 — Project-Aware `codeo` Host CLI, Shared Host Service, and `codeo-init.sh` Fixes (#591)

## Goal

Allow one `~/.local/bin/codeo` installation and one `codeo serve` controller/worker pool setup to operate multiple codeo-adopted repositories side by side (`kbajpai/codeo`, `backend`, `frontend`, etc.) without clobbering binaries, man pages, completions, or state, and fix `scripts/codeo-init.sh` onboarding for private and `agy`-only repositories.

## Architecture

```mermaid
flowchart TD
    U[codeo command] --> P{--project flag?}
    P -- yes --> R1[Look up in projects.json]
    P -- no --> C{cwd has .codeo/config.json?}
    C -- yes --> R2[Use cwd project config]
    C -- no --> D{projects.json default or sole?}
    D -- default/sole --> R3[Use registry project]
    D -- 2+ and no default --> E[Exit 1: ambiguous project]
    D -- absent/empty --> R4[Fallback to built-in @CODENAME@]
    R1 & R2 & R3 & R4 --> H["Isolated $CODEO_HOME/<codename>"]
    H --> S["Shared host service (serve-projects.conf + project-scoped SSH verbs)"]
    H --> G["codeo gate --project <codename> (cd to proj_path)"]
```

## Tasks

1. **`scripts/codeo-init.sh` onboarding fixes**
   - Remove the stale warning claiming private repositories fail with containers; replace with an accurate note referencing `gh auth login` / `GH_TOKEN`.
   - Add `--engine claude|agy|both` to both the standalone fetch wrapper and main parser, forward `--engine` to `install.sh`, skip prompting for `--scope` when targeting `agy` alone, and refuse `--engine agy --scope project` with exit 2.

2. **Per-user project registry & project-aware `codeo` host CLI (`templates/containers/.devcontainer/codeo`)**
   - Store registered projects in `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/projects.json` (ignoring relative `XDG_CONFIG_HOME`, `0700` dir, `0600` file, symlink refusal on write, atomic temp-file rename).
   - Add `codeo project add|list|ls|use|remove|rm|current`.
   - Support `--project <codename>` globally (before or after subcommand, before `--`), including `codeo gate --project <codename>`.
   - Parameterize runtime codename, repo slug, base branch, and checkout path (`proj_codename`, `proj_repo_slug`, `proj_base_branch`, `proj_path`) while preserving `upd_codename=@CODENAME@` and raw URL fallback for backward compatibility with `install.sh` and single-project usage.
   - Guard `cmd_update` so updating an adopted project through the universal `codeo` CLI refreshes that project's helper scripts in `$CODEO_HOME` without clobbering `~/.local/bin/codeo`, `codeo.1`, or shell completions.
   - Update `help_text`, `codeo_man_page`, `templates/containers/.devcontainer/codeo.1`, and bash/zsh completions.

3. **Shared multi-project host service & pool (`codeo-serve.sh`, `codeo-pool.sh`, `home-launch.sh`)**
   - Extend `codeo-serve.sh` with strictly validated project-scoped SSH requests (`status <N> <codename>`, `start <N> <branch> <codename>`), `register <codename> <owner/repo> <baseBranch>`, and `holds <N> [<codename>]`.
   - Persist trusted project mappings in `$(serve_home)/serve-projects.conf` (`<codename> <owner/repo> <baseBranch>`, line-parsed, never sourced); fail closed on unknown project codenames.
   - Allow `codeo-serve.sh install` / `sync` for a second project to reuse the controller's existing SSH keypair and `pool.conf` when writing `<codename>-serve-<owner>` (with `project=<codename>` stored on the volume) and automatically register the project on enrolled pool workers.
   - Have `codeo-pool.sh add` automatically sync all registered projects to a newly enrolled worker, and `codeo-pool.sh holder` pass `<codename>` to `holds` when targeting a registered project.
   - Update `.devcontainer/scripts/home-launch.sh` to read optional `project=<codename>` from the mounted serve volume and append `<codename>` to `status` and `start` requests when present.

4. **Templates, tests, docs, and changelog**
   - Stamp managed templates (`scripts/containers.sh --stamp`) and re-render `.devcontainer/` (`scripts/containers.sh --force`).
   - Add/update tests: `tests/codeo-command-project.test.sh`, `tests/init.test.sh`, `tests/codeo-help.test.sh`, `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/home-launch.test.sh` (if present), verifying BSD/macOS `gnu-free` compliance.
   - Update docs (`docs/container-templates.md`, `docs/quickstart.md`, `docs/setting-up.md`, `docs/updating.md`, `.devcontainer/README.md`) and add `changelog.d/591-multi-project-host-cli.md`.

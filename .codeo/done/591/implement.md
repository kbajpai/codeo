# Issue #591 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/591 |
| Branch | `feat/591-phase-1-make-codeo-host` |
| Updated | 2026-12-24 |

## Where this stands

Implemented and verified on `c5aa362` (including QC review fix rounds `80a45de` and `c5aa362`). Next is `/codeo:qc`.

## Questions

None.

## Notes

- All managed container templates were re-embedded (`tools/man-embed.sh`), stamped (`scripts/containers.sh --stamp`), and rendered (`scripts/containers.sh --force`).

## Outcome

**Built.**
- `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, and rendered `.devcontainer/codeo`, `.devcontainer/codeo.1` (`65479db`):
  - Per-user project registry `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/projects.json` (absolute `XDG_CONFIG_HOME` only, `0700` dir, `0600` file, symlink refusal on write, atomic temp-file rename, corrupt JSON refusal).
  - `codeo project add|list|ls|use|remove|rm|current` subcommands and global `--project <codename>` flag (accepted before or after subcommands before `--`, including `codeo gate --project <codename>`).
  - Deterministic project resolution: `--project <codename>` > cwd `.codeo/config.json` > saved `default` > sole registered project > exit `1` when ambiguous > built-in `@CODENAME@` when registry is absent/empty.
  - Per-project isolated `CODEO_HOME` (`${XDG_DATA_HOME:-~/.local/share}/<codename>` or existing non-git `~/<codename>`), parameterized `@CODENAME@` / `@REPO_SLUG@` / `@BASE_BRANCH@` across host commands, helper-only `codeo update` when universal `codeo` targets an adopted project (never clobbering `~/.local/bin/codeo`, `codeo.1`, or shell completions), and `codeo gate --project <codename>` running `gate.sh` from the project's recorded checkout path.
  - Shared controller `serve_home()` fallback and `codeo serve sync|register|holds <N> [<codename>]`.
- `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `.devcontainer/scripts/home-launch.sh`, `templates/containers.manifest`, and rendered `.devcontainer/{codeo-serve.sh,codeo-pool.sh}` (`65479db`):
  - Strictly validated multi-project SSH forced-command grammar (`status <N> <codename>`, `start <N> <branch> <codename>`), preserving 100% compatibility for single-project requests.
  - Trusted `serve-projects.conf` (`<codename> <owner/repo> <baseBranch>`, line-parsed, never sourced), `cmd_register`, `cmd_sync`, `ensure_project_scripts` (with `gh auth token` for private repos), `cmd_holds <N> [<codename>]`, `codeo-pool.sh` `holder`/`run --project`/`add` auto-registration, and `home-launch.sh` `$dir/project` marker forwarding.
- `scripts/codeo-init.sh` (`4e289cc`):
  - Replaced stale private-repo failure warning with accurate `gh auth login` / `GH_TOKEN` guidance.
  - Added `--engine claude|agy|both` (standalone fetch + main parser), forwarded to `install.sh`, skipped Claude scope prompt on `agy`-only hosts, and refused `--engine agy --scope project` with exit `2`.
- `tests/codeo-command-project.test.sh`, `tests/serve-multiproject.test.sh`, and updates to `tests/{codeo-help,completion,manpage,init,codeo-command-go-done-serve,readme}.test.sh` (`22bd615`).
- `docs/{container-templates,gate,setting-up,updating}.md`, `.devcontainer/README.md`, and `changelog.d/591.md` (`77dbf0e`).

**Build.** Suite `shell`, build command `true`: exit 0.

**Test evidence.** On `77dbf0e`: `bash tools/shellcheck.sh` exit 0, `bash tools/man-embed.sh --check` exit 0, `bash scripts/containers.sh --check` exit 0, `bash tests/codeo-command-project.test.sh` exit 0, `bash tests/serve-multiproject.test.sh` exit 0, `bash tests/codeo-command-go-done-serve.test.sh` exit 0, `bash tests/gnu-free.test.sh` exit 0, `bash tests/readme.test.sh` exit 0, `bash tests/init.test.sh` exit 0, `bash tests/cmd-mode.test.sh` exit 0, `bash tests/close-removal.test.sh` exit 0, `bash tests/install.test.sh` exit 0.

## Log

- 2026-12-24 — implemented #591 (`77dbf0e`), targeted suites and checks green · cost: unavailable · time: unavailable
- 2026-12-24 — addressed QC review rounds 1–2 (`80a45de`, `c5aa362`), re-stamped templates and verified · cost: unavailable · time: unavailable

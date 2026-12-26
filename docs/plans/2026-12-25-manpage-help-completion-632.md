# Issue #632 — Man page, help and tab completion gaps left after the #606 overhaul

## Goal

Close every documentation, help-text, tab-completion, and CI lint gap recorded in #606's `qc.md` (F12, F25–F30, and Notes) without changing the runtime behavior of any command:

1. Fix `codeo gate <Tab>` completion (bash and zsh) so `run` and `config` are offered alongside all other `scripts/gate.sh` subcommands, and update the `codeo completion` help and man-page descriptions.
2. Fix `templates/containers/.devcontainer/codeo.1` gaps: add `DOCKER_HOST`, document `serve hosts` `STATUS` values and `CODEO_POOL_TIMEOUT` reporting for `serve hosts`, remove the stray `)` in `EXIT STATUS` `4`, expand `EXIT STATUS` `4` to cover a suite's failed preflight and missing/unreachable Docker for container suites, and clarify that `CODEO_HOME`'s default uses another registered project's own codename.
3. Fix the two `CODEO_CONTEXT` help texts (`home` and `issue`) in `templates/containers/.devcontainer/codeo` that omit `"otherwise"`.
4. Add `sync` to the controller-only verbs in `.devcontainer/README.md` and `docs/troubleshooting.md`.
5. Install `mandoc` in `.github/workflows/ci.yml` (`shard` job) and fail rather than skip in `tests/manpage.test.sh` when `mandoc` is missing under `CI` or prints any lint warning.
6. Add tests across `tests/completion.test.sh`, `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, and `tests/ci-workflow.test.sh`, re-embed the man page (`tools/man-embed.sh`), re-stamp/render templates (`scripts/containers.sh`), and add `changelog.d/632.md`.

## Tasks

### Task 1 — Tab completion for `codeo gate` (`templates/containers/.devcontainer/codeo`)

- Update `comp_values()`'s regex from `^  ([^-< ][^ ]*)  +(.*)$` to `^  ([^-< ][^ ]*)( [^ ]+)?  +(.*)$` (reading description from `${BASH_REMATCH[3]}`), so `run <PR#>` and `config set|unset|get|show` in `help_text gate` OPTIONS are extracted as `run` and `config` for both `comp_bash` and `comp_zsh`.
- Add `gate` to `comp_single_value()` so `codeo gate <Tab>` (and `codeo gate --project <name> <Tab>`) offers all eight subcommands (`config`, `next`, `queue`, `run`, `settings`, `status`, `unqueue`, `watch`) at `pos == 0`, while `codeo gate run <Tab>` does not repeat subcommands at `pos >= 1`.
- Remove `(not run or config)` from `help_text completion` in `templates/containers/.devcontainer/codeo` and update `codeo completion` in `templates/containers/.devcontainer/codeo.1` to list all eight `codeo gate` subcommands (`run`, `next`, `watch`, `queue`, `unqueue`, `status`, `settings`, `config`).

### Task 2 — `codeo(1)` man page fixes (`templates/containers/.devcontainer/codeo.1`) and help alignment

- **F25:** Remove the stray `)` ending `EXIT STATUS` `4` (`could not remove).` → `could not remove.`).
- **F26:** Update `EXIT STATUS` `4` (in `codeo.1` and aligned in `help_text gate`) to name a suite's failed preflight (such as `shellcheck`) and missing or unreachable Docker for a container suite.
- **F27:** Clarify in `ENVIRONMENT` (`CODEO_HOME`, `XDG_DATA_HOME`) and `FILES` (`$CODEO_HOME`) that for another registered project, its own codename replaces `@CODENAME@` (preserving `~/@CODENAME@` so `case_no_placeholder_survives_a_render` passes).
- **F28:** Add `.B DOCKER_HOST` in `ENVIRONMENT` (right after `DOCKER_CONFIG`), documenting that when `container.dockerSocket` is enabled in `.codeo/config.json` and `DOCKER_HOST` starts with `unix://`, `codeo-container.sh` mounts that socket path at `/var/run/docker.sock` (otherwise `/var/run/docker.sock`).
- **F29:** Document `serve hosts` `STATUS` values (`up`, `timeout`, `refused`, `down`, or `unprobed` when the controller cannot run the probe, with the reason on stderr) under `codeo serve`, and update `CODEO_POOL_TIMEOUT` so it distinguishes `docker did not answer` (holder lookups and `codeo list`) from `timeout` (`codeo serve hosts`).

### Task 3 — `CODEO_CONTEXT` help texts (`templates/containers/.devcontainer/codeo`, F30)

- Add missing `otherwise ` to the `CODEO_CONTEXT` continuation line in `help_text` for `home` and `issue` (`otherwise the image is built from the local checkout ...`), matching `overview`.

### Task 4 — Controller-only `sync` in `.devcontainer/README.md` and `docs/troubleshooting.md`

- `.devcontainer/README.md`: include `sync` in the `serve.conf`-missing `machine_role` list, append `So does \`sync\`.` after the shared roles sentence (preserving `case_serve_roles_sentence_is_the_same_everywhere`), and list `serve sync` in the `controller`, `worker`, and `unconfigured` rows of the Roles table.
- `docs/troubleshooting.md`: add `codeo serve sync`'s controller-only refusal to the Symptom and `sync` to the Cause in the worker-refusal entry, and include `serve sync` in the `cannot tell who you are` entry.

### Task 5 — CI `mandoc` installation and non-skipping lint enforcement (F12)

- `.github/workflows/ci.yml`: install `mandoc` (`sudo apt-get update -qq && sudo apt-get install -y --no-install-recommends mandoc`) in the `shard` job before running `tests/run.sh --shard`.
- `tests/manpage.test.sh`: introduce a `mandoc_lint` helper (and enforce `CI` presence in `render_page`, `case_mandoc_lint_is_silent`, and `case_rendered_lines_fit_80_columns`) so that when `CI` is non-empty and `mandoc` is absent, the test fails instead of skipping, and any warning or non-zero exit from `mandoc -T lint` fails the test.

### Task 6 — Tests, template embedding/stamping, and changelog

- Add/update tests in:
  - `tests/completion.test.sh`: verify `codeo gate ""` (bash and zsh) offers all eight `scripts/gate.sh` subcommands including `run` and `config`, `codeo gate --project foo ""` offers them, and `codeo gate run ""` offers nothing.
  - `tests/manpage.test.sh`: verify `DOCKER_HOST`, `serve hosts` `STATUS` values, `CODEO_POOL_TIMEOUT` `timeout`, `EXIT STATUS` `4` (no stray `)`, mentions preflight and Docker), `CODEO_HOME` other-project codename wording, `codeo completion` listing `run` and `config`, and `mandoc_lint` failing on warnings and in `CI` without `mandoc`.
  - `tests/codeo-help.test.sh`: verify `home` and `issue` `CODEO_CONTEXT` help texts include `otherwise`, `completion` help drops `(not run or config)`, and `.devcontainer/README.md` and `docs/troubleshooting.md` list `sync` as controller-only.
  - `tests/ci-workflow.test.sh`: verify the `shard` job installs `mandoc` before running `tests/run.sh`.
- Run `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
- Add `changelog.d/632.md`.

## Verification

- `bash scripts/containers.sh --check`
- `bash tools/man-embed.sh --check`
- `bash tools/shellcheck.sh`
- `bash tests/completion.test.sh`
- `bash tests/manpage.test.sh`
- `bash tests/man-embed.test.sh`
- `bash tests/codeo-help.test.sh`
- `bash tests/ci-workflow.test.sh`
- `bash tests/readme.test.sh`
- `bash tests/containers.test.sh`
- `bash tests/env-docs.test.sh`
- `groff -man -ww -z` / `man -l` and 80-column rendered-width check (plus `mandoc -T lint` if installed)

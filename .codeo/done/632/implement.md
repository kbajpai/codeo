# Issue #632 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/632 |
| Branch | `docs/632-man-page-help-tab-completion` |
| Updated | 2026-12-25 |

## Where this stands

Implemented all six tasks of `docs/plans/2026-12-25-manpage-help-completion-632.md` and merged `origin/main` (`7a7f8a31`); all targeted suites, `scripts/containers.sh --check`, `tools/man-embed.sh --check`, and `tools/shellcheck.sh` pass. Next: `/codeo:qc`.

## Questions

None.

## Notes

- `mandoc` is not installed on this host, so `tests/manpage.test.sh` skips the live `mandoc` invocations locally while still running `case_mandoc_lint_judges_warnings_and_ci` against fake `mandoc` and `CI=true`; additionally verified both `.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo.1` with `groff -man -Tutf8 -ww -z` (zero warnings) and `groff -man -Tascii -rLL=80n -P -c | col -b | awk 'length > 80'` (zero lines over 80 columns).

## Outcome

Built all six tasks of `docs/plans/2026-12-25-manpage-help-completion-632.md`:

- **Tab completion (`templates/containers/.devcontainer/codeo`):** updated `comp_values()` regex to allow an optional single-spaced argument placeholder before the description column (`^  ([^-< ][^ ]*)( [^ ]+)?  +(.*)$`) and added `gate` to `comp_single_value()`, so `codeo gate <Tab>` (in both bash and zsh) offers all eight `scripts/gate.sh` subcommands (`run`, `next`, `watch`, `queue`, `unqueue`, `status`, `settings`, `config`). Removed `(not run or config)` from `help_text completion` and listed all eight `codeo gate` subcommands in `codeo(1)`.
- **`codeo(1)` man page fixes (`templates/containers/.devcontainer/codeo.1`, F25–F29):**
  - Removed the stray `)` ending `EXIT STATUS` `4` (F25).
  - Expanded `EXIT STATUS` `4` (and aligned `help_text gate`) to mention a suite's failed preflight (such as `shellcheck`) and missing or unreachable Docker for a container suite (F26).
  - Clarified `CODEO_HOME` (and `XDG_DATA_HOME` / `FILES`) default for another registered project using its own codename in place of `@CODENAME@` (F27).
  - Added `.B DOCKER_HOST` in `ENVIRONMENT` explaining `unix://` socket mounting when `container.dockerSocket` is enabled (F28).
  - Documented `serve hosts` `STATUS` values (`up`, `timeout`, `refused`, `down`, `unprobed`) and updated `CODEO_POOL_TIMEOUT` to distinguish `docker did not answer` (lookups/`list`) from `timeout` (`serve hosts`) (F29).
- **Help texts (`templates/containers/.devcontainer/codeo`, F30):** restored missing `"otherwise"` in the `CODEO_CONTEXT` sentence of `home` and `issue` help texts.
- **Docs (`.devcontainer/README.md`, `docs/troubleshooting.md`):** added `sync` to the controller-only verbs (and Roles table / refusal symptoms / `cannot tell who you are` list), preserving the shared roles sentence checked by `tests/codeo-help.test.sh`.
- **CI `mandoc` lint enforcement (`.github/workflows/ci.yml`, `tests/manpage.test.sh`, F12):** added an `Install mandoc` step to the `shard` job before running `tests/run.sh --shard`, and updated `tests/manpage.test.sh` so missing `mandoc` under `CI` fails rather than skipping and any `mandoc -T lint` warning fails.
- **Tests, templates & changelog:** added regression coverage in `tests/completion.test.sh`, `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, and `tests/ci-workflow.test.sh`; ran `tools/man-embed.sh` and `scripts/containers.sh --stamp && --force && --check` (merged with `origin/main` `7a7f8a31`); added `changelog.d/632.md`.

Documentation changed: `.devcontainer/README.md`, `docs/troubleshooting.md`, `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo.1`, `changelog.d/632.md`.

Build: `bash -c true` exits 0.

Verification run (on merged tree `39605c2b`, with `ANTIGRAVITY_*`, `AGY_*`, `JETSKI_*` stripped):

- `bash scripts/containers.sh --check` — exit 0
- `bash tools/man-embed.sh --check` — exit 0
- `bash tools/shellcheck.sh` — exit 0
- `groff -man -Tutf8 -ww -z` & `groff -man -Tascii -rLL=80n -P -c | col -b | awk 'length > 80'` on both pages — exit 0, zero warnings, zero lines over 80 columns
- `bash tests/completion.test.sh` — all cases passed (`skip: no zsh`)
- `bash tests/manpage.test.sh` — all cases passed (`skip: no mandoc` locally; CI & warning behavior verified by `case_mandoc_lint_judges_warnings_and_ci`)
- `bash tests/man-embed.test.sh` — all cases passed
- `bash tests/codeo-help.test.sh` — all cases passed
- `bash tests/ci-workflow.test.sh` — all cases passed
- `bash tests/readme.test.sh` — all cases passed
- `bash tests/containers.test.sh` — all cases passed
- `bash tests/env-docs.test.sh` — all cases passed
- `bash tests/changelog.test.sh` — all cases passed
- `bash tests/template-manifest.test.sh` — all cases passed
- `bash tests/pipefail-safe.test.sh` — all cases passed

Deviations from the plan: none.

## Log

- 2026-12-25 — implemented: all 6 tasks complete, merged origin/main, templates embedded/stamped/rendered, targeted suites and shellcheck green · cost: unavailable · time: unavailable

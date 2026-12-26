# Issue #632 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/632 |
| Branch | `docs/632-man-page-help-tab-completion` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 graded `a4b450fb` against `origin/main` (`7a7f8a313a20406a8fa173b250903e9e814deb49`): all checks and targeted suites pass, no blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

- `mandoc` is not installed on this host; `tests/manpage.test.sh` skips the live `mandoc` invocations locally while verifying `mandoc_lint` warning/exit handling and `CI=true` non-skipping behavior via `case_mandoc_lint_judges_warnings_and_ci`. Both `.devcontainer/codeo.1` and `templates/containers/.devcontainer/codeo.1` were also verified with `groff -man -Tutf8 -ww -z` (zero warnings) and `groff -man -Tascii -rLL=80n -P -c | col -b | awk 'length > 80'` (zero lines over 80 columns), and `.github/workflows/ci.yml` installs `mandoc` in the `shard` job so GitHub Actions enforces `mandoc -T lint`.

## Outcome

### Round 1 — 2026-12-25

Graded base: 7a7f8a313a20406a8fa173b250903e9e814deb49

HEAD `a4b450fb` (merged with `origin/main` `7a7f8a31`, container templates re-embedded, re-stamped, and rendered cleanly).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/man-embed.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash scripts/dossier-check.sh .codeo/632` | exit 0 (zero `FAIL`) |
| `groff -man -Tutf8 -ww -z` on both pages | exit 0, zero warnings |
| `groff -man -Tascii -rLL=80n -P -c \| col -b \| awk 'length > 80'` on both pages | exit 0, zero lines over 80 columns |
| `bash tests/completion.test.sh` | exit 0, `all cases passed` (`skip: no zsh`) |
| `bash tests/manpage.test.sh` | exit 0, `all cases passed` (`skip: no mandoc` locally) |
| `bash tests/man-embed.test.sh` | exit 0, `all cases passed` |
| `bash tests/codeo-help.test.sh` | exit 0, `all cases passed` |
| `bash tests/ci-workflow.test.sh` | exit 0, `all cases passed` |
| `bash tests/readme.test.sh` | exit 0, `all cases passed` |
| `bash tests/containers.test.sh` | exit 0, `all cases passed` |
| `bash tests/env-docs.test.sh` | exit 0, `all cases passed` |
| `bash tests/changelog.test.sh` | exit 0, `all cases passed` |
| `bash tests/template-manifest.test.sh` | exit 0, `all cases passed` |
| `bash tests/pipefail-safe.test.sh` | exit 0, `all cases passed` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| Tab completion offers `run` and `config` after `codeo gate`. | met | `comp_values()` and `comp_single_value()` in `templates/containers/.devcontainer/codeo` offer all eight `scripts/gate.sh` subcommands (`config`, `next`, `queue`, `run`, `settings`, `status`, `unqueue`, `watch`) in bash and zsh; verified by `case_bash_behaviour`, `case_zsh_descriptions_and_serve_filtering`, and `case_gate_completion_matches_gate_sh` in `tests/completion.test.sh` |
| The listed page, help and docs gaps are fixed and `mandoc -T lint` stays silent. | met | Diff review of `templates/containers/.devcontainer/codeo.1` (F25–F29: `DOCKER_HOST`, `serve hosts` `STATUS` values, `CODEO_POOL_TIMEOUT` `timeout`, `EXIT STATUS` `4` stray `)` removed + preflight/Docker added, `CODEO_HOME` other-project codename default, `codeo completion` listing `run` and `config`), `templates/containers/.devcontainer/codeo` (F30: `"otherwise"` in `home`/`issue` `CODEO_CONTEXT` help, `gate` `EXIT STATUS` `4`, `completion` help), `.devcontainer/README.md` and `docs/troubleshooting.md` (`sync` among controller-only verbs), verified by `tests/manpage.test.sh`, `tests/codeo-help.test.sh`, `tests/readme.test.sh`, `tests/env-docs.test.sh`, and `groff -man -Tutf8 -ww -z` / 80-col width check (with CI `mandoc -T lint` enforced) |
| CI fails on a lint warning rather than skipping. | met | `.github/workflows/ci.yml` installs `mandoc` in the `shard` job before running `tests/run.sh --shard`, and `tests/manpage.test.sh` fails on any `mandoc -T lint` warning/non-zero exit and fails rather than skipping when `CI` is set and `mandoc` is absent; verified by `shard_job_installs_mandoc` in `tests/ci-workflow.test.sh` and `case_mandoc_lint_judges_warnings_and_ci` in `tests/manpage.test.sh` |

#### Documentation

`.devcontainer/README.md`, `docs/troubleshooting.md`, `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo.1`, and `changelog.d/632.md` match the implementation and #606 `qc.md` findings accurately.

#### Review

Inspected full `git diff origin/main..HEAD` across templates, rendered files, CI workflow, tests, and docs:

- No command runtime behavior changed (out of scope respected).
- Bash 3.2 and BSD/macOS portability preserved (`comp_values` uses the same ERE idiom as `comp_options`, and `tests/manpage.test.sh` / `tests/completion.test.sh` / `tests/ci-workflow.test.sh` stay POSIX/BSD portable).
- Template stamps (`codeo` 266, `codeo.1` 125), embedded man page (`tools/man-embed.sh --check`), and `templates/containers.manifest` verified by `scripts/containers.sh --check`.
- Every file in `git diff --stat origin/main..HEAD` matches `.codeo/632/plan.md`'s `### Footprint`.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — round 1: all checks and targeted suites pass on merged tree, no blocking findings; clear · cost: unavailable · time: unavailable

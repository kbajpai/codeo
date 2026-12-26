# Issue #626 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/626 |
| Branch | `fix/626-both-engines-installed-claude-failure` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. Targeted suites (`install`, `codeo-command-update`, `codeo-command-update-2`, `containers`, `changelog`, `template-manifest`, `container-stamp`, `pipefail-safe`), `containers.sh --check`, `shellcheck.sh`, and diff review all passed with zero blocking findings. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

Graded base: ab7bce75d05d8d399a977f8b24f4619df068a2cd

- Commit graded: `c99909b45ecee68dc59445961d63fe8afc118ed1`
- Checks verified:
  - `tests/install.test.sh` (clean env, `ANTIGRAVITY_*`/`AGY_*`/`JETSKI_*` unset) — pass (`all cases passed`)
  - `tests/codeo-command-update.test.sh` — pass (`all cases passed`)
  - `tests/codeo-command-update-2.test.sh` — pass (`all cases passed`)
  - `tests/containers.test.sh` — pass (`all cases passed`)
  - `tests/changelog.test.sh`, `tests/template-manifest.test.sh`, `tests/container-stamp.test.sh`, `tests/pipefail-safe.test.sh` — pass (`all cases passed`)
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass (exit 0)
  - `bash scripts/dossier-check.sh .codeo/626` — pass (exit 0)
- Diff & portability review (`origin/main..HEAD`):
  - `install.sh`: single-engine runs unchanged; dual-engine runs isolate Claude and `agy` in `set -euo pipefail` subshells so a Claude failure never stops `agy`, propagate `plugins_changed`/`agy_changed` via a `cli_tmps`-tracked temp file, report `partial`/`failed` summaries naming which engine succeeded and which failed (with accurate restart hints), and exit `1` when either failed.
  - `templates/containers/.devcontainer/codeo` (rendered to `.devcontainer/codeo`, stamp 262 in `templates/containers.manifest`): single-engine hosts unchanged; dual-engine hosts invoke `install.sh --plugin-only --version "$tag"` separately for `--engine claude` and `--engine agy`, report per-engine updates on stdout and per-engine errors on stderr, and exit `1` at the end of `cmd_update` (both `gets == 0` and `gets > 0` paths) without rolling back the CLI update.
  - Bash 3.2 + BSD/macOS portability verified across all changed scripts and tests (no `local -n`, `${var,,}`, `mapfile`, or GNU-only flags).
  - Blocking findings: none.

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| With a failing Claude half, the `agy` plugin is still installed or updated | met | `t_both_engines_claude_failure_still_installs_agy`, `t_both_engines_default_mode_claude_failure_keeps_cli_and_installs_agy`, `t_update_both_engines_claude_failure_still_updates_agy`, `t_update_both_engines_already_newest_cli_partial_failure` |
| With a failing `agy` half, the output says Claude was updated | met | `t_both_engines_agy_failure_reports_claude_updated`, `t_update_both_engines_agy_failure_reports_claude_updated` |
| Both cases are tested with stubs | met | 4 stubbed cases in `tests/install.test.sh` and 4 stubbed cases in `tests/codeo-command-update-2.test.sh` |

Documentation pages changed under `docs/`: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: clear (targeted suites, `containers.sh --check`, `shellcheck.sh`, `dossier-check.sh`, and Bash 3.2 portability review all clean; no blocking findings); forwarded to `/codeo:close` · cost: unavailable · time: unavailable

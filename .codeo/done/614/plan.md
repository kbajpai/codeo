# Issue #614 — plan

| | |
|---|---|
| Issue | [#614](https://github.com/kbajpai/codeo/issues/614) — Make qc-verdict enforce dossier-check and optional fail-closed mode, read base config in run-suites, and harden CLI inputs |
| Branch | `feat/614-make-qc-verdict-enforce-dossier` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-harden-qc-verdict-suites-cli-614.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-harden-qc-verdict-suites-cli-614.md`.

Decisions:

- Pass PR author login into `scripts/qc-verdict.sh` via `--author <login>` or `CODEO_PR_AUTHOR` (bound in `env:` in `.github/workflows/qc-verdict.yml`, `templates/workflows/qc-verdict.yml`, and `scripts/gate.sh`; documented in `docs/configuration.md`).
- Keep `qc.requireDossier` omitted (default `false`) in `codeo`'s own `.codeo/config.json` so automated release PRs and existing doctor/config tests remain unaffected; enabled repositories opt in via `.qc.requireDossier: true` with explicit `qc.exemptActors[]` and `qc.exemptGlobs[]`.
- Make both `scripts/qc-verdict.sh` and `scripts/dossier-check.sh` (`decision_of`, `last_round_clear`) fence-aware and CRLF-safe, invoke `scripts/dossier-check.sh` on git-extracted archived dossiers (failing only on `FAIL`/usage errors so benign intake `issue.md` drift passes), run `scripts/overlap.sh --outside` for all delivered plans (`round >= 1`), and read `qc.*` config strictly from `<base_ref>:.codeo/config.json`.
- Make `scripts/run-suites.sh` extract `.codeo/config.json` from `<base_ref>` by default when `--base <ref>` is passed without `--config`, adding `--allow-head-config` for local config testing.
- Fix `scripts/board.sh` `jq` injection via piped `jq -r --arg owner "$owner"`, add shared `codeo_valid_slug` and `codeo_valid_label_type` validators in `lib/env.sh`, enforce them across `scripts/config.sh`, `scripts/board.sh`, `scripts/github.sh`, `scripts/branch-name.sh`, and `scripts/doctor.sh` (plus a `qc-config` doctor check), and switch both `qc-verdict.yml` workflows from `git -c` to `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_0`/`GIT_CONFIG_VALUE_0`.

Documentation pages changed under `docs/`: `docs/configuration.md`, `docs/troubleshooting.md`.

### Footprint

```
files:      lib/env.sh, lib/config-keys.tsv, scripts/config.sh, scripts/dossier-check.sh, scripts/overlap.sh, scripts/qc-verdict.sh, scripts/gate.sh, scripts/run-suites.sh, scripts/board.sh, scripts/github.sh, scripts/branch-name.sh, scripts/doctor.sh, .github/workflows/qc-verdict.yml, templates/workflows/qc-verdict.yml, docs/configuration.md, docs/troubleshooting.md, docs/plans/2026-12-25-harden-qc-verdict-suites-cli-614.md, changelog.d/614.md, tests/qc-verdict.test.sh, tests/dossier-check.test.sh, tests/qc-skill.test.sh, tests/gate-suites.test.sh, tests/board.test.sh, tests/github.test.sh, tests/branch-name.test.sh, tests/doctor.test.sh, tests/env.test.sh, tests/readme.test.sh, tests/rulesets.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-harden-qc-verdict-suites-cli-614.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

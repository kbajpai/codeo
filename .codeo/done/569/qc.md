# Issue #569 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/569 |
| Branch | `feat/569-readonly-claude-review-backend` |
| Updated | 2026-12-24 |

## Where this stands

Round 2 is clear on `9616dcd` (after updating agy-roles, readme, and default gate review argv); earlier Round 1 was on `dc36855`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: 8c51aa311b2bea2a2f606a3172f59770c0458a7e

Graded commit: `dc36855`.

#### Commands

- `bash tests/review-claude.test.sh`: `all cases passed`, exit 0.
- `bash tests/review-pr.test.sh`: `all cases passed`, exit 0.
- `bash tests/review.test.sh`: `all cases passed`, exit 0.
- `bash tests/review-redact.test.sh`: `all cases passed`, exit 0.
- `bash tests/review-docs.test.sh`: `all cases passed`, exit 0.
- `bash tests/agy-host-mode.test.sh`: `all cases passed`, exit 0.
- `bash tests/env-docs.test.sh`: `all cases passed`, exit 0.
- `bash tests/wiki.test.sh`: `all cases passed`, exit 0.
- `bash tests/doctor-3.test.sh`: `all cases passed`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Running `claude -p` through `review.sh` on a directory with a malicious `.claude/settings.json` hook and project skill never executes the hook, never loads the skill, and cannot write files | met | Live probe on Claude Code 2.1.339 (`default hook_fired=True` vs `--setting-sources user hook_fired=False`), hardened `--tools "Read,Glob,Grep" --disallowedTools ... --strict-mcp-config --no-session-persistence --`, and `t_readonly_argv_and_env_strip` + `t_live_canary_hook_suppression` in `tests/review-claude.test.sh` |
| `review.sh manifest` and `review.sh run` work with the `claude` backend across all 8 review points with schema-checked JSON, credential redaction, and timeout handling | met | `t_all_eight_points_and_manifest`, `t_exit_codes_redaction_and_isolation`, and `t_wiki_and_gate_integration` in `tests/review-claude.test.sh` |
| Single-engine isolation (`lib/engine.sh`) is respected: `claude` backend runs natively in `claude` mode and requires explicit cross-engine opt-in from `agy` mode | met | `codeo_claude_allowed` / `codeo_backend_allowed` and `t_exit_codes_redaction_and_isolation` |
| `shellcheck.sh`, `mac-check.sh`, and `run.sh` pass | met | `shellcheck.sh` and all targeted review/wiki/doctor suites passed; full Linux + Mac suites run in `codeo gate` |

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**


### Round 2 — 2026-12-24

Graded base: 8c51aa311b2bea2a2f606a3172f59770c0458a7e

Graded commit: `9616dcd`.

#### Commands

- `bash tests/agy-roles.test.sh`: `all cases passed`, exit 0.
- `bash tests/readme.test.sh`: `all cases passed`, exit 0.
- `GATE_ONLY=review bash tests/gate.test.sh`: `all cases passed`, exit 0.
- `bash tests/review-claude.test.sh`: `all cases passed`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on dc36855 · cost: unavailable · time: unavailable

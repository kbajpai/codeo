# Issue #576 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/576 |
| Branch | `fix/576-url-credential-redaction-can-delete` |
| Updated | 2026-12-23 |

## Where this stands

Round 1 is clear on `4c78648`. Next is `/codeo:close`.

## Questions

None.

## Notes

- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-23

Graded base: 70ff944f5344e5a7e5b267beaca835860dca473d

Graded commit: `4c78648`.

#### Commands

- `bash tools/shellcheck.sh`: exit 0.
- `bash scripts/containers.sh --check`: exit 0 (all managed files `ok`).
- `bash tests/gnu-free.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command-go-done-serve.test.sh`: `all cases passed`, exit 0.
- `bash tests/devcontainer.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| In all five files, `see https://github.com for codeo@codeo` comes through unchanged | met | `t_redact_stream_never_crosses_whitespace` in `tests/codeo-command-go-done-serve.test.sh` |
| In all five files, `https://user:token@host/path` still comes out as `https://host/path` | met | `t_redact_stream_never_crosses_whitespace` in `tests/codeo-command-go-done-serve.test.sh` |
| A test covers both cases | met | `t_redact_stream_never_crosses_whitespace` and `t_redact_line_strips_userinfo` |

#### Findings

None. All five files use POSIX `[^/[:space:]]*`, templates and manifest match, and all targeted suites pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-23 — round 1: clear on 4c78648 · cost: unavailable · time: unavailable

# Issue #569 — implement

## Changes

- `lib/engine.sh`:
  - Add `codeo_claude_single_engine_msg`, `codeo_claude_allowed`, `codeo_backend_allowed`, and `codeo_backend_single_engine_msg` for symmetric single-engine / cross-engine isolation (headless `claude` is native in `claude` mode and requires opt-in in `agy` mode).
- `lib/config-keys.tsv` and `lib/env.sh`:
  - Add `review.backend`, `review.claude.*` (`command`, `model`, `effort`, `timeout`, `repoContext`, `mapRepos`), and `review.claude.points.<point>.{model,effort}` for all 8 points (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`).
- `lib/agy-runs.sh`:
  - Add `codeo_claude_runs_file` and `codeo_claude_record` recording headless `claude -p` usage and `total_cost_usd` to `<git common dir>/codeo/claude-runs.jsonl`.
- `scripts/review.sh`:
  - Support `--backend <agy|claude>` and `.review.backend` (default `agy`) across `settings`, `status`, `manifest`, and `run` for all 8 review points.
  - Enforce read-only, hook-suppressed `claude -p` invocation (`-p --output-format json --json-schema <schema> --setting-sources user --strict-mcp-config --no-session-persistence --permission-mode plan --tools "Read,Glob,Grep" --disallowedTools "Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch,Agent,Task" -- <prompt>`), `claude_env_strip`, `claude auth status` sign-in probe, timeout handling, JSON envelope validation, exit codes `10`–`16`, and redacted exit-14 diagnostic logs (`codeo-claude-unusable.XXXXXX`).
  - Keep `agy` backend and `--boundary` behavior unchanged.
- `scripts/wiki.sh` and `scripts/gate.sh`:
  - Forward `--backend <agy|claude>` in `wiki.sh` `manifest`/`generate`, and honor `.review.backend` cleanly in `gate.sh` (`review_prepare` and `review_pr`).
- `tests/review-claude.test.sh`, `tests/review.test.sh`, `tests/review-pr.test.sh`:
  - Add full stubbed and live hook-suppression canary tests for the `claude` backend across all 8 points, credential stripping, exit codes `10`–`16`, redaction, `wiki.sh`, `gate.sh` `prReview`, and single-engine / cross-engine gating.
- `docs/review-engine.md`, `docs/configuration.md`, `changelog.d/569.md`: updated docs and changelog fragment.

## Verification

- `bash tests/review-claude.test.sh`: `all cases passed` (exit 0)
- `bash tests/review-pr.test.sh`: `all cases passed` (exit 0)
- `bash tests/review.test.sh`: `all cases passed` (exit 0)
- `bash tests/review-redact.test.sh`: `all cases passed` (exit 0)
- `bash tests/review-docs.test.sh`: `all cases passed` (exit 0)
- `bash tests/agy-host-mode.test.sh`: `all cases passed` (exit 0)
- `bash tests/env-docs.test.sh`: `all cases passed` (exit 0)
- `bash tests/wiki.test.sh`: `all cases passed` (exit 0)
- `bash tests/doctor-3.test.sh`: `all cases passed` (exit 0)
- `bash tools/shellcheck.sh`: exit 0

## Outcome

implement: complete

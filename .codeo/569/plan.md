# Issue #569 — plan

## Approach

1. **Read-only, hook-suppressed `claude -p` invocation (verified live against Claude Code 2.1.339):**
   - Pass `-p --output-format json --json-schema <schema> --setting-sources user --strict-mcp-config --no-session-persistence --permission-mode plan --tools Read,Glob,Grep --disallowedTools Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch,Agent,Task [--model <m>] [--effort <e>] -- <prompt>`.
   - Live probe verified: without `--setting-sources user`, a malicious `.claude/settings.json` `SessionStart` hook fires (`hook_fired=True`); with `--setting-sources user`, it never fires (`hook_fired=False`). Passing `--` before the prompt prevents variadic `--tools`/`--disallowedTools` from swallowing the prompt.
   - Strip host/GitHub/codeo/Antigravity/session environment variables (`claude_env_strip`: `OLDPWD`, `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN`, `CODEO_*`, `ANTIGRAVITY_*`, `CLAUDE_*` except `CLAUDE_CONFIG_DIR`/`CLAUDE_CODE_OAUTH_TOKEN`, `*TOKEN*` except `CLAUDE_CODE_OAUTH_TOKEN`), preserving container/headless Claude auth while blocking GitHub/codeo/session leakage.
2. **Backend selection and single-engine isolation (`lib/engine.sh`, `scripts/review.sh`, `scripts/wiki.sh`, `scripts/gate.sh`):**
   - Add `codeo_claude_allowed`, `codeo_claude_single_engine_msg`, `codeo_backend_allowed`, `codeo_backend_single_engine_msg` to `lib/engine.sh`.
   - Support `--backend <agy|claude>` on `review.sh` (`settings`, `status`, `manifest`, `run`) and `wiki.sh` (`manifest`, `generate`), defaulting to `.review.backend` (else `agy`) for full backwards compatibility.
   - Support `review.backend` and `review.claude.*` (mirroring `review.agy.*` including `points.<point>.{model,effort}`) in `lib/config-keys.tsv`, `lib/env.sh`, and `scripts/review.sh`.
   - Enforce read-only invocation, JSON envelope validation (`.type == "result" and (.is_error // false) == false`), exit codes `10`–`16`, redacted exit-14 diagnostic log, timeout handling (`timeout`/`gtimeout`/`codeo_run_bounded`), and usage/cost recording to `<git common dir>/codeo/claude-runs.jsonl` (`codeo_claude_record`).
   - Update `scripts/gate.sh` (`review_prepare` and `review_pr`) to honor `.review.backend` cleanly.
3. **Tests & docs:**
   - Add `tests/review-claude.test.sh` covering live/canary hook suppression, read-only flags, credential stripping, schema validation across points (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`), exit codes `10`–`16`, redaction, `wiki.sh` and `gate.sh` `prReview` integration, and single-engine / cross-engine gating.
   - Update `docs/review-engine.md`, `docs/configuration.md`, and `changelog.d/569.md`.

## Outcome

plan: approved

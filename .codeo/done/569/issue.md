# Issue #569 — issue

- URL: https://github.com/kbajpai/codeo/issues/569
- Title: Add a read-only claude -p review backend for review.sh, wiki.sh, and gate.prReview

### Description

Add a read-only headless `claude -p` backend to `scripts/review.sh` (and its callers `scripts/wiki.sh` and `scripts/gate.sh` `gate.prReview`) so engineers can run structured reviews, wiki generation, and PR reviews using `claude -p` either natively in single-engine `claude` mode or as an opt-in cross-engine second reviewer from `agy` mode.

### Motivation / Context

Spike #362 (A16, `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md`) established that `claude -p --json-schema` returns the exact `structured_output` and usage fields (`input_tokens`, `cache_creation_input_tokens`, `cache_read_input_tokens`, `output_tokens`, `total_cost_usd`, `modelUsage`) that `review.sh` needs, **but** left read-only confinement unsettled:
- By default, `claude -p --tools "" --permission-mode plan` still executed a checked-out project's `.claude/settings.json` `SessionStart` hook and loaded its project skills.
- `--setting-sources user` suppressed both project hooks and project skills in one run, while `--tools ""` had init tools `[none]`, and `--bare` was not recorded.

Settling and proving the read-only + hook-suppression boundary first makes `claude -p` safe to run against untrusted PR trees and staging directories.

### Key Requirements

1. **Prove and lock down the read-only `claude -p` invocation:**
   - Verify and enforce hook/skill suppression (`--setting-sources user` and/or `--bare`, `--tools ""` / `--disallowedTools`) so untrusted project `.claude/settings.json` hooks, skills, and file writes can never execute during a review.
   - Strip host/GitHub/codeo credentials from the child environment (matching `agy_env_strip`) and preserve scratch-directory staging, dossier input guards, and redaction.
2. **Integrate into `scripts/review.sh` (and `wiki.sh` / `gate.prReview`):**
   - Support selecting the `claude` headless backend in `scripts/review.sh` (`settings`, `status`, `manifest`, `run` for `qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`) while respecting single-engine defaults and explicit cross-engine opt-in (`lib/engine.sh`).
   - Record usage/cost cleanly and preserve `review.sh`'s structured output schemas and exit-code contract (`10`–`16`).
3. **Tests and docs:** add stubbed and canary tests verifying hook suppression, read-only enforcement, credential stripping, schema validation, and single-engine / cross-engine gating, and update `docs/review-engine.md` and `docs/configuration.md`.

### Acceptance Criteria

- [ ] Running `claude -p` through `review.sh` on a directory containing a malicious project `.claude/settings.json` hook and project skill never executes the project hook, never loads the project skill, and cannot write files.
- [ ] `review.sh manifest` and `review.sh run` work with the `claude` backend across review points and return valid schema-checked JSON with credential redaction and timeout handling.
- [ ] Single-engine isolation (`lib/engine.sh`) is respected: `claude` backend runs natively in `claude` mode and requires explicit cross-engine opt-in from `agy` mode.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Changing `agy` review backend behavior or removing `--boundary` support for `agy`.
- Running full interactive workflow skills via `claude -p`.

### Reference

- Follow-up from #558 (Out of Scope)
- Spike #362 findings: `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md` (A16, Recommendations)
- `docs/review-engine.md`, `scripts/review.sh`, `scripts/wiki.sh`, `scripts/gate.sh`, `lib/engine.sh`

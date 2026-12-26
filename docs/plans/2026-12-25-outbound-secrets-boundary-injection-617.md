# Outbound Secret Scanning, Env Allowlisting, Fail-Closed Review Boundaries, and Prompt-Injection Defenses (#617)

**Goal:** Harden the LLM data boundary across `scripts/review.sh`, `lib/agy-boundary.sh`, `scripts/wiki.sh`, `scripts/gate.sh`, `scripts/github.sh`, review/wiki prompts, and skills (`init`, `close`, `triage`, `implement`).

**Issue:** [#617](https://github.com/kbajpai/codeo/issues/617)

---

## Architecture & Decisions

1. **Pre-send sensitive-file denylist, outbound secret scanner, and `review.allowPaths`:**
   - Add optional `.codeo/config.json` key `review.allowPaths` (array of non-empty repo-relative path globs, e.g. `["tests/fixtures/*.pem", "docs/credentials-guide.md"]`) documented in `lib/config-keys.tsv`, `lib/env.sh`, and `docs/configuration.md` (and updated in `tests/agy-roles.test.sh`).
   - In `scripts/review.sh`:
     - Refuse (exit 15) explicit inputs (and `review.sh refuses <file>`) whose basename/path matches sensitive file patterns (`.env`, `.env.*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*credentials*` case-insensitively, `*.tfstate`, `*.tfstate.*`, `.netrc`, `.npmrc`) unless explicitly allowlisted by `review.allowPaths`.
     - Scan staged explicit input files and `pr` diffs (`diff.patch`) for high-confidence secret patterns before sending (exit 15): PEM private key headers (`-----BEGIN ... PRIVATE KEY-----`), GitHub tokens (`ghp_`/`gho_`/`ghu_`/`ghs_`/`ghr_`/`github_pat_`), AWS keys (`AKIA`/`ASIA` + 16 uppercase alnum), Stripe live/restricted keys (`sk_live_`/`rk_live_`), Anthropic (`sk-ant-`) and OpenAI (`sk-` / `sk-proj-`) keys, Slack tokens (`xox[baprs]-`), npm (`npm_`), PyPI (`pypi-`), Google OAuth/API tokens (`ya29.`/`AIza`), and JWTs (`eyJ...\.eyJ...\....`).
     - In `stage_pr`, refuse (exit 15) if any non-allowlisted changed file in the PR diff matches the sensitive-file denylist, and scan the staged `diff.patch` (skipping allowlisted file sections) for secret patterns before sending.
     - In `strip_dossiers` (`export_copy` for `repoContext`, `map`, and `pr`), remove non-allowlisted sensitive files from the exported repository copy and verify none remain (fail closed with exit 15).
   - In `scripts/wiki.sh`:
     - Keep `left out:` skipping for dossier files during `wiki.sh stage`, but fail closed with exit 15 if `review.sh refuses` flags a staged source or current wiki page as a sensitive file or secret-bearing file (and `wiki.sh manifest`/`generate` inherit `review.sh`'s exit 15 refusal).

2. **Expanded `redact_credentials` / `redact_text` & redaction in `agy_failure_detail` and `scripts/gate.sh`:**
   - Expand `redact_credentials` (kept byte-identical across `scripts/review.sh`, `lib/redact.sh`, `templates/containers/.devcontainer/codeo-track.sh`, and `.devcontainer/codeo-track.sh`, restamped via `scripts/containers.sh --stamp` & `--force`):
     - Portable POSIX `awk` pre-pass redacting multi-line, single-line/JSON-escaped, and truncated PEM private key blocks (`-----BEGIN ... PRIVATE KEY-----` ... `-----END ... PRIVATE KEY-----`).
     - Portable `sed -E` (GNU + BSD sed safe) rules covering JWTs (`eyJ...`), AWS keys (`AKIA`/`ASIA`), Stripe (`sk_live_`/`rk_live_`), OpenAI/Anthropic (`sk-`, `sk-ant-`), Slack (`xox[baprs]-`), npm (`npm_`), PyPI (`pypi-`), and `PRIVATE_KEY`/`PASSPHRASE`/`CREDENTIAL(S)` assignments alongside existing GitHub/Bearer/Authorization/Cookie/URL/hex rules.
   - Add `lib/redact.sh` containing `redact_credentials` and `redact_text` (verified byte-identical to `scripts/review.sh` in `tests/review-redact.test.sh`) so `scripts/gate.sh` can source `$GATE_ROOT/lib/redact.sh` safely even when `review.sh` is stubbed in tests.
   - Apply `redact_text` to `agy_failure_detail`'s default branch in `scripts/review.sh` before newline flattening and truncation.
   - Apply `redact_text` in `scripts/gate.sh` to `REVIEW_MD` (`review_findings_md`), `FAIL_TEXT` (`gate_comment_body`), and failure log excerpts (`gate_compose_comment`) while preserving structured git commit SHAs (`BASE_SHA`, `PR_HEAD`, `TRIAL_SHA`) in comment headers.

3. **Strict `env -i` allowlisting & fail-closed boundary isolation:**
   - Replace `agy_env_strip` and `claude_env_strip` denylists in `scripts/review.sh` with strict `env -i` allowlists passing only exported `PATH`, `HOME`, `LANG`, `LC_*`, `TERM`, `TMPDIR`, `USER`, `LOGNAME`, `XDG_*`, `TZ`, plus required backend auth vars (`CLAUDE_CONFIG_DIR`, `CLAUDE_CODE_OAUTH_TOKEN`, `ANTHROPIC_API_KEY` for `claude` only) and test-stub control variables (`AGY_STUB_*`, `TIMEOUT_STUB_*` for `agy`; `STUB_CLAUDE_*`, `STUB_AUTH_MODE`, `TIMEOUT_STUB_*` for `claude`). Arbitrary host secrets (`AWS_SECRET_ACCESS_KEY`, `DATABASE_URL`, `GOOGLE_APPLICATION_CREDENTIALS`, `STRIPE_API_KEY`, etc.) are always stripped.
   - Add `--require-boundary` flag to `scripts/review.sh` (valid only with `--boundary <a|b>` and `agy` backend): fails closed with exit 13 (`codeo: agy not run: boundary required — <detail>`) when boundary setup fails rather than downgrading to unconfined copy-only. Non-`--require-boundary` interactive calls retain existing fallback behavior.
   - Wire `--boundary b --require-boundary` for unattended `scripts/gate.sh` PR reviews (when `agy` backend is active), `scripts/wiki.sh generate` / `manifest` (default for `agy`, with explicit `--allow-unconfined` opt-out when running without Linux sudo boundary or exercising unconfined planting tests), and blind `agy tests` in `skills/implement/SKILL.md`.
   - Replace `chmod a+rX` in `lib/agy-boundary.sh` with owner-only permissions: `chmod 0700 -- "$scratch"` and `find "$scratch" -mindepth 1 ! -type l -exec chmod u+rX,go-rwx -- {} +` before `chown -h -- "$user"`, ensuring staged code is never group- or world-readable on shared Linux hosts.
   - Fix `remove_run_state` in `scripts/review.sh` so when no `conversation_id` matches and multiple fresh brain directories or conversation DBs exist (`${#fresh[@]} > 1`), unrelated concurrent `agy` session state is preserved rather than wiped.

4. **Authenticate `<!-- codeo-gate -->` comments & frame untrusted inputs:**
   - Add optional `gate.gatekeeper` string config key (`lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`) naming a dedicated gatekeeper GitHub login.
   - In `scripts/github.sh` (`pr gate-status`): authenticate every `<!-- codeo-gate -->` comment author (must match `gate.gatekeeper` when configured, otherwise must have `write`, `maintain`, or `admin` permission via `GET repos/$repo/collaborators/$login/permission`; fail closed on missing user or failed lookup), and cross-check against the `codeo/gate` commit status on `head.sha` (`GET repos/$repo/commits/$sha/status`) so a failure comment only yields `status: "failed"` when the commit status is `failure`/`error`.
   - In `scripts/gate.sh` (`gate_report_moved`): authenticate candidate `<!-- codeo-gate` comments by author (matching `gate.gatekeeper` or `write`/`maintain`/`admin` collaborator permission) so non-writers cannot spoof `<!-- codeo-gate:moved -->` to suppress re-validation notices.
   - Add explicit untrusted-data framing and `<untrusted-input>` / `<untrusted-github-issue>` / `<untrusted-pr-comment>` isolation instructions across all 7 `lib/review/prompt-*.txt` files, `lib/wiki/prompt.txt`, `compose_prompt` in `scripts/review.sh`, and `skills/{init,close,triage}/SKILL.md`.

---

## Tasks

1. **Redaction library & template parity (`lib/redact.sh`, `scripts/review.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh`):**
   - Implement expanded `redact_credentials` (awk multi-line/single-line/truncated PEM redactor + BSD/GNU-portable `sed -E` rules for JWT, AWS, Stripe, OpenAI/Anthropic, Slack, npm, PyPI, `PRIVATE_KEY`/`PASSPHRASE`/`CREDENTIAL`) and `redact_text`.
   - Restamp templates (`scripts/containers.sh --stamp` & `--force`).
   - Add `redact_text` to `agy_failure_detail` default branch.
   - Expand `tests/review-redact.test.sh` to cover all new formats and parity with `lib/redact.sh` and `codeo-track.sh`.

2. **Sensitive-file denylist, secret scanner, strict `env -i`, `--require-boundary`, and `remove_run_state` (`scripts/review.sh`, `scripts/wiki.sh`, `lib/agy-boundary.sh`, `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`):**
   - Implement `review.allowPaths` loading/matching, sensitive filename denylist, secret content scanner, `stage_pr` refusal/scanning, and `strip_dossiers` cleanup.
   - Implement strict `env -i` allowlists in `agy_env_strip` and `claude_env_strip`.
   - Implement `--require-boundary` fail-closed handling in `scripts/review.sh`, wire into `scripts/wiki.sh` (`generate`/`manifest` with `--allow-unconfined` opt-out), `scripts/gate.sh` (`review_pr`), and `skills/implement/SKILL.md`.
   - Replace `chmod a+rX` in `lib/agy-boundary.sh` with `0700` / `u+rX,go-rwx`.
   - Fix `remove_run_state` in `scripts/review.sh` to preserve concurrent brain dirs and conversation DBs.

3. **Gate comment redaction & authentication (`scripts/gate.sh`, `scripts/github.sh`):**
   - Source `lib/redact.sh` in `scripts/gate.sh` and redact `REVIEW_MD`, `FAIL_TEXT`, and log tails in PR comments.
   - Authenticate `<!-- codeo-gate -->` comments and cross-check `codeo/gate` commit status in `scripts/github.sh` (`pr gate-status`) and authenticate `<!-- codeo-gate` comments in `scripts/gate.sh` (`gate_report_moved`).

4. **Prompt-injection defenses (`lib/review/prompt-*.txt`, `lib/wiki/prompt.txt`, `scripts/review.sh`, `skills/{init,close,triage}/SKILL.md`):**
   - Add explicit untrusted-data isolation rules and delimiter tags across all review/wiki prompts and skills reading external GitHub issues/PR comments.

5. **Tests, changelog, and verification:**
   - Add `tests/review-security.test.sh` (sourcing `tests/git-env.sh`), update affected test suites, add `changelog.d/617.md`.
   - Run all relevant test suites, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/gnu-free.test.sh`, `bash scripts/overlap.sh --outside 617 --base origin/main`, and `bash scripts/dossier-check.sh .codeo/617`.

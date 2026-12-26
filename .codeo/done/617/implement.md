# Issue #617 — implement

| | |
|---|---|
| Issue | [#617](https://github.com/kbajpai/codeo/issues/617) — Add outbound secret scanning, env allowlisting, fail-closed review boundaries, and prompt-injection defenses |
| Branch | `feat/617-add-outbound-secret-scanning-env` |
| Updated | 2026-12-26 |

## Where this stands

Implementation complete on commit `d0af13ec` following `docs/plans/2026-12-25-outbound-secrets-boundary-injection-617.md`. All targeted test suites, `tests/review-security.test.sh`, `tests/review-redact.test.sh`, `tests/gate.test.sh`, `tests/github.test.sh`, `tests/script-progress.test.sh`, `tests/gnu-free.test.sh`, `tools/shellcheck.sh`, and `scripts/containers.sh --check` pass. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented all planned tasks in commit `d0af13ec5b06f4fec413f4cee20b0e9bd2f5f808`:

1. **Pre-send sensitive-file denylist, outbound secret scanner, and expanded redactor:**
   - Added `review.allowPaths` to `.codeo/config.json`, `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, `tests/agy-roles.test.sh`, and `tests/readme.test.sh`.
   - Updated `scripts/review.sh` (`guard_path`, `guard_secrets`, `stage_pr`, `strip_dossiers`, `refuses`) and `scripts/wiki.sh` (`stage_file`) to refuse (exit 15) sensitive filenames (`.env`, `.env.*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*credentials*`, `*.tfstate`, `*.tfstate.*`, `.netrc`, `.npmrc`) and secret-bearing staged inputs/diffs unless explicitly allowlisted via `review.allowPaths` (never exempting `.codeo/` or workflow dossiers).
   - Added `lib/redact.sh` and expanded `redact_credentials` (kept byte-identical across `lib/redact.sh`, `scripts/review.sh`, `templates/containers/.devcontainer/codeo-track.sh`, and `.devcontainer/codeo-track.sh`, restamped with `scripts/containers.sh --stamp` & `--force`) with a POSIX `awk` multi-line/single-line/truncated PEM private-key redactor plus BSD/GNU-portable `sed -E` rules for JWTs, AWS (`AKIA`/`ASIA`), Stripe (`sk_live_`/`rk_live_`), OpenAI/Anthropic (`sk-`, `sk-ant-`), Slack (`xox[baprs]-`), npm (`npm_`), PyPI (`pypi-`), and `PRIVATE_KEY`/`PASSPHRASE`/`CREDENTIAL` assignments.
   - Applied `redact_text` to `agy_failure_detail`'s default branch in `scripts/review.sh` and sourced `lib/redact.sh` in `scripts/gate.sh` to redact `REVIEW_MD`, `FAIL_TEXT`, and failure log excerpts in PR comments while preserving commit SHAs.
2. **Strict `env -i` allowlisting & fail-closed boundary isolation:**
   - Replaced `agy_env_strip` and `claude_env_strip` denylists in `scripts/review.sh` with strict `env -i` allowlists (`PATH`, `HOME`, `LANG`, `LC_*`, `TERM`, `TMPDIR`, `USER`, `LOGNAME`, `XDG_*`, `TZ`, backend auth vars for `claude` only, and test-stub control vars).
   - Added `--require-boundary` (fail-closed exit 13 when boundary setup is unavailable) to `scripts/review.sh` and wired `--boundary b --require-boundary` into `scripts/gate.sh` (`review_pr`), `scripts/wiki.sh` (`generate`/`manifest` with explicit `--allow-unconfined` opt-out), and `skills/implement/SKILL.md` (`agy tests`).
   - Replaced `chmod a+rX` in `lib/agy-boundary.sh` with owner-only `0700` on `$scratch` and `u+rX,go-rwx` on copies before `chown`.
   - Fixed `remove_run_state` in `scripts/review.sh` so multiple concurrent fresh `agy` brain directories or conversation DBs without a matching `conversation_id` are preserved rather than wiped.
3. **Authenticated `<!-- codeo-gate -->` comments & prompt-injection defenses:**
   - Added optional `gate.gatekeeper` to `lib/config-keys.tsv`, `lib/env.sh`, and `docs/configuration.md`.
   - Updated `scripts/github.sh` (`pr gate-status`) and `scripts/gate.sh` (`gate_report_moved`) to verify `<!-- codeo-gate -->` comment authors against `gate.gatekeeper` or `write`/`maintain`/`admin` collaborator permission and cross-check against `codeo/gate` commit status.
   - Added explicit untrusted-data framing and delimiter tags (`<untrusted-input>`, `<untrusted-input-notice>`, `<untrusted-github-issue>`, `<untrusted-pr-comment>`) across all 7 `lib/review/prompt-*.txt` files, `lib/wiki/prompt.txt`, `scripts/review.sh` (`compose_prompt`), and `skills/{init,close,triage}/SKILL.md`.
4. **Tests & changelog:**
   - Added `tests/review-security.test.sh` and `changelog.d/617.md`; updated `tests/review-redact.test.sh`, `tests/review.test.sh`, `tests/review-pr.test.sh`, `tests/review-claude.test.sh`, `tests/review-boundary.test.sh`, `tests/agy-boundary.test.sh`, `tests/agy-roles.test.sh`, `tests/wiki.test.sh`, `tests/wiki-fingerprint.test.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`, `tests/github.test.sh`, `tests/implement-skill.test.sh`, `tests/readme.test.sh`, and `tests/script-progress.test.sh`.

## Log

- 2026-12-26 — implemented all tasks on commit d0af13ec; targeted suites, shellcheck, gnu-free, and containers --check passed · cost: unavailable · time: unavailable

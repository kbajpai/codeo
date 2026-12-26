# Issue #617 — init

| | |
|---|---|
| Issue | [#617](https://github.com/kbajpai/codeo/issues/617) — Add outbound secret scanning, env allowlisting, fail-closed review boundaries, and prompt-injection defenses |
| Step | init |
| Branch | `feat/617-add-outbound-secret-scanning-env` |
| Owner | `kbajpai` |
| Base | `main` at `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/617-add-outbound-secret-scanning-env` off `main` at `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Harden the LLM data boundary across `scripts/review.sh`, `lib/agy-boundary.sh`, `scripts/wiki.sh`, `scripts/gate.sh`, and `scripts/github.sh`: add pre-send sensitive-file blocking and expanded secret redaction, switch review subprocesses to strict environment allowlisting, make `--boundary` fail closed when required, authenticate `<!-- codeo-gate -->` comments, and add untrusted-data framing for GitHub/wiki inputs.
- **Acceptance Criteria:**
  - [ ] `review.sh` and `wiki.sh` refuse to send `.env*` / `*.pem` / `*.key` / secret-bearing diffs (exit 15), and `agy_failure_detail` + `gate.sh` PR comments redact expanded secret formats.
  - [ ] `agy_env_strip` and `claude_env_strip` strip arbitrary host secrets (`AWS_SECRET_ACCESS_KEY`, `DATABASE_URL`, `GOOGLE_APPLICATION_CREDENTIALS`) via allowlisting.
  - [ ] `--require-boundary` fails closed when boundary setup is unavailable, and `lib/agy-boundary.sh` does not make staged files world-readable (`a+rX`).
  - [ ] `github.sh pr gate-status` ignores spoofed `<!-- codeo-gate -->` comments from non-writers.
  - [ ] Review/wiki prompts include explicit untrusted-data isolation instructions around external content.
  - [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Running a full third-party enterprise DLP appliance; regex + sensitive-filename blocking + env/OS isolation is the built-in baseline.
- **Unresolved Questions:** None.
- **Branch:** `feat/617-add-outbound-secret-scanning-env` off `origin/main` (`a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`).
- **Adopted Intake Dossier:** `.codeo/617/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/617-add-outbound-secret-scanning-env off main at a5dea4c39cd91725b4464d6e3a52323d5b56a8b2 · cost: unavailable · time: unavailable

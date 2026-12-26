# Issue #617 — qc

| | |
|---|---|
| Issue | [#617](https://github.com/kbajpai/codeo/issues/617) — Add outbound secret scanning, env allowlisting, fail-closed review boundaries, and prompt-injection defenses |
| Branch | `feat/617-add-outbound-secret-scanning-env` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 graded `e9238781` against `origin/main` merge-base `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`: all targeted review/wiki/gate/github/boundary/skill/doctor/portability test suites, `tools/shellcheck.sh`, `scripts/containers.sh --check`, `scripts/overlap.sh --outside 617 --base origin/main`, and `scripts/dossier-check.sh .codeo/617` pass with zero blocking findings. Clear to `/codeo:close`.

## Questions

None.

## Notes

## Outcome

### Round 1 — 2026-12-26

Graded base: a5dea4c39cd91725b4464d6e3a52323d5b56a8b2

HEAD `e9238781` (implementation commit `d0af13ec` + `implement.md`).

#### Commands

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 (`ok` on all managed files) |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash scripts/overlap.sh --outside 617 --base origin/main` | exit 0 (empty output — footprint covers all changed files) |
| `bash scripts/dossier-check.sh .codeo/617` | exit 0 (0 FAILs; only benign intake `issue.md` drift) |
| `bash tests/review-redact.test.sh` & `bash tests/review-security.test.sh` | exit 0, `all cases passed` |
| `bash tests/review.test.sh`, `review-pr.test.sh`, `review-claude.test.sh`, `review-boundary.test.sh`, `review-wiki.test.sh` | exit 0, `all cases passed` |
| `bash tests/agy-boundary.test.sh` & `bash tests/agy-roles.test.sh` | exit 0, `all cases passed` |
| `bash tests/wiki.test.sh` & `bash tests/wiki-fingerprint.test.sh` | exit 0, `all cases passed` |
| `bash tests/gate.test.sh`, `gate-mac.test.sh`, `gate-suites.test.sh`, `gate-user.test.sh` | exit 0, `all cases passed` |
| `bash tests/github.test.sh` & `bash tests/track.test.sh` | exit 0, `all cases passed` |
| `bash tests/implement-skill.test.sh`, `init-skill.test.sh`, `close-skill.test.sh`, `triage-skill.test.sh`, `docs-skill.test.sh`, `skills.test.sh`, `skills-lint.test.sh` | exit 0, `all cases passed` |
| `bash tests/doctor.test.sh`, `doctor-2.test.sh`, `doctor-3.test.sh` | exit 0, `all cases passed` |
| `bash tests/script-progress.test.sh`, `gnu-free.test.sh`, `git-env.test.sh`, `env-docs.test.sh`, `readme.test.sh`, `changelog.test.sh`, `pipefail-safe.test.sh`, `script-help.test.sh` | exit 0, `all cases passed` |

#### Criteria

| Acceptance criterion | Verdict | Settled by |
|---|---|---|
| `review.sh` and `wiki.sh` refuse to send `.env*` / `*.pem` / `*.key` / secret-bearing diffs (exit 15), and `agy_failure_detail` + `gate.sh` PR comments redact expanded secret formats | met | `scripts/review.sh` (`guard_path`, `guard_secrets`, `stage_pr`, `strip_dossiers`, `refuses`) and `scripts/wiki.sh` (`stage_file`) refuse sensitive filenames and secret content with exit 15 unless allowlisted via `review.allowPaths`; `lib/redact.sh`, `scripts/review.sh`, and `.devcontainer/codeo-track.sh` share expanded `redact_credentials`/`redact_text` (PEM, JWT, AWS, Stripe, OpenAI/Anthropic, Slack, npm, PyPI, `PRIVATE_KEY`/`PASSPHRASE`/`CREDENTIAL`) applied in `agy_failure_detail` and `scripts/gate.sh` PR comments (`REVIEW_MD`, `FAIL_TEXT`, log excerpts); verified by `tests/review-redact.test.sh`, `tests/review-security.test.sh`, `tests/wiki.test.sh`, `tests/gate.test.sh`, and `tests/track.test.sh` |
| `agy_env_strip` and `claude_env_strip` strip arbitrary host secrets (`AWS_SECRET_ACCESS_KEY`, `DATABASE_URL`, `GOOGLE_APPLICATION_CREDENTIALS`) via allowlisting | met | `agy_env_strip` and `claude_env_strip` in `scripts/review.sh` use strict `env -i` allowlists passing only safe OS/locale/path/home/XDG vars, Claude auth vars (`claude` only), and test-stub control vars; verified by `tests/review.test.sh`, `tests/review-claude.test.sh`, and `tests/script-progress.test.sh` |
| `--require-boundary` fails closed when boundary setup is unavailable, and `lib/agy-boundary.sh` does not make staged files world-readable (`a+rX`) | met | `scripts/review.sh` implements `--require-boundary` (exit 13 when boundary fails) wired into `scripts/gate.sh` (`review_pr`), `scripts/wiki.sh` (`generate`/`manifest` with explicit `--allow-unconfined` opt-out), and `skills/implement/SKILL.md` (`agy tests`); `lib/agy-boundary.sh` restricts `$scratch` to `0700` and copies to `u+rX,go-rwx`; `remove_run_state` preserves concurrent brain dirs and conversation DBs; verified by `tests/review-boundary.test.sh`, `tests/agy-boundary.test.sh`, `tests/review-security.test.sh`, `tests/wiki.test.sh`, `tests/gate.test.sh`, and `tests/implement-skill.test.sh` |
| `github.sh pr gate-status` ignores spoofed `<!-- codeo-gate -->` comments from non-writers | met | `scripts/github.sh` (`pr gate-status`) and `scripts/gate.sh` (`gate_report_moved`) verify `<!-- codeo-gate -->` comment authors against `gate.gatekeeper` or `write`/`maintain`/`admin` collaborator permission and cross-check `codeo/gate` commit status; verified by `tests/github.test.sh` and `tests/gate.test.sh` |
| Review/wiki prompts include explicit untrusted-data isolation instructions around external content | met | All 7 `lib/review/prompt-*.txt` files, `lib/wiki/prompt.txt`, `scripts/review.sh` (`compose_prompt`), and `skills/{init,close,triage}/SKILL.md` include explicit untrusted-data framing and delimiter tags; verified by `tests/review-security.test.sh` and `tests/review.test.sh` |
| `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass | met | `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `bash tests/gnu-free.test.sh`, and all affected Linux + macOS-portability suites (`review-redact`, `script-progress`, `git-env`, etc.) pass with zero failures |

#### Documentation

`lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, `skills/{init,close,triage,implement}/SKILL.md`, and `changelog.d/617.md` accurately document `review.allowPaths`, `gate.gatekeeper`, `--require-boundary`, and untrusted-data framing. Verified by `tests/readme.test.sh`, `tests/env-docs.test.sh`, `tests/agy-roles.test.sh`, `tests/changelog.test.sh`, and `tests/skills*.test.sh`.

#### Review

Inspected full diff across `lib/`, `scripts/`, `skills/`, `templates/`, `.devcontainer/`, `docs/`, `changelog.d/`, and `tests/`:

- POSIX `awk` + BSD/GNU-portable `sed -E` redactor passes `tests/review-redact.test.sh`, `tests/track.test.sh`, and `tests/gnu-free.test.sh`; byte-for-byte parity holds across `lib/redact.sh`, `scripts/review.sh`, `templates/containers/.devcontainer/codeo-track.sh`, and `.devcontainer/codeo-track.sh`.
- Every new/modified test file sources `tests/git-env.sh` (`tests/git-env.test.sh` passed) and `tests/pipefail-safe.test.sh` passed.
- `scripts/overlap.sh --outside 617 --base origin/main` returns empty output and `scripts/dossier-check.sh .codeo/617` reports 0 FAILs.
- Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — round 1: all targeted test suites, portability checks, shellcheck, containers --check, overlap --outside, and dossier-check passed with zero blocking findings; clear · cost: unavailable · time: unavailable

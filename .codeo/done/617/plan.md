# Issue #617 — plan

| | |
|---|---|
| Issue | [#617](https://github.com/kbajpai/codeo/issues/617) — Add outbound secret scanning, env allowlisting, fail-closed review boundaries, and prompt-injection defenses |
| Branch | `feat/617-add-outbound-secret-scanning-env` |
| Updated | 2026-12-26 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-outbound-secrets-boundary-injection-617.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-outbound-secrets-boundary-injection-617.md`.

Decisions:

- Add `review.allowPaths` (array of repo-relative path globs) and `gate.gatekeeper` (optional dedicated gatekeeper GitHub login) to `.codeo/config.json`, `lib/config-keys.tsv`, `lib/env.sh`, and `docs/configuration.md` (keeping `review.sh settings` and `gate.sh settings` output lines unchanged for compatibility).
- Add `lib/redact.sh` (kept byte-identical to `scripts/review.sh`, `templates/containers/.devcontainer/codeo-track.sh`, and `.devcontainer/codeo-track.sh`) with a POSIX `awk` PEM private-key redactor plus BSD/GNU-portable `sed -E` rules for JWTs, AWS (`AKIA`/`ASIA`), Stripe (`sk_live_`/`rk_live_`), OpenAI/Anthropic (`sk-`, `sk-ant-`), Slack (`xox[baprs]-`), npm (`npm_`), PyPI (`pypi-`), and `PRIVATE_KEY`/`PASSPHRASE`/`CREDENTIAL` assignments; apply `redact_text` in `agy_failure_detail` and `scripts/gate.sh` PR comments (`REVIEW_MD`, `FAIL_TEXT`, and log tails without clobbering commit SHAs).
- Enforce sensitive-file denylist (`.env`, `.env.*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*credentials*`, `*.tfstate`, `*.tfstate.*`, `.netrc`, `.npmrc`) and outbound secret scanning (exit 15) in `scripts/review.sh` (explicit inputs, `stage_pr`, and `strip_dossiers`) and `scripts/wiki.sh` (`stage`, `manifest`, `generate`).
- Replace `agy_env_strip` and `claude_env_strip` denylists with strict `env -i` allowlists (`PATH`, `HOME`, `LANG`, `LC_*`, `TERM`, `TMPDIR`, `USER`, `LOGNAME`, `XDG_*`, `TZ`, backend auth vars for `claude` only, and test-stub control vars).
- Add `--require-boundary` (fail-closed exit 13) to `scripts/review.sh`, wired into `scripts/gate.sh` (`review_pr`), `scripts/wiki.sh` (`generate`/`manifest` with explicit `--allow-unconfined` opt-out), and `skills/implement/SKILL.md` (`agy tests`).
- Replace `chmod a+rX` in `lib/agy-boundary.sh` with owner-only `0700` / `u+rX,go-rwx`, and fix `remove_run_state` in `scripts/review.sh` so multiple concurrent fresh brain directories or conversation DBs without a matching `conversation_id` are never wiped.
- Authenticate `<!-- codeo-gate -->` comments by writer/gatekeeper permission and cross-check against `codeo/gate` commit status in `scripts/github.sh` (`pr gate-status`) and `scripts/gate.sh` (`gate_report_moved`).
- Add explicit untrusted-data framing and delimiter tags to all `lib/review/prompt-*.txt`, `lib/wiki/prompt.txt`, `scripts/review.sh` (`compose_prompt`), and `skills/{init,close,triage}/SKILL.md`.

Documentation pages changed under `docs/`: `docs/configuration.md`.

### Footprint

```
files:      lib/redact.sh, lib/agy-boundary.sh, lib/config-keys.tsv, lib/env.sh, lib/review/prompt-issue.txt, lib/review/prompt-map.txt, lib/review/prompt-plan.txt, lib/review/prompt-pr.txt, lib/review/prompt-qc.txt, lib/review/prompt-tests.txt, lib/review/prompt-triage.txt, lib/wiki/prompt.txt, scripts/review.sh, scripts/wiki.sh, scripts/gate.sh, scripts/github.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, .devcontainer/codeo-track.sh, skills/init/SKILL.md, skills/close/SKILL.md, skills/triage/SKILL.md, skills/implement/SKILL.md, docs/configuration.md, docs/plans/2026-12-25-outbound-secrets-boundary-injection-617.md, changelog.d/617.md, tests/review-redact.test.sh, tests/review-security.test.sh, tests/review.test.sh, tests/review-pr.test.sh, tests/review-claude.test.sh, tests/review-boundary.test.sh, tests/agy-boundary.test.sh, tests/agy-cue.test.sh, tests/agy-roles.test.sh, tests/wiki.test.sh, tests/wiki-fingerprint.test.sh, tests/gate.test.sh, tests/fixtures/gate-lib.sh, tests/github.test.sh, tests/implement-skill.test.sh, tests/readme.test.sh, tests/script-progress.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/2026-12-25-outbound-secrets-boundary-injection-617.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable

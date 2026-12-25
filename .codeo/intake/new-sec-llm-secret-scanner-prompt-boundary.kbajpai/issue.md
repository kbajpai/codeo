# Issue — issue

## Status

Drafted for Review Gate (Phase 4 — LLM Data Boundary & Supply Chain, plan item `S9`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Add outbound secret scanning, env allowlisting, fail-closed review boundaries, and prompt-injection defenses
- **Issue Type:** none (user-owned repository)
- **Labels:** `enhancement`
- **Priority:** `priority: high` — Prevents unredacted secrets from leaking to external LLMs or GitHub PR comments, authenticates codeo-gate comments, and defends against prompt injection from untrusted GitHub inputs.

## Draft Body

### Description

Harden the LLM data boundary across `scripts/review.sh`, `lib/agy-boundary.sh`, `scripts/wiki.sh`, `scripts/gate.sh`, and `scripts/github.sh`: add pre-send sensitive-file blocking and expanded secret redaction, switch review subprocesses to strict environment allowlisting, make `--boundary` fail closed when required, authenticate `<!-- codeo-gate -->` comments, and add untrusted-data framing for GitHub/wiki inputs.

### Motivation / Context

When multiple developers use `codeo` on proprietary external projects:
- `review.sh` and `wiki.sh` have **zero secret redaction or sensitive-file filtering** on outbound diffs and `git archive HEAD` exports (`.env*`, `*.pem`, `*.key`, `*credentials*`, `*.tfstate`, `.npmrc` are sent raw).
- `agy_env_strip` and `claude_env_strip` use a narrow denylist, leaving `AWS_SECRET_ACCESS_KEY`, `DATABASE_URL`, `GOOGLE_APPLICATION_CREDENTIALS`, `STRIPE_API_KEY`, etc. exported to review subprocesses.
- Headless `claude -p` has unrestricted `Read,Glob,Grep` as the invoking user, `agy` runs without `--boundary` in `gate.sh` (`review_pr`) and `wiki.sh`, and `--boundary` silently fails open to copy-only. A prompt injection in a PR diff under `codeo gate` can instruct the reviewer to read host credentials and emit them in `findings[].detail`, which `gate.sh` posts unredacted to a GitHub PR comment.
- `agy_failure_detail` prints up to 300 unredacted chars on exit 13; `lib/agy-boundary.sh` uses `chmod a+rX` making staged code world-readable on shared Linux hosts.
- `github.sh pr gate-status` trusts any PR comment containing `<!-- codeo-gate -->` regardless of author, letting any commenter trigger `/codeo:close` send-backs and inject instructions into `/codeo:implement`.

### Key Requirements

1. **Pre-send sensitive-file denylist & expanded secret scanner/redactor:**
   - Refuse (exit 15) staging sensitive files (`.env`, `.env.*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*credentials*`, `*.tfstate`, `.netrc`, `.npmrc`) in `review.sh` and `wiki.sh` unless explicitly allowlisted, and scan staged diffs/files for secret patterns before sending.
   - Expand `redact_credentials` / `redact_text` to cover multi-line PEM private keys, JWTs, AWS keys (`AKIA`/`ASIA`), Stripe (`sk_live_`/`rk_live_`), OpenAI/Anthropic (`sk-`, `sk-ant-`), Slack (`xox[baprs]-`), npm (`npm_`), PyPI (`pypi-`), and `PRIVATE_KEY`/`PASSPHRASE`/`CREDENTIAL` assignments.
   - Apply `redact_text` to `agy_failure_detail`'s default branch and to all `gate.sh` PR comments (`REVIEW_MD` and failure excerpts).
2. **Strict environment allowlisting & fail-closed boundary isolation:**
   - Replace `agy_env_strip` and `claude_env_strip` denylists with strict `env -i` allowlists (`PATH`, `HOME`, `LANG`, `TERM`, `TMPDIR`, and required backend auth vars only).
   - Add `--require-boundary` (fail-closed) and use it for unattended `gate.sh` PR reviews, `wiki.sh generate`, and blind `agy tests` (refusing to silently downgrade to unconfined copy-only).
   - Replace `chmod a+rX` in `lib/agy-boundary.sh` with owner/ACL-scoped permissions so staged code is never world-readable on shared Linux hosts; avoid wiping unrelated concurrent `agy` brain/conversation DBs in `remove_run_state`.
3. **Authenticate `<!-- codeo-gate -->` comments & frame untrusted inputs:**
   - In `scripts/github.sh` (`pr gate-status`) and `scripts/gate.sh` (`gate_report_moved`), verify the comment author has `write`/`maintain`/`admin` permission (or matches the configured gatekeeper) and cross-check against the `codeo/gate` commit status.
   - Add explicit untrusted-data framing and delimiter tags around external GitHub issues, PR comments, diffs, and existing wiki pages in `lib/review/prompt-*.txt`, `lib/wiki/prompt.txt`, and skills (`init`, `close`, `triage`).

### Acceptance Criteria

- [ ] `review.sh` and `wiki.sh` refuse to send `.env*` / `*.pem` / `*.key` / secret-bearing diffs (exit 15), and `agy_failure_detail` + `gate.sh` PR comments redact expanded secret formats.
- [ ] `agy_env_strip` and `claude_env_strip` strip arbitrary host secrets (`AWS_SECRET_ACCESS_KEY`, `DATABASE_URL`, `GOOGLE_APPLICATION_CREDENTIALS`) via allowlisting.
- [ ] `--require-boundary` fails closed when boundary setup is unavailable, and `lib/agy-boundary.sh` does not make staged files world-readable (`a+rX`).
- [ ] `github.sh pr gate-status` ignores spoofed `<!-- codeo-gate -->` comments from non-writers.
- [ ] Review/wiki prompts include explicit untrusted-data isolation instructions around external content.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Running a full third-party enterprise DLP appliance; regex + sensitive-filename blocking + env/OS isolation is the built-in baseline.

### Open Questions

For `/codeo:plan`:
- Should headless `claude -p` in unattended `gate.sh` also run inside a lightweight read-only container or OS boundary so `Read`/`Glob`/`Grep` cannot escape `$scratch`?
- How should projects allowlist benign test fixture filenames that match `*credentials*` or `*.pem` (e.g., a `.codeo/config.json` `review.allowPaths` or inline marker)?

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `scripts/review.sh`, `lib/agy-boundary.sh`, `scripts/wiki.sh`, `scripts/gate.sh`, `scripts/github.sh`
- `lib/review/prompt-*.txt`, `lib/wiki/prompt.txt`, `skills/{init,close,triage}/SKILL.md`
- Coordinate with: `#607` (`/codeo:docs` / `wiki.sh`)

# Issue #618 — init

| | |
|---|---|
| Issue | [#618](https://github.com/kbajpai/codeo/issues/618) — SHA-pin GitHub Actions, enforce plugin.sha, pin superpowers, and fail closed on release checksums |
| Step | init |
| Branch | `feat/618-sha-pin-github-actions-enforce` |
| Owner | `kbajpai` |
| Base | `main` at `64b870a537097ce99fa2894b10c565babdaa8282` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/618-sha-pin-github-actions-enforce` off `main` at `64b870a537097ce99fa2894b10c565babdaa8282`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Close remaining software supply-chain pinning gaps by pinning all GitHub Actions to 40-character commit SHAs, enforcing `plugin.sha` and strict semver tags in `qc-verdict.yml` and `plugins.sh`, pinning third-party `obra/superpowers` by tag and commit SHA, verifying `agy` post-install binary checksums in `Dockerfile`, and failing closed when `SHA256SUMS` is missing on release installs.
- **Acceptance Criteria:**
  - [ ] All shipped and repo workflows pin `actions/checkout` by 40-char commit SHA.
  - [ ] `templates/workflows/qc-verdict.yml` and `plugins.sh` verify `plugin.sha` against `origin/<base>` (including after Claude plugin install) and reject non-semver refs.
  - [ ] `obra/superpowers` is pinned to a verified tag + commit SHA in `install.sh` and `plugins.sh`.
  - [ ] `install.sh` and `codeo update` fail closed on missing `SHA256SUMS` or unlisted `install.sh` in release mode, and `Dockerfile` verifies `agy` post-install.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Pinning every Ubuntu APT leaf package version or disabling runtime `claude`/`agy` auto-updates unless opted in (optional follow-up).
- **Unresolved Questions:** None.
- **Branch:** `feat/618-sha-pin-github-actions-enforce` off `origin/main` (`64b870a537097ce99fa2894b10c565babdaa8282`).
- **Adopted Intake Dossier:** `.codeo/618/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/618-sha-pin-github-actions-enforce off main at 64b870a537097ce99fa2894b10c565babdaa8282 · cost: unavailable · time: unavailable

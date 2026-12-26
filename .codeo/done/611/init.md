# Issue #611 — init

| | |
|---|---|
| Issue | [#611](https://github.com/kbajpai/codeo/issues/611) — Harden multi-user host isolation: hash owner_slug, credential-safe --override, GCP guard, worktrees, and pool SSH hygiene |
| Step | init |
| Branch | `feat/611-harden-multi-user-host-isolation` |
| Owner | `kbajpai` |
| Base | `main` at `64b870a537097ce99fa2894b10c565babdaa8282` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/611-harden-multi-user-host-isolation` off `main` at `64b870a537097ce99fa2894b10c565babdaa8282`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Harden multi-user isolation across containers, worktrees, sandboxes, GCP credential guards, and pool/serve SSH connections so multiple developers cannot collide on ownership slugs, take over another user's credentials via `--override`, bypass GCP project guards, or leak SSH agents/keys on shared or pool hosts.
- **Acceptance Criteria:**
  - [ ] Two distinct GitHub logins sharing a 24-char prefix produce distinct `owner_slug` values, and credential volumes verify `codeo.owner` labels before mounting.
  - [ ] `--override` never mounts another user's `gh`/`git`/`.gemini` credential volumes into a rebuilt container or allows `shell --override` into another user's credentialed container.
  - [ ] `codeo-worktree.sh` creates `0700` owner-scoped worktrees with sanitized git execution, and `.sbx/codeo-sandbox.sh` enforces owner namespacing.
  - [ ] GCP guard tests cover last-wins `envFile`, nested symlink `envFile`, custom service-account JSON mounts, read-only GCP mounts, and unset `origin/HEAD` without trusting working-tree `baseBranch`.
  - [ ] Pool/serve SSH calls pass `ForwardAgent=no` and `ClearAllForwardings=yes`, `serve.*`/`pool.*` files are mode `0600`, and `codeo serve uninstall` cleans secondary project serve volumes and deauthorizes pool workers.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Replacing Docker daemon trust on shared multi-user Linux machines (documented as single-tenant boundary; multi-user shared hosts require per-user rootless Docker or VMs). - Rewriting GCP auth to Workload Identity Federation (documented in S12).
- **Unresolved Questions:** None.
- **Branch:** `feat/611-harden-multi-user-host-isolation` off `origin/main` (`64b870a537097ce99fa2894b10c565babdaa8282`).
- **Adopted Intake Dossier:** `.codeo/611/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/611-harden-multi-user-host-isolation off main at 64b870a537097ce99fa2894b10c565babdaa8282 · cost: unavailable · time: unavailable

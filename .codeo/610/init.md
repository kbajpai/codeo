# Issue #610 — init

| | |
|---|---|
| Issue | [#610](https://github.com/kbajpai/codeo/issues/610) — Harden container runtime: gate composeFile, isolate home/issue volumes, drop NOPASSWD sudo, and build from base branch |
| Step | init |
| Branch | `feat/610-harden-container-runtime-gate-composefile` |
| Owner | `kbajpai` |
| Base | `main` at `d4fb99ad04960d7a70bee93492c9a84ded3b9f22` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/610-harden-container-runtime-gate-composefile` off `main` at `d4fb99ad04960d7a70bee93492c9a84ded3b9f22`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Close container-to-home and container-to-host privilege escalation paths so untrusted issue branches, third-party dependencies, and AI agents inside issue containers cannot pivot into the privileged home container or host OS.
- **Acceptance Criteria:**
  - [ ] `container.composeFile` is refused unless opted in via `privileged.json` / `--allow-privileged`, runs with an isolated empty `--project-directory`, and rejects unapproved host bind mounts or `privileged: true`.
  - [ ] Home and issue containers no longer share read-write `git` or `.gemini` volumes.
  - [ ] `.devcontainer/Dockerfile` no longer grants `NOPASSWD:ALL`, and `proof_fetch` does not pass host `GH_TOKEN` into a running issue container.
  - [ ] Starting an issue container or sandbox on an unmerged branch that modifies `.devcontainer/*` or `.sbx/claude-image` uses `origin/<base>` by default unless explicitly approved.
  - [ ] Non-loopback `container.ports` specs require `privileged.json` opt-in, and `codeo-serve.sh` refuses `start-worktree` unless explicitly enabled in `serve.conf`.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Host-side GitHub credential proxy replacing `codeo-gh-<slug>` entirely (may be tracked as a follow-up if needed after scoping tokens in Phase 5). - Multi-user `owner_slug`, `--override`, GCP guard, and SSH hygiene (tracked in S3).
- **Unresolved Questions:** None.
- **Branch:** `feat/610-harden-container-runtime-gate-composefile` off `origin/main` (`d4fb99ad04960d7a70bee93492c9a84ded3b9f22`).
- **Adopted Intake Dossier:** `.codeo/610/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/610-harden-container-runtime-gate-composefile off main at d4fb99ad04960d7a70bee93492c9a84ded3b9f22 · cost: unavailable · time: unavailable

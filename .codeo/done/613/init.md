# Issue #613 — init

| | |
|---|---|
| Issue | [#613](https://github.com/kbajpai/codeo/issues/613) — Harden intake.sh leases, live.sh ref binding, claim.sh, and fence-aware dossier parsers |
| Step | init |
| Branch | `fix/613-harden-intake-sh-leases-live` |
| Owner | `kbajpai` |
| Base | `main` at `96940372533d57bf35ac916c3da266003f148415` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/613-harden-intake-sh-leases-live` off `main` at `96940372533d57bf35ac916c3da266003f148415`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Fix authorization, path-integrity, concurrency, and Markdown-parsing flaws across `scripts/intake.sh`, `scripts/live.sh`, `scripts/claim.sh`, `scripts/lock.sh`, `scripts/overlap.sh`, and `lib/identity.sh` so multiple concurrent developers cannot jump shared-environment queues, clobber `codeo/intake` state, spoof live signals or overrides, or poison dossier parsers.
- **Acceptance Criteria:**
  - [ ] `intake.sh lease take/steal/release` rejects an issue number the caller does not own, and `intake.sh commit`/`--drop` rejects `leases`, `..`, and nested paths.
  - [ ] `intake.sh` passes concurrency/retry tests without wedging local `refs/heads/codeo/intake`, and `lease steal` re-verifies ownership after hooks.
  - [ ] `live.sh list` ignores signals whose payload does not match their ref path or whose timestamp is >60s in the future.
  - [ ] `claim.sh --release` verifies claimant ownership and `--resume` updates `Claimant:` on handoff.
  - [ ] Quoted examples inside fenced code blocks in `init.md`, `close.md`, or `qc.md` cannot hijack owner, park/resume, override, or graded-base detection.
  - [ ] `overlap.sh` detects concurrent edits to `.codeo/config.json` and `.codeo/overlays/*.md`.
  - [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Role-based lease restrictions (`team.guards.envLeases`) and GitHub audit comments on `--override`/`steal` (tracked in S11).
- **Unresolved Questions:** None.
- **Branch:** `fix/613-harden-intake-sh-leases-live` off `origin/main` (`96940372533d57bf35ac916c3da266003f148415`).
- **Adopted Intake Dossier:** `.codeo/613/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/613-harden-intake-sh-leases-live off main at 96940372533d57bf35ac916c3da266003f148415 · cost: unavailable · time: unavailable

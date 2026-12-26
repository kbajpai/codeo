# Issue #609 — init

| | |
|---|---|
| Issue | [#609](https://github.com/kbajpai/codeo/issues/609) — Bundle host CLI scripts in verified releases and read executable config/overlays from base branch |
| Step | init |
| Branch | `feat/609-bundle-host-cli-scripts-verified` |
| Owner | `kbajpai` |
| Base | `main` at `bae65c68723d948a045c82e6298645741e34fe9a` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/609-bundle-host-cli-scripts-verified` off `main` at `bae65c68723d948a045c82e6298645741e34fe9a`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Eliminate host-side execution of unverified scripts and executable config/overlays sourced from arbitrary repositories or unmerged working trees. Bundle all host CLI helper scripts inside `codeo`'s checksum-verified release artifacts (`SHA256SUMS`), require explicit project registration before CWD host actions run, read executable `.codeo/overlays/*.md` and config hooks from committed `origin/<baseBranch>`, and make `/codeo:doctor` read-only by default.
- **Acceptance Criteria:**
  - [ ] `SHA256SUMS`, `install.sh`, and `codeo update` include and verify `.devcontainer/codeo-worktree.sh`, and neither `codeo` nor `codeo-serve.sh` downloads or executes host scripts from external project repositories.
  - [ ] Running `codeo` commands in an unregistered repository or on an unmerged PR branch that edits `.codeo/config.json` does not download or execute unverified host scripts.
  - [ ] `scripts/overlay.sh` reads `.codeo/overlays/<skill>.md` from `origin/<baseBranch>` rather than an unmerged working tree, with automated test coverage.
  - [ ] `/codeo:doctor` does not execute modified working-tree `suites[].preflight` or repo-relative `review.*.command` paths, and rejects `/` in `review.*.command`.
  - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Signing `SHA256SUMS` with external key infrastructure (cosign/minisign) and pinning third-party GitHub Actions or `superpowers` (tracked in S10). - Container runtime/volume/Compose hardening (tracked in S2).
- **Unresolved Questions:** None.
- **Branch:** `feat/609-bundle-host-cli-scripts-verified` off `origin/main` (`bae65c68723d948a045c82e6298645741e34fe9a`).
- **Adopted Intake Dossier:** `.codeo/609/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch feat/609-bundle-host-cli-scripts-verified off main at bae65c68723d948a045c82e6298645741e34fe9a · cost: unavailable · time: unavailable

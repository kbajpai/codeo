# Issue #456 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/456 |
| Branch | `feat/456-support-authenticated-github-fetches-clones` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Branch `feat/456-support-authenticated-github-fetches-clones` cut off `main` at `f9532ee2e10b34de6b7c319687da61f07f1d9b47`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-16 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/456 — Support authenticated GitHub fetches and clones for private repositories |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/456-support-authenticated-github-fetches-clones` off `main` at `f9532ee` |
| Board | Ready → In progress |

**Problem.** `codeo` assumes public access: `install.sh`, `codeo update`, `ensure_home`, `codeo issue <N>`, `codeo go <N>` and container clones fetch from `raw.githubusercontent.com` and `https://github.com/<owner>/<repo>.git` without credentials, so a private `kbajpai/codeo` (or a private adopting project) breaks them, as `docs/setting-up.md` warns. The issue adds authenticated paths using `gh` / `GH_TOKEN` / `GITHUB_TOKEN` for release and `SHA256SUMS` downloads, container image builds and in-container clones, and private Claude plugin marketplace installs (git credential helper set up before `claude plugin marketplace add`). Public unauthenticated fallback stays, `SHA256SUMS` verification is never skipped, and tokens never reach logs, `ps` arguments, image layers, build args or container labels. Docs and rendered templates are updated.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `install.sh` (default, `--cli-only`, `--plugin-only`) succeeds against a private repository (tested with stubbed authenticated endpoints / `gh`) and verifies `SHA256SUMS` without leaking tokens in output or error messages.
- [ ] `codeo update` and `ensure_home` fetch helpers, `codeo`, `codeo.1`, and `SHA256SUMS` from a private repository when authenticated, while preserving public unauthenticated fallback.
- [ ] Container builds and in-container clones (`codeo home`, `codeo issue`) succeed for a private repository without writing credentials into image layers, build args, or container labels.
- [ ] `.devcontainer/scripts/plugins.sh` and `install.sh` configure git auth cleanly before installing from a private marketplace repository.
- [ ] `docs/setting-up.md`, `docs/installing.md`, `docs/updating.md`, and `.devcontainer/README.md` reflect private-repo support.
- [ ] `bash tests/run.sh`, `tools/shellcheck.sh`, and `bash scripts/containers.sh --check` pass.

**Out of scope.** Flipping `kbajpai/codeo` to private itself (engineer action once this and the local CI/gatekeeper are ready); non-GitHub Git hosts (GitLab, Bitbucket, self-hosted Gitea); the local merge-queue orchestrator (#457).

**Open at intake.** None stated in the issue. It lists #455 (`review.sh run pr`) and #457 (`codeo gate`) as siblings in the same track.

**Footprint note (for `/codeo:plan`).** #457 (in flight, at init, branch `feat/457-add-codeo-gate-local-serialized`) has no footprint yet; its issue names `scripts/doctor.sh` and `templates/containers/.devcontainer/codeo`-adjacent config, and #456 also changes `scripts/doctor.sh` (`plugin-pin` remedy). `/codeo:plan` raises it through `overlap.sh`.

## Log

- 2026-12-16 — initialized: branch feat/456-support-authenticated-github-fetches-clones off main at f9532ee · cost: codeo 1.2.0 · 0m · sonnet-5-5 23k in + 210k cached / 992 out  · time: model 0m06s · tools 0m00s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m13s · on linux-x86_64

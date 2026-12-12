# Issue #344 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/344 |
| Branch | `feat/344-pin-verify-what-dev-container` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Branch `feat/344-pin-verify-what-dev-container` cut off `main` at `b575258f2d26c7b917a772490edf713eea5436e9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-11 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/344 — Pin and verify what the dev container image downloads |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/344-pin-verify-what-dev-container` off `main` at `b575258` |
| Board | Ready → In progress |

**Problem.** The image build trusts several downloads without checking them: the base tag `ubuntu:26.04`, the `gh` apt key, and the Claude and Antigravity installer scripts (`docs/installing.md`, "What is downloaded and not verified", lists each). A rebuild takes whatever those sources serve that day, a supply-chain gap. The fix pins the base image by digest, checks the `gh` key against a recorded fingerprint, pins both installers by version and checksum, and adds a refresh step run at every release.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `.devcontainer/Dockerfile` has no mutable base tag and no unchecked key or installer.
- [ ] A build fails when a digest, fingerprint or checksum does not match.
- [ ] `docs/release-checklist.md` has the refresh step, and `docs/installing.md` lists only what is still unverified.

**Out of scope.** `codeo update`'s `SHA256SUMS` check, and the sandbox image, which is already pinned.

**Open at intake.** None. Reference: `.codeo/done/290/implement.md` (the C9 follow-up promised in its plan), `docs/installing.md`.

## Log

- 2026-12-11 — initialized: branch feat/344-pin-verify-what-dev-container off main at b575258f2d26c7b917a772490edf713eea5436e9 · cost: codeo 1.1.1 · 0m · sonnet-5-5 20k in + 374k cached / 2k out · time:  · time: model 0m09s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m20s · on linux-x86_64

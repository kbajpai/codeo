# Issue #392 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `feat/392-pin-verify-toolchain-downloads-c` cut off `main` at `545109a2f5f17a669183470104032e1a54bbec7a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 — Pin and verify the toolchain downloads in the C#/Angular example's Dockerfile |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` off `main` at `545109a` |
| Board | Ready → In progress |

**Problem.** `examples/csharp-angular/.devcontainer/Dockerfile` fetches `dotnet-install.sh`, NodeSource, Docker's apt key, `kubectl` and Playwright's Chrome without pinning or verifying them, while the core Dockerfile has pinned and verified its downloads since #344. #344 left the example's own downloads for later, so until they are pinned the example teaches an unverified pattern and `pins.sh check` cannot vouch for it. Each of the five is to be pinned and verified the way the core Dockerfile does it; one that cannot be verified is listed in `docs/installing.md` as unverifiable, with the reason.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each of the five downloads is pinned and checked, or listed in `docs/installing.md` as unverifiable with the reason.
- [ ] `pins.sh check` covers the example Dockerfile and passes.
- [ ] The `pins`, `containers`, `example` and `devcontainer` tests pass.

**Out of scope.** The core `pins.sh` and Dockerfile gaps (filed separately).

**Open at intake.** The issue leaves nothing open. Its reference is the "promised for `/codeo:issue`" note in `.codeo/done/344/implement.md` on `origin/main`; it was surfaced by `/codeo:triage` on 2026-12-13.

## Log

- 2026-12-19 — initialized: branch feat/392-pin-verify-toolchain-downloads-c off main at 545109a2f5f17a669183470104032e1a54bbec7a · cost: codeo 1.4.0 · 0m · sonnet-5-5 22k in + 929k cached / 2k out · time: model 0m14s · tools 0m00s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m23s · on linux-x86_64

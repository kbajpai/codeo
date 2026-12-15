# Issue #391 — init

| | |
|---|---|
| Issue | [#391](https://github.com/kbajpai/codeo/issues/391) |
| Branch | `feat/391-close-pin-check-image-verification` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Initialized. Branch `feat/391-close-pin-check-image-verification` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c`. Nothing is open. Next is `/codeo:plan`, in the issue's container; read this file first rather than re-fetching the issue.

## Questions

None.

## Notes

- 2026-12-14 — approved by the engineer at the init gate ("Approved").

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/391 — Close the pin-check and image-verification gaps left by #344 |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/391-close-pin-check-image-verification` off `main` at `421fced6884f05610757a413ff5620ee15bf8a5c` |
| Board | Ready → In progress |

**Problem.** `tools/pins.sh check` and the Dockerfiles can pass or install a download that was never verified. #344 set out to make every image download pinned and verified; its QC and implement dossiers (`.codeo/done/344/`) list gaps that let an unverified download through, one rated Important by the reviewer (N1: the `claude install` path is not verified against `CLAUDE_SHA256_*`).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each `pins.sh check` shape above has a fixture that fails the check.
- [ ] A test fails when the checksum is dropped from the `claude install` path.
- [ ] N3–N6 are each covered by a test or a doc line.
- [ ] `bash tests/run.sh` passes.

**Out of scope.** The example's own toolchain downloads (filed separately); the `home-guard.test.sh` flake (#363).

**Open at intake.** None recorded in the issue. The shapes `pins.sh check` must refuse are listed under Key Requirements: a remote `ADD https://…`; a path-qualified `/usr/bin/curl` or `wget`; a `RUN` with several downloads and one `sha*sum -c`; a second `FROM` with no digest; a `sha256sum -c` that only appears somewhere in the instruction (M1/N2); `| tee f | bash` or `| env bash`.

## Log

- 2026-12-14 — initialized: branch feat/391-close-pin-check-image-verification off main at 421fced6884f05610757a413ff5620ee15bf8a5c · cost: codeo 1.1.1 · 1m · sonnet-5-5 27k in + 1.6M cached / 4k out · time: model 0m31s · tools 0m05s · network 0m00s · engineer 0m17s · idle 0m00s · wall 0m53s · on linux-x86_64

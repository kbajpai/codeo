# Issue #392 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` |
| Updated | 2026-12-19 |

## Where this stands

Tasks 1-10 of the plan are built, reviewed and committed. Task 11 (host Docker builds) was run by the engineer and is recorded in the outcome. Nothing is open.

## Questions

None.

## Outcome

**Built** (plan `docs/plans/2026-12-19-pin-example-toolchain-downloads-392.md`, tasks 1-10):
- The example Dockerfile pins and checks all five downloads: the .NET SDK tarball (SHA512 per arch, no `dotnet-install.sh`), NodeSource's apt key (fingerprint), Docker's apt key (fingerprint), kubectl (version and SHA256 per arch) and the Playwright package version. Chromium's archive and what `npx` fetches are unchecked and listed as such.
- `tools/pins.sh check` now judges the toolchain section of all three Dockerfiles, requires the example's nine pins and refuses an unpinned `npx`. `refresh` moves the example's pins and guards the Docker, NodeSource and gh keys with `--accept-key`.
- Tests added in `tests/example.test.sh` and `tests/pins.test.sh`.

**Documentation changed:** `docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md`; changelog fragment `changelog.d/392.md`; `.devcontainer/README.md` checked and unchanged.

**Build result:** the `shell` suite's build is `true`: exit 0. The whole `bash tests/run.sh` also ran: one failure, `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want exit 15, got 127), which fails identically on `origin/main` in this container. Everything else passed. `tools/pins.sh check` exits 0.

**Deviations from the plan:**
- `tests/image-verify.test.sh`: the agy case now selects its RUN by `/tmp/agy.tar.gz`, because the example's new .NET RUN also contains `sha512sum -c -`.
- Task 7 needed one fix round: a used pin was reported "never used" because `grep -q` under pipefail killed its producer with SIGPIPE. Fixed with a variable capture, plus a 20-run steadiness test.
- The final whole-branch review found two Important items, both fixed in one commit: line 4 of the three Dockerfiles now names the unchecked toolchain installers, and the Node apt preference, v22 check and key compares are now pinned by tests.
- A sentence with the issue number was dropped from `docs/container-templates.md`.

**Task 11 (runs on the engineer's host; run there by the engineer on 2026-12-19, amd64 Linux, Docker):**
- One `docker build --progress=plain --no-cache` of the example Dockerfile from the pushed branch succeeded (image written). The first attempt failed on a transient `curl` exit 7 to `builds.dotnet.microsoft.com`; the host could reach the URL (HTTP 200) and the re-run passed.
- Five builds, each with one wrong `--build-arg`, failed with exit code 1 at the RUN holding that pin: `DOTNET_SHA512_AMD64` (128 zeros), `NODESOURCE_APT_FINGERPRINTS` (40 zeros), `DOCKER_APT_FINGERPRINTS` (40 zeros), `KUBECTL_SHA256_AMD64` (64 zeros), `PLAYWRIGHT_VERSION=0.0.1`. The engineer's pasted output was cut by `tail -15`, so the lines naming each cause were not seen; the failing step and exit code were.
- Not built: arm64 (its pins are not exercised by any build).

## Log

- 2026-12-19 — implemented tasks 1-10 · cost: codeo 1.4.0 · 141m · sonnet-5-5 1.4M in + 39.5M cached / 188k out · time: model 124m08s · tools 10m28s · network 0m03s · engineer 6m32s · idle 0m00s · wall 141m11s · on linux-x86_64

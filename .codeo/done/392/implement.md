# Issue #392 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` |
| Updated | 2026-12-19 |

## Where this stands

Round 2 (the send-back from qc.md round 1) is done: F1, F2, F5 and F6 are fixed and committed. Nothing is open.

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

### Round 2 — 2026-12-19

(send-back from qc.md round 1)

`sync-main.sh` printed `the branch already contains origin/main`; `overlap.sh 392` printed nothing (Q1 of `qc.md`, #495 beside #392 on `docs/release-checklist.md`, was answered *proceed and coordinate*). Each finding was checked against the code first.

- **F1 (blocking), fixed.** `changelog.d/392.md` no longer says every download is pinned and checked or that `check` refuses an unpinned `npx`. It says the .NET SDK and kubectl are checksummed, the two apt keys fingerprinted and Playwright pinned by version; that Playwright's Chromium archive and the packages `npx` fetches are not checked; and that apt packages are signature-checked, not version-pinned.
- **F2, fixed.** `docs/container-templates.md` names the apt packages as signature-checked, not version-pinned, beside the Chromium and `npx` exceptions.
- **F5, fixed.** The dead `else` branch in `tests/pins.test.sh` `refresh_moves_the_example_version_and_checksum_pins` is gone; the case asserts all nine example pins move.
- **F6, fixed.** The `tools/pins.sh` header's opening sentence now also names the example's nine pins (comment only).
- **F3, F4, F7: not touched.** They are `/codeo:plan`'s (the plan chose a text lint and left `tests/image-verify.test.sh` out of its footprint), non-blocking, and `qc.md` leaves them to the engineer. F3 would change `check`'s `npx` rule; F4 is the `check` limitation the header already documents.

**Deviation:** the four edits were made directly in this session, not through `superpowers:subagent-driven-development` task dispatch and review: each is a one-line wording or comment change, with no plan task to dispatch. `qc` grades them.

**Documentation pages changed:** `docs/container-templates.md`, `changelog.d/392.md`.

**Build result:** the `shell` suite's build is `true`: exit 0. `shellcheck tools/pins.sh tests/pins.test.sh` clean, `bash tools/pins.sh check` exit 0, and `bash tests/run.sh pins links env-docs containers example devcontainer` printed `all cases passed`.

## Log

- 2026-12-19 — implemented tasks 1-10 · cost: codeo 1.4.0 · 141m · sonnet-5-5 1.4M in + 39.5M cached / 188k out · time: model 124m08s · tools 10m28s · network 0m03s · engineer 6m32s · idle 0m00s · wall 141m11s · on linux-x86_64
- 2026-12-19 — round 2: qc round 1 findings F1, F2, F5, F6 fixed · cost: codeo 1.4.0 · 3m · sonnet-5-5 24k in + 1.9M cached / 5k out · time: model 0m36s · tools 2m32s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m09s · on linux-x86_64

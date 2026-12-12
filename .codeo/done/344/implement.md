# Issue #344 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/344 |
| Branch | `feat/344-pin-verify-what-dev-container` |
| Updated | 2026-12-11 |

## Where this stands

Round 2 done: the one blocking finding from `qc.md` round 1 (F1) is fixed. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-11 — Rulings made while executing (the ledger is deleted with its workspace): R1, an offline run of `claude install` to learn whether it fetches again was refused by the permission check, so it was not attempted, and `docs/installing.md` words the Claude row as "may fetch files itself; codeo does not check that fetch" (cost if wrong: the row is more cautious than needed; Task 5 step 2 settles it). R2, Task 5 is not run by an agent: it needs Docker on the engineer's host (cost: criterion 2, "a build fails when a pin does not match", is proved by text tests and by the gh fingerprint pipeline run against the real keyring, not by a real build, until the engineer runs Task 5).
- 2026-12-11 — Deferred minors, promised for `/codeo:triage` (no issue number): the new gh test does not assert the `[ "$fp" = … ]` compare, its `exit 1` or the tmp-file removal; the Claude and agy text tests do not assert that the checksum comes before `chmod` and the install; `pipe_re` in `tools/pins.sh` misses `| tee f | bash` and `| env bash` (still refused as "not checked"); no test that `apt-get install curl && curl …` stays caught; a `sha256sum -c` anywhere in an instruction silences the no-check fault for every download in it; the `refresh` EXIT trap expands `"${STAGED[@]}"` under `set -u` (bash 4.4 or later); the CHANGED-under-same-version note compares the template's old value; `stage_file` adds a trailing newline to a file that lacked one; the seed-file doc test is scoped to the whole page.
- 2026-12-11 — The example's own toolchain downloads (`dotnet-install.sh`, NodeSource, Docker's apt key, kubectl, Playwright's Chrome) are promised for `/codeo:issue` (Q6 a), no number yet.
- 2026-12-11 — Task 5 steps 1 and 3 run by the engineer on their host, from the branch's remote build context: the build finished, `claude --version` printed `2.1.346 (Claude Code)` and `agy --version` printed `1.5.29`. BuildKit warned `SecretsUsedInArgOrEnv` for the `ARG` `GH_KEY_FINGERPRINTS`, so it is renamed `GH_APT_FINGERPRINTS` (no `KEY` in the name) in the three Dockerfiles, `tools/pins.sh`, `docs/installing.md` and two tests; `pins`, `containers`, `example`, `links` and `devcontainer` pass. The rename is not rebuilt, so whether the warning is gone is for the engineer's next build. Not yet reported: the second-download observation (step 2) and the four failing builds (step 4).
- 2026-12-11 — Task 5 finished by the engineer on their host (an x86-64 `amd64` machine), against the branch's remote build context, after the rename: (1) the rebuild with `--no-cache --progress=plain` finished with no `SecretsUsedInArgOrEnv` warning after the export; its Claude step printed no download line and the `claude install` phase took about 2.5 s against about 10 s for the binary's `curl` (a pointer to no second download, not proof: the lines before "Checking installation" were not read); `claude --version` printed `2.1.346 (Claude Code)` and `agy --version` printed `1.5.29`; (2) a wrong `UBUNTU_DIGEST` failed at `FROM` ("not found"); (3) a wrong `GH_APT_FINGERPRINTS` failed at step 3 of 8 with `gh keyring: fingerprints are 2C6106…, 7F38BB…, expected 0000…`, exit 1, before the keyring was installed; (4) a wrong `CLAUDE_SHA256_AMD64` failed at step 7 of 8 with `sha256sum: WARNING: 1 computed checksum did NOT match`, before `chmod` and `claude install`; (5) a wrong `AGY_SHA512_AMD64` failed at step 8 of 8 with `sha512sum: WARNING: 1 computed checksum did NOT match`, before `tar` and `install`. The `arm64` values were not built; `tools/pins.sh check` covers their format only.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-pin-image-downloads-344.md` |
| Commits | `32c6ffc`, `7bb8d41`, `0b9f501`, `f078bcd`, `fee580a`, `aa2e222`, `1fb8c68`, `f064a51` |
| Build | `true` (the `shell` suite's build): exit 0. Not graded here: the suites, criteria and review are `/codeo:qc`'s |

**Built.** Task 1: `ARG UBUNTU_DIGEST` and `FROM ubuntu:26.04@${UBUNTU_DIGEST}`; the `gh` keyring is downloaded to `/tmp`, its primary-key fingerprints compared with `GH_KEY_FINGERPRINTS`, and trusted only when equal. Task 2: Claude Code and agy are downloaded as pinned binaries per architecture and checked with `sha256sum -c` and `sha512sum -c`; neither installer script runs. All in the template, `.devcontainer/Dockerfile` and `examples/csharp-angular/.devcontainer/Dockerfile`. Tasks 3-4: `tools/pins.sh` with `check` (offline) and `refresh [--accept-key]`, and `tests/pins.test.sh`; one fix round each (the curl detection, and `refresh`'s failure messages, all-or-nothing writes and repair of a disagreeing file). Task 6: the pages below and `changelog.d/344.md`. Tests changed: `tests/devcontainer.test.sh`, `tests/agy-image.test.sh`.

**Documentation changed.** `docs/installing.md` (the unverified table and "What is pinned", with a Mermaid flow), `docs/container-templates.md` (the seed-file sentence), `docs/release-checklist.md` (the refresh step in step 6, before `prepare`). No wiki module.

**Deviations from the plan.** (1) Task 5 was not run by an agent (R2); the engineer ran it on an `amd64` host and every build behaved as the plan requires (see `## Notes`). (2) `tools/pins.sh refresh` run for real during Task 4 moved Claude Code from 2.1.345 to 2.1.346, so the Dockerfiles pin 2.1.346 while the plan's Task 5 step 3 and Global Constraints text still say 2.1.345: the engineer expects the `ARG CLAUDE_VERSION` value (2.1.346), and the plan is not edited here. (3) The plan's per-task proof is `bash tests/run.sh <pattern>`; the whole suite and `bash scripts/containers.sh --check` also passed at Task 6 and the final review ran `bash tools/pins.sh check` and `containers.sh --check` clean. (4) Task 6 created `changelog.d/` (it did not exist in this tree).

**To run on the engineer's host (Task 5).** The branch's Dockerfile is what is proved, never `main`'s, which has no pins until the pull request merges. Either from a checkout of `feat/344-pin-verify-what-dev-container` at its root, or from any directory with no checkout, by replacing `-f .devcontainer/Dockerfile .devcontainer` with the remote context `https://github.com/kbajpai/codeo.git#feat/344-pin-verify-what-dev-container:.devcontainer` in every `docker build` below (the form `codeo` itself builds with; the repository is public). In a checkout: `docker build -f .devcontainer/Dockerfile -t codeo-pins-check .devcontainer`; then `docker run --rm codeo-pins-check claude --version` (the pinned `ARG CLAUDE_VERSION`, 2.1.346) and `docker run --rm codeo-pins-check agy --version` (1.5.29); then the four failing builds with `--build-arg` set to a wrong `UBUNTU_DIGEST`, `GH_APT_FINGERPRINTS`, `CLAUDE_SHA256_AMD64` (`ARM64` on an arm64 host) and `AGY_SHA512_AMD64` (`ARM64`), each of which must fail. Also record whether the Claude step downloads a second time, and whether BuildKit still prints a lint warning for the renamed `GH_APT_FINGERPRINTS`.

**Review.** Each task had a spec and quality review; Tasks 3 and 4 each needed one fix round (Important findings fixed and re-reviewed). The final whole-branch review found no Critical issue; its two doc points were fixed in `f064a51`.

### Round 2 — 2026-12-11

(send-back from qc.md round 1)

**Answers.** F1 holds: `examples/csharp-angular/.devcontainer/Dockerfile` fetches `dotnet-install.sh`, `setup_22.x | bash -`, Docker's apt key and kubectl in its Project toolchain section with no check, so "Every download in this file is pinned and checked" was untrue there and would become untrue in any project that adds a toolchain download. Fixed in `272b91d`: line 4 of the template, `.devcontainer/Dockerfile` and the example now reads "Every download outside the "Project toolchain" section is pinned and checked: … What you add there is yours to pin and check." The three copies are identical outside the toolchain section, and the sentence sits in a comment, so the template's excluded-word check is unaffected.

**Not changed.** M1-M6 are non-blocking and stay deferred for `/codeo:triage`, as `qc.md` records; no code was touched for them.

**Base.** `sync-main.sh` merged 1 commit from `origin/main` at the start of this round; `also changed on main` printed nothing that touches this branch's files.

**Build.** The suite `build` command (`true`) exits 0; `bash tools/pins.sh check` exits 0; `bash scripts/containers.sh --check` exits 0; `bash tests/run.sh` with `pins`, `devcontainer`, `agy-image`, `containers`, `example` and `links` each exits 0. The full suite is `/codeo:qc`'s.

## Log

- 2026-12-11 — implemented: Tasks 1-4 and 6 (Task 5 left for the engineer's host), 8 commits 32c6ffc..f064a51 · cost: codeo 1.1.1 · 86m · sonnet-5-5 822k in + 24.5M cached / 162k out · time: model 85m41s · tools 0m36s · network 0m00s · engineer 0m00s · idle 0m00s · wall 86m17s · on linux-x86_64
- 2026-12-11 — implemented round 2: F1 fixed (272b91d) · cost: codeo 1.1.1 · 4m · sonnet-5-5 165k in + 751k cached / 3k out ·  · time: model 0m21s · tools 3m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m37s · on linux-x86_64

# Issue #344 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/344 |
| Branch | `feat/344-pin-verify-what-dev-container` |
| Updated | 2026-12-11 |

## Where this stands

Round 1 done: the build and the full suite pass, all three criteria are met, and one blocking finding (F1, a false sentence in the Dockerfile header) sends the change back to `/codeo:implement`. Nothing is open for the engineer.

## Questions

None.

## Notes

- A first full-suite run failed `home-guard.test.sh` (`home_guard_without_jq_judges_the_working_directory`, status 141, a SIGPIPE) while the reviewer's own test runs shared the machine. The diff does not touch it; it passed three times alone and the whole suite passed on a quiet rerun. Recorded as load flakiness, not a finding against this change.
- Promised later work (no issue number yet, for `/codeo:triage`): the minors M1-M6 below, and the follow-up issue for the example's own toolchain downloads that `implement.md` already promises.

## Outcome

### Round 1 — 2026-12-11

Graded base: 005db69b9c352c73ff4adc5763cfc7a25262683d
Behind: merged 1 commit(s) from origin/main before grading

**Commands run and their output**

- `sync-main.sh --abort-on-conflict`: exit 0, `sync-main: merged origin/main (1 commit(s))`; `overlap.sh 344`: exit 0, nothing printed; `overlap.sh --outside 344`: exit 0, nothing printed (every changed path is inside the footprint).
- `scope.sh origin/main HEAD`: exit 0, `suite.shell=true` (unclassified paths: `changelog.d/344.md`, the template and example Dockerfiles, `tools/pins.sh`, and the dossiers); no `deploy=` line and no environment is configured.
- Build (`true`, suite `shell`): exit 0.
- Test (`bash tests/run.sh`, whole): first run exit 1, `FAIL: home_guard_without_jq_judges_the_working_directory — status: want [0] got [141]`, `failed: home-guard.test.sh` (see Notes); `bash tests/run.sh home-guard` three times: `all cases passed`; whole suite again on a quiet machine: exit 0, `all cases passed`, 0 `=== FAIL` lines.
- `bash tools/pins.sh check`: exit 0, nothing printed.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `.devcontainer/Dockerfile` has no mutable base tag and no unchecked key or installer | `.devcontainer/Dockerfile:7-8` (`FROM ubuntu:26.04@${UBUNTU_DIGEST}`), `:22-27` (fingerprint compare before the key is installed), `:66-80` (`sha256sum -c` before `chmod`/`install`), `:87-102` (`sha512sum -c` before `tar`); `tools/pins.sh check` exit 0; `tests/devcontainer.test.sh` and `tests/pins.test.sh` pass | met |
| 2 | A build fails when a digest, fingerprint or checksum does not match | Task 5 builds the engineer ran on `amd64` (recorded in `implement.md`, not re-run here: no Docker): a wrong `UBUNTU_DIGEST`, `GH_APT_FINGERPRINTS`, `CLAUDE_SHA256_AMD64` and `AGY_SHA512_AMD64` each failed at its own step; text tests in `tests/devcontainer.test.sh` and `tests/agy-image.test.sh` pass here | met (`amd64` only; the `arm64` values are checked for format by `pins.sh check`, never built) |
| 3 | `docs/release-checklist.md` has the refresh step, and `docs/installing.md` lists only what is still unverified | `docs/release-checklist.md:94-102` (refresh before `release.sh prepare`); `docs/installing.md:159-168` is a four-row unverified table; the pins sit under a separate "What is pinned" heading; `tests/pins.test.sh` doc cases pass | met |

**Documentation check.** `docs/installing.md`, `docs/release-checklist.md` and `docs/container-templates.md` describe the new behaviour, the build-flow diagram in `installing.md` matches the Dockerfile, and none of the added lines refers to the issue (the one "no longer" in the checklist predates this branch). No wiki module. See F1 and M3, M5 for the pages that say something untrue or incomplete.

#### Review

Independent review by an opus reviewer on the criteria and the diff, without the implementer's account. It re-ran `pins.sh check`, the `pins`, `agy-image`, `devcontainer`, `containers` and `example` tests, shellcheck on the new scripts and `containers.sh --check`: all clean. It found no Critical issue and judged the change "ready to merge with fixes".

**Findings**

- **F1 — blocking, `/codeo:implement`'s.** `examples/csharp-angular/.devcontainer/Dockerfile:4` says "Every download in this file is pinned and checked", but its Project toolchain section fetches `dotnet-install.sh` (line 57), `setup_22.x | bash -` (line 64), Docker's apt key with no fingerprint check (line 82) and kubectl from `stable.txt` (line 91) unchecked. The same sentence is in the template (`templates/containers/.devcontainer/Dockerfile:4`) and `.devcontainer/Dockerfile:4`, so it becomes false in every project that adds a toolchain download. The plan did not word the sentence; the implementation did. Fix: scope it to the part outside the Project toolchain section in all three files, keeping the three copies identical outside that section, and keep `tests/devcontainer.test.sh` and `tests/pins.test.sh` passing.
- **M1 — non-blocking, `/codeo:implement`'s (deferred to triage).** `pins.sh check` never inspects a remote `ADD https://…` (`tools/pins.sh:70-110`), and a `curl … && sh … && true sha256sum -c` instruction passes because the text `sha256sum -c` appears anywhere in it (the second is already in `implement.md`'s deferred list). The shipped Dockerfiles are clean; the check is a lint. Suggested: fault on any `^ADD https?://`.
- **M2 — non-blocking.** `{ agy install || true; }` (`.devcontainer/Dockerfile:101`, and the template and example) hides a failure of `agy install`. A comment saying why, or dropping `|| true`, would help.
- **M3 — non-blocking.** `docs/installing.md:166` puts the note that `claude install`/`agy install` may fetch files in the "in a running container" row, though that step runs at image build.
- **M4 — non-blocking.** The Dockerfile sorts the fingerprint list with `LC_ALL=C sort` and no `-u` (`.devcontainer/Dockerfile:25`); `pins.sh` uses `sort -u` (`tools/pins.sh:52,207`). A keyring listing the same primary key twice would pass `refresh` and fail every build, which fails closed.
- **M5 — non-blocking.** `docs/installing.md:188` says rebuilds fail after a `gh` key rotation until `refresh --accept-key`; for a project's own seed Dockerfile the fix is copying the new `GH_APT_FINGERPRINTS` by hand, and the page does not say so.
- **M6 — non-blocking.** `fetch_ubuntu` reads the tag from the template only and `check` does not compare the tag across the three files; harmless because the digest wins.

I checked F1 against the example file myself before recording it. The review's other items declined to judge (out-of-scope `codeo update` and sandbox image, self-updating tools in a running container, `latest` versus `stable`, `--build-arg` overriding a pin, the arm64 build) are accepted as outside this change.

No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-11 — qc round 1: back to implement (F1; M1-M6 non-blocking) · cost: codeo 1.1.1 · 27m · opus-5-5 212k in + 2.5M cached / 14k out · sonnet-5-5 138k in + 1.3M cached / 7k out ·  · time: model 20m41s · tools 6m33s · network 0m00s · engineer 0m14s · idle 0m00s · wall 27m28s · on linux-x86_64

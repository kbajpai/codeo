# Issue #344 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/344 |
| Branch | `feat/344-pin-verify-what-dev-container` |
| Updated | 2026-12-11 |

## Where this stands

Round 2 done: F1 is fixed, the build and the full suite pass, all three criteria are met and no finding is blocking. The verdict is clear and the next step is `/codeo:close`.

## Questions

None.

## Notes

- A first full-suite run failed `home-guard.test.sh` (`home_guard_without_jq_judges_the_working_directory`, status 141, a SIGPIPE) while the reviewer's own test runs shared the machine. The diff does not touch it; it passed three times alone and the whole suite passed on a quiet rerun. Recorded as load flakiness, not a finding against this change.
- Promised later work (no issue number yet, for `/codeo:triage`): the minors M1-M6 below, and the follow-up issue for the example's own toolchain downloads that `implement.md` already promises.

- A second full-suite run in round 2 again failed `home-guard.test.sh` with an empty log, while the machine's load average was about 8 from the reviewer's probes; `bash tests/run.sh home-guard` passed five times alone and the whole suite passed on the quiet rerun (exit 0, 0 `=== FAIL`). The diff touches nothing `home-guard` reads. Two load-dependent failures in one file are worth a look on their own; promised later work, no issue number yet: find why `home-guard.test.sh` fails under a loaded parallel run.
- Promised later work (no issue number yet, for `/codeo:triage`): the non-blocking findings M1-M6 and N1-N6 below.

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

### Round 2 — 2026-12-12

Graded base: 31386b5632dd4339ba947b16a0a669307966df8b

(No `Behind:` line: `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`.)

**Commands run and their output**

- `overlap.sh 344`: exit 0, nothing printed; `overlap.sh --outside 344`: exit 0, nothing printed.
- `scope.sh origin/main HEAD`: exit 0, `suite.shell=true`; no `deploy=` line and no environment is configured.
- Build (`true`, suite `shell`): exit 0.
- Test (`bash tests/run.sh`, whole): first run exit 1, `=== FAIL: home-guard.test.sh` with an empty log (see Notes); `bash tests/run.sh home-guard` five times alone: `all cases passed` each; whole suite again on a quiet machine: exit 0, `all cases passed`, 0 `=== FAIL` lines.
- `bash tools/pins.sh check`: exit 0, nothing printed.
- `sed -n 4p examples/csharp-angular/.devcontainer/Dockerfile`: `# Every download outside the "Project toolchain" section is pinned and checked: … What you add there is yours to pin and check.` The same line is in the template and `.devcontainer/Dockerfile`.

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `.devcontainer/Dockerfile` has no mutable base tag and no unchecked key or installer | `.devcontainer/Dockerfile:7-8`, `:22-27`, `:66-80`, `:87-102` as in round 1, unchanged by round 2; `pins.sh check` exit 0; whole suite exit 0 | met |
| 2 | A build fails when a digest, fingerprint or checksum does not match | the engineer's `amd64` builds recorded in `implement.md` (not re-run: no Docker here); the text tests in `tests/devcontainer.test.sh` and `tests/agy-image.test.sh` pass; the reviewer ran the Dockerfile's fingerprint snippet under `dash` against generated keyrings and it failed on a missing or extra key and on an unreadable keyring | met (`amd64` only; `arm64` checked for format, never built) |
| 3 | `docs/release-checklist.md` has the refresh step, and `docs/installing.md` lists only what is still unverified | `docs/release-checklist.md:94-102`; `docs/installing.md:159-168`; `tests/pins.test.sh` doc cases pass | met |

**Documentation check.** Round 2 changed one comment line in each of the three Dockerfiles and no page. No line the branch added to `docs/installing.md`, `docs/release-checklist.md` or `docs/container-templates.md` contains "now", "no longer" or an issue number. The comment on line 4 now says what is true of the example. See N4 for a remaining overstatement about apt packages, and N1 for where the build-time caveat sits.

#### Review

Independent review by an opus reviewer on the criteria and the diff, without the implementer's account, in a fresh context. It ran `pins.sh check`, shellcheck on the new scripts, bypass probes of `check` on temp copies and the fingerprint snippet under `dash`. It found no Critical issue and judged the change "ready to merge with fixes".

**Findings**

- **F1 (blocking in round 1) — fixed by `272b91d`.** The header sentence is scoped to the part outside the Project toolchain section in all three files, which are identical outside it.
- **N1 — non-blocking, `/codeo:implement`'s (deferred to triage).** `claude install "${CLAUDE_VERSION}"` (`.devcontainer/Dockerfile:77`, the template and the example) may fetch its own copy, so the binary on `PATH` might not be the one `sha256sum` checked; the reviewer rated it Important. The engineer's `--no-cache` build points the other way (about 2.5 s for the install step against about 10 s for the binary's `curl`, no download line) but I did not see the lines before "Checking installation", so this is not proof. `docs/installing.md:166` already says the `install` step "may fetch files itself", in the "running container" row (round 1's M3). Not blocking because criterion 1 asks that the installer be checked, the binary that runs `install` is checked before it runs, the caveat is disclosed, and the code does what the plan says. A definitive test needs Docker: on the host, run `docker run --rm codeo-pins-check sha256sum` on `~/.local/share/claude/versions/2.1.346` and compare it with `CLAUDE_SHA256_AMD64`; the reviewer's suggested fix adds that comparison to the build.
- **N2 — non-blocking, `/codeo:implement`'s (extends M1).** `pins.sh check` passes a path-qualified `/usr/bin/curl … && sh …`, a remote `ADD <url>`, a second `FROM` with no digest, and a `RUN` with two downloads and one `sha*sum -c` (`tools/pins.sh:72,94-98`), though its header (`:9-11`) says every instruction that runs `curl` or `wget` also checks what it fetched. The shipped Dockerfiles are clean and the guard is a lint on top of the text tests, not the control; no criterion asks it to be bypass-proof. Rated non-blocking; the engineer may rule otherwise.
- **N3 — non-blocking.** No executable test proves criterion 2: the fingerprint snippet could be run against a fixture keyring without Docker, and the checks only look for the text `sha256sum -c`, so dropping `${sum}` from it would not be noticed.
- **N4 — non-blocking.** The line-4 comment says every download outside the toolchain section is "pinned and checked"; apt packages are signature-checked, not version-pinned (`docs/installing.md` says so correctly).
- **N5 — non-blocking.** `refresh` asks the registry only for `application/vnd.oci.image.index.v1+json` (`tools/pins.sh:158-159`); a tag served only as a Docker manifest list would fail loudly.
- **N6 — non-blocking.** `tools/pins.sh` needs bash 4.4 or later (`declare -A`, `${x^^}`, `mapfile`, an empty array under `set -u`) and its header does not say so.
- **M1-M6 from round 1 stand as non-blocking** (the reviewer repeated M2's `agy install || true`, M4's `sort -u` and M6's tag comparison).

No issue was filed by this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-11 — qc round 1: back to implement (F1; M1-M6 non-blocking) · cost: codeo 1.1.1 · 27m · opus-5-5 212k in + 2.5M cached / 14k out · sonnet-5-5 138k in + 1.3M cached / 7k out ·  · time: model 20m41s · tools 6m33s · network 0m00s · engineer 0m14s · idle 0m00s · wall 27m28s · on linux-x86_64
- 2026-12-12 — qc round 2: clear (F1 fixed; M1-M6 and N1-N6 non-blocking) · cost: codeo 1.1.1 · 22m · opus-5-5 272k in + 1.5M cached / 18k out · sonnet-5-5 34k in + 1.3M cached / 7k out ·  · time: model 3m37s · tools 18m20s · network 0m00s · engineer 0m00s · idle 0m00s · wall 21m57s · on linux-x86_64

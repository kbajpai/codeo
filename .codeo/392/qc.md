# Issue #392 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` |
| Updated | 2026-12-19 |

## Where this stands

Round 2 graded: clear. Round 1's blocking finding (F1) is fixed and no blocking finding remains; the change goes forward to `/codeo:close`. Nothing is open.

## Questions

### Q1 — #495 also changes `docs/release-checklist.md`

`bash scripts/overlap.sh 392` printed:

    495	docs/release-checklist.md
    495	glob:docs/release-checklist.md

#495 is on branch `fix/495-stop-doctor-skipping-base-branch`, assigned to kbajpai, at step `plan (working)`, waiting on `/codeo:implement`. Its footprint lists `docs/release-checklist.md`, and its `sequenced:` line already reads `beside #392 — docs/release-checklist.md (Q5, Q7)`. Its branch does not change the file yet: `git diff origin/main...origin/fix/495-stop-doctor-skipping-base-branch -- docs/release-checklist.md` is empty. This branch changes the refresh paragraph of step "Refresh the image pins" (around line 100).

Options:
- (a) **proceed and coordinate.** #392 goes on to grading as it is. #495, which already planned to sit beside #392 on this file, merges its own edit after #392, or reconciles it in its own sync.
- (b) **sequence after #495.** #392 waits for #495 to merge first.
- (c) **re-scope.** Drop the release-checklist change from #392.

**Recommendation:** (a). #495 already chose to sit beside #392 here. Its change to that file doesn't exist yet. The two edits are to one paragraph that #495 has not touched.

**Answer:** (a) Proceed and coordinate (the engineer, 2026-12-19).

## Notes

`bash scripts/sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` and exited 0. The merge brought `tests/serve.test.sh` and the #428 plan; neither touches this branch's files.

`bash scripts/scope.sh origin/main HEAD`:

    scope: suite shell needed for unclassified paths:
      .codeo/392/implement.md
      .codeo/392/init.md
      .codeo/392/issue.md
      .codeo/392/plan.md
      changelog.d/392.md
      examples/csharp-angular/.devcontainer/Dockerfile
      templates/containers/.devcontainer/Dockerfile
      tools/pins.sh
    suite.shell=true

`bash scripts/overlap.sh --outside 392` printed `tests/image-verify.test.sh`. It will be classified at step 8 in this round, once Q1 is answered.

## Outcome

### Round 1 — 2026-12-19

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e
Behind: merged 1 commit(s) from origin/main before grading

Q1 answered (a) proceed and coordinate: #495 sits beside #392 on `docs/release-checklist.md` and its branch does not change that file yet. A second `sync-main.sh` after the answer printed `the branch already contains origin/main`.

#### Build and suites

- Scope (`scope.sh origin/main HEAD`): `suite.shell=true`, quoted in Notes.
- Build, `shell` suite: `true`, exit 0.
- Test, `shell` suite, `bash tests/run.sh` (whole): exit 1 with one failure and no other: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` in `review.test.sh`. A run of that file on `origin/main` in this container fails with the same line, so it is not this change's (an environment gap, exit 127 is a missing command). The `pins`, `containers`, `example`, `devcontainer` and `image-verify` files all passed in this run.
- `bash tools/pins.sh check`: no output, exit 0.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Each of the five downloads is pinned and checked, or listed in `docs/installing.md` as unverifiable with the reason | met | `examples/csharp-angular/.devcontainer/Dockerfile`: .NET tarball under `sha512sum -c -` (no `dotnet-install.sh`), NodeSource and Docker keys compared by fingerprint before `install`, kubectl under `sha256sum -c -`, Playwright pinned by `PLAYWRIGHT_VERSION`; Playwright's Chromium archive and the packages `npx` fetches are listed unverified with the reason in `docs/installing.md` (the table row at line 273). Pinned by `tests/example.test.sh` cases. The reviewer checked every pin against the vendors' live data. The changelog wording on this point is F1. |
| 2 | `pins.sh check` covers the example Dockerfile and passes | met | `pins.sh check` exit 0 (above); `check_judges_the_toolchain_section` and the example-pin cases in `tests/pins.test.sh`; the reviewer reverted pins, an unpinned `npx` and a dropped compare in scratch copies and `check` caught each except the compare (F4, non-blocking). |
| 3 | The `pins`, `containers`, `example` and `devcontainer` tests pass | met | the whole-suite run above: none of the four files is among the failures. |

Not this pass's evidence: the engineer's host builds (one success, five failing builds) are recorded in `implement.md`; this pass ran no Docker build (none is available here).

#### Documentation check

`docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md` and `.devcontainer/README.md` were read against the code. Pages carry no issue number and no "now" or history phrasing, the Mermaid flowchart is valid and matches the Dockerfile's step order, and the release-checklist refresh step matches what `refresh` does. Two statements fall short: F1 and F2. F6 is a stale header comment.

#### Review

The independent reviewer ran on opus and was handed the criteria and the dossier-free diff. It re-ran `pins`, `example`, `containers` and `devcontainer` (all passed) and mutation-tested `pins.sh check`.

#### Findings

- F1 — **blocking**, `/codeo:implement`'s. `changelog.d/392.md:5` says the example's Dockerfile "pins and checks every download in its toolchain section … no installer script runs", and that `check` "refuses an unpinned `npx`". Untrue three ways: the Chromium archive is not checked (the Dockerfile and `docs/installing.md` say so), the `nodejs` and `docker-ce-cli` apt packages are signature-checked and not version-pinned (Node floats within 22.x), and `npx playwright install --with-deps` is itself a vendor installer that runs. The fragment becomes release notes, and the issue is about stating what is and is not verified. Name the Chromium archive and `npx` fetches as the exceptions, as `docs/container-templates.md` does.
- F2 — non-blocking, `/codeo:implement`'s. `docs/container-templates.md:191` names the Chromium archive and `npx` packages as exceptions but not that apt packages are signature-checked only; `docs/installing.md` has it right.
- F3 — non-blocking, `/codeo:plan`'s (the code does what the plan says). The `npx` rule in `tools/pins.sh` accepts any `@${NAME}`, even with no `ARG NAME` in the file, and Docker expands an undefined ARG to empty, so `tsc@` runs the latest; `check_refuses_an_unpinned_npx` asserts that line passes. For the example's Playwright pin the `PLAYWRIGHT_VERSION` use rule covers it. A fix is to require the named ARG to be declared in the file.
- F4 — non-blocking, `/codeo:plan`'s. `check` is a text lint: replacing the Docker key's fingerprint compare with an `echo` of the name still passes (`gpg --show-keys` counts as the check, and any `${NAME}` counts as a use). Only `tests/example.test.sh` `the_key_is_compared_before_it_is_installed` guards the compare for the two new keys. The same hole exists for the gh key (out of scope, filed as core debt).
- F5 — non-blocking, `/codeo:implement`'s. In `tests/pins.test.sh` `refresh_moves_the_example_version_and_checksum_pins` the `else` ("untouched"/"unchanged") branch can never run, since every `ex_want` entry is non-empty.
- F6 — non-blocking, `/codeo:implement`'s. The opening sentence of the `tools/pins.sh` header still says it checks "the nine ARG lines … that the three Dockerfiles hold"; the rest of the header, edited in this change, describes the example's nine more.
- F7 — non-blocking, `/codeo:plan`'s (the footprint left it out). `overlap.sh --outside 392` prints `tests/image-verify.test.sh`. The change to it is needed and right (its agy case read the example's new `sha512sum -c -` RUN as its own) and was recorded as a ruling by the implementation. First-round plan, so not blocking by rule. No issue filed.

Findings F2 to F6 are non-blocking and on their own would not send the change back. Since F1 does, fixing F2, F5 and F6 in the same round costs little.

#### Routing

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-19

(after implement.md round 2, the send-back from round 1)

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e

`sync-main.sh --abort-on-conflict` printed `the branch already contains origin/main`; `overlap.sh 392` printed nothing (Q1 of round 1, #495 beside #392 on `docs/release-checklist.md`, stays answered *proceed and coordinate*). `scope.sh origin/main HEAD` printed `suite.shell=true` for unclassified paths (the changelog fragment, the three Dockerfiles, `tools/pins.sh` and the dossiers). The change since round 1 is four files (`changelog.d/392.md`, `docs/container-templates.md`, `tests/pins.test.sh`, `tools/pins.sh`, 6 insertions and 10 deletions), re-read in full this pass.

#### Build and suites

- Build, `shell` suite: `true`, exit 0.
- Test, `shell` suite, `bash tests/run.sh` (whole), on `5f9642d`: exit 1 with one failure and no other: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` in `review.test.sh`. Round 1 found the same line on `origin/main` in this container (an environment gap, exit 127 is a missing command), so it is not this change's. The `pins`, `containers`, `example`, `devcontainer`, `image-verify`, `links` and `env-docs` files all passed in this run.
- `bash tools/pins.sh check`: no output, exit 0.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Each of the five downloads is pinned and checked, or listed in `docs/installing.md` as unverifiable with the reason | met | The example Dockerfile's five RUNs (.NET tarball under `sha512sum -c -`, NodeSource and Docker keys compared by fingerprint before `install`, kubectl under `sha256sum -c -`, Playwright pinned by `PLAYWRIGHT_VERSION`), pinned by `tests/example.test.sh`; Playwright's Chromium archive and the packages `npx` fetches are listed unverified with the reason in the `docs/installing.md` table row. The reviewer fetched every pin from its vendor and found each equal to the ARG line. |
| 2 | `pins.sh check` covers the example Dockerfile and passes | met | `pins.sh check` exit 0; the reviewer ran `check` against the example's pre-change Dockerfile and it reported the nine missing pins, the unchecked `dotnet-install` and kubectl downloads, the `curl\|bash` and the unpinned `npx`; `|| true` after a checksum, `playwright@latest` and a dropped compare were also caught. |
| 3 | The `pins`, `containers`, `example` and `devcontainer` tests pass | met | the whole-suite run above: none of the four files is among the failures. |

Not this pass's evidence: the engineer's host Docker builds (one success, five failing builds) are recorded in `implement.md`; no Docker is available here.

#### Documentation check

`docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md` and the changelog fragment were read against the code. Pages carry no issue number and no history phrasing (the one "no longer" at `release-checklist.md:215` predates this branch), the changelog's `(#392)` is its required format, the Mermaid flowchart is valid and matches the Dockerfile's step order, and every verification claim names its exceptions: the Chromium archive and `npx` packages unchecked, apt packages signature-checked and not version-pinned, Node floating within 22.x.

#### Review

The independent reviewer ran on opus, handed the criteria and the dossier-free diff. It found no Critical or Important defect.

#### Findings

- F1 (blocking in round 1) — fixed by `52dd9ef`: the changelog fragment names the Chromium archive and `npx` fetches as unchecked and the apt packages as not version-pinned.
- F2, F5, F6 (round 1, non-blocking) — fixed by `52dd9ef`.
- F3 — non-blocking, `/codeo:plan`'s, carried from round 1, not fixed: the `npx` rule accepts any `@${NAME}` (the reviewer's scratch copy with `ARG TSC_VERSION=latest` and `npx --yes tsc@${TSC_VERSION}` passed `check`), so the header's "npx with no pinned version is refused" is true of the literal form only. The example's `PLAYWRIGHT_VERSION` is safe because `pin_ok` requires `x.y.z`. A note under the header's limits would make the comment exact.
- F4 — non-blocking, `/codeo:plan`'s, carried from round 1: `check` is a text lint, so replacing a key's fingerprint compare with an `echo` of the name still passes it; `tests/example.test.sh` `the_key_is_compared_before_it_is_installed` guards the compare for the two new keys.
- F7 — non-blocking, `/codeo:plan`'s, carried from round 1: `tests/image-verify.test.sh` is outside the plan's footprint (first-round plan, so not blocking by rule). The edit is needed and right.
- F8 — non-blocking, `/codeo:implement`'s. `docs/installing.md:293` lists the errors a failing build prints (a `sha256sum` or `sha512sum` mismatch, the `gh keyring: fingerprints are …` line, a base-image pull error) but not `nodesource keyring: fingerprints are …` and `docker keyring: fingerprints are …`, which the example's key steps print. Incomplete, not wrong.
- F9 — non-blocking, `/codeo:implement`'s. `tests/example.test.sh:548` says "the Node RUN does not end with the v22 assertion" but tests that `= v22 ]` appears anywhere in the RUN; the `node --version` assertion is required by the needle loop above it, so nothing is lost.

No blocking finding remains. F3, F4, F7, F8 and F9 are left to the engineer; none of them sends the change back.

#### Routing

**Verdict: clear — forward to `/codeo:close`.**

No `environment.resource` is configured, so there is no lease to release.

## Log

- 2026-12-19 — Q1 raised · cost: codeo 1.4.0 · 1m · opus-5-5 209k in + 926k cached / 3k out · time: model 0m28s · tools 0m11s · network 0m13s · engineer 0m00s · idle 0m00s · wall 0m52s · on linux-x86_64
- 2026-12-19 — graded round 1: not clear, back to implement (F1) · cost: codeo 1.4.0 · 21m · opus-5-5 309k in + 3M cached / 20k out · sonnet-5-5 39k in + 2.8M cached / 9k out · time: model 18m26s · tools 0m20s · network 0m17s · engineer 1m48s · idle 0m00s · wall 20m51s · on linux-x86_64
- 2026-12-19 — graded round 2: clear, forward to close · cost: codeo 1.4.0 · 21m · opus-5-5 402k in + 3.6M cached / 17k out · sonnet-5-5 30k in + 881k cached / 4k out · time: model 20m20s · tools 0m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 20m36s · on linux-x86_64

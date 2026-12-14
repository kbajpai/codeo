# Issue #391 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/391 |
| Branch | `feat/391-close-pin-check-image-verification` |
| Updated | 2026-12-14 |

## Where this stands

Explored `tools/pins.sh`, the three Dockerfiles, `tests/pins.test.sh`, `docs/installing.md` and the #344 dossiers. Q1-Q7 are answered. The draft is `.codeo/391/plan-draft.md`, held at the review gate for the engineer's approval. Its last task is the engineer's Docker builds (Q2), the only proof of the N1 fix.

## Questions

### Q1 — How should the build make sure the `claude` on `PATH` is the checked binary (N1)?

**Why it matters:** it decides what the Claude `RUN` in all three Dockerfiles looks like, and what the test for criterion 2 asserts.
**Options:**
- (a) Keep `/tmp/claude install "${CLAUDE_VERSION}"`, and add a second check after it: resolve the installed file (`readlink -f "$(command -v claude)"`) and run `sha256sum -c` on it with the same `${sum}`, before `claude --version`. If the installer fetched its own copy and it differs, the build stops. **Recommended**: smallest change, keeps the layout Claude's own updater expects.
- (b) Stop running `claude install`; copy the checked `/tmp/claude` into `~/.local/bin` ourselves. Nothing unverified can land, but the layout is then ours to keep in step with Claude Code's updater.

One risk with (a): if the installer writes something other than a byte-for-byte copy (a wrapper, say), the new check fails every build. Only a real build shows which; see Q2.

**Answer:**
(a) Keep `/tmp/claude install "${CLAUDE_VERSION}"` and add the second `sha256sum -c` on `readlink -f "$(command -v claude)"` before `claude --version`. If the host build in Q2 shows a wrapper instead of a byte-for-byte binary, adjust then.

### Q2 — Will you run the Docker builds on your host again, as for #344?

**Why it matters:** this container has no Docker, so no test here can show that Q1's new check passes on a real image. With your builds, the plan ends with one host task (marked `Runs on: the engineer's host`); without them, N1's fix ships proved by text tests only.
**Options:**
- (a) Yes: two one-line `docker build` commands against the branch's remote context (one must succeed, one with a wrong `CLAUDE_SHA256_AMD64` must fail), plus one `docker run` to print the checksum of the installed binary. Each is a single command with no quoting or shell syntax, so it runs unchanged in bash, PowerShell or cmd. **Recommended.**
- (b) No: text and stub tests only, and `docs/installing.md` keeps saying the `install` step may fetch files codeo does not check.

**Answer:**
(a) Yes. Include the three one-line host commands: a passing build, a failing build with a wrong `CLAUDE_SHA256_AMD64`, and a `docker run` printing the installed binary's checksum.

### Q3 — How executable should the test for "a build fails when a pin does not match" be (N3)?

**Why it matters:** it sets the size of the test work, and how brittle the tests are when a Dockerfile line is reworded.
**Options:**
- (a) Run the `gh` fingerprint snippet, taken from the Dockerfile text, under `sh` against a generated keyring (right key passes; missing, extra and unreadable fail). For Claude and agy, text tests that fail when `${sum}` or the `sha*sum -c` line is dropped, or when it comes after `chmod`, `tar` or the install. **Recommended.**
- (b) As (a), and also run the Claude and agy `RUN` text under `sh` with stub `curl`, `dpkg` and `claude` on `PATH` and its `/tmp` and `/home` paths rewritten to a scratch directory. Closer to a real build, but the rewriting is fragile and the instruction runs `rm -rf` on a path from a variable.
- (c) Text tests only, for all three.

**Answer:**
(a) Run the `gh` fingerprint snippet under `sh` against a generated keyring; text and order tests for Claude and agy, avoiding brittle path rewriting around `rm -rf`.

### Q4 — `{ agy install || true; }` (M2): explain it, or drop the `|| true`?

**Why it matters:** dropping it makes every image build fail when `agy install` fails, for a tool the image calls optional; keeping it hides that failure.
**Options:**
- (a) Keep it and add a comment saying why: agy is optional, the vendor's own installer runs it the same way, and the `agy --version` on the next line is what fails the build when the binary is unusable. **Recommended**: I cannot see here what `agy install` does or when it fails.
- (b) Drop `|| true`, so a failing `agy install` fails the build.

**Answer:**
(a) Keep `{ agy install || true; }` and add a comment saying why: agy is optional, it matches the vendor installer, and `agy --version` checks usability.

### Q5 — Is this the rule set `pins.sh check` should enforce?

**Why it matters:** the issue lists shapes to refuse; the rule behind them decides what else is refused or let through. `check` stays a text lint: it cannot be made bypass-proof, and the plan will say so in its header.
**Proposed rules:**
1. `curl` and `wget` count as downloads when path-qualified too (`/usr/bin/curl`).
2. Inside one instruction, every download must be followed by its own check before the next download or the end of the instruction. Two downloads and one `sha*sum -c` is a fault.
3. A check counts only as a command: `sha256sum -c` or `sha512sum -c` at the start of a pipeline segment, or `gpg --show-keys` run on a file. The words inside `echo`, after `true`, or in a comment do not count.
4. A download piped to a shell is a fault through any chain: `| tee f | bash`, `| env bash`, `| sudo sh`.
5. `ADD <url>` is a fault, unless it carries `--checksum=sha256:<64 hex>` (BuildKit then checks it).
6. Every `FROM` needs a digest (`@sha256:…` or `@${ARG}`), unless it names an earlier stage or `scratch`. The first must still be `FROM ubuntu:<tag>@${UBUNTU_DIGEST}`, and the tag must be the same in all three files (M6).
7. Rules 1-5 apply outside the Project toolchain section, as today. Rule 6 applies to the whole file, because a later `FROM` replaces the checked base wherever it stands.

**Options:** as proposed · as proposed, but rule 6 also stops at the toolchain section · as proposed, without the `ADD --checksum` exception · something else (say what).

**Answer:**
As proposed: all seven rules, with the `ADD --checksum=sha256:...` exception, and rule 6 enforced across the whole Dockerfile.

### Q6 — Two of #344's deferred minors are not in #391's list. Take them here?

**Why it matters:** `implement.md` for #344 deferred nine minors; #391 names seven. The other two are: the "CHANGED under the same version" note in `refresh` compares against the template's old value only, and the seed-file doc test in `tests/pins.test.sh` is scoped to the whole page, not its section. Both are in files this plan already changes.
**Options:** take both here (**recommended**, a few lines each) · file them as their own issue through `/codeo:issue` · leave them.

**Answer:**
Take both here: they are small changes in files already being touched (`tools/pins.sh`, `tests/pins.test.sh`).

### Q7 — One pull request, or two?

**Why it matters:** the issue has about twenty items across `tools/pins.sh`, three Dockerfiles, two doc pages and three test files. Any Dockerfile change also makes every existing container report an image mismatch until it is rebuilt.
**Options:** one pull request (**recommended**: the Dockerfile, the checker and their tests have to agree at every commit) · two, the checker and its tests first, then the Dockerfiles and docs.

**Answer:**
One pull request, so the Dockerfiles, `pins.sh` and the tests stay consistent at every commit.

## Notes

- 2026-12-14 — No invariants document, no shared environment and no `wiki` module are configured; the one suite is `shell` (`bash tests/run.sh`, no `filter`). The lock's `host` is `container`, so any Docker build is a task for the engineer's host.
- 2026-12-14 — Other workflows in flight: #405 and #417, both at `init` with no footprint and no changed files yet, so there is nothing to compare; the footprint check runs again at the hand-off.
- 2026-12-14 — Decided without a question, to be stated in the plan: `refresh` will accept both an OCI index and a Docker manifest list from the registry (N5); the Dockerfile's fingerprint sort becomes `sort -u` (M4); the line-4 comment will say apt packages are signature-checked, not version-pinned (N4); the `pins.sh` header will state bash 4.3 or later (N6), the repository's floor, after the one 4.4-only construct (the empty `"${STAGED[@]}"` in the EXIT trap) is fixed; the `docs/installing.md` note about `install` fetching files moves to a build-time row and the page gains the hand-copy step for `GH_APT_FINGERPRINTS` (M3, M5).

- 2026-12-14 — Approved by the engineer at the review gate ("Approved").


## Outcome

**Plan:** `docs/plans/2026-12-14-close-pin-check-image-verification-391.md` (unstaged for the engineer's review), approved at the gate. Shape: an executable plan under `docs/plans`, eight tasks, one pull request (Q7); no separate reference doc.

**Decisions.** Q1 a: keep `claude install` and add a second `sha256sum -c` on `readlink -f "$(command -v claude)"`; rejected: copying the checked binary into `~/.local/bin` ourselves. Q2 a: the engineer runs three Docker commands on their host as the last task. Q3 a: run the `gh` fingerprint snippet under `sh` against generated keyrings and mutate the Claude and agy `RUN` text; rejected: running whole `RUN`s under stubs. Q4 a: keep `{ agy install || true; }` with a comment. Q5: the seven rules as proposed (path-qualified downloads, a check per download, a check counts only as a command, a download piped through any chain, remote `ADD` unless `--checksum=sha256:`, a digest on every `FROM`, one tag in all three files). Q6: both extra deferred minors taken. Decided without a question: `refresh` accepts a Docker manifest list (N5), `sort -u` in the Dockerfile (M4), the line-4 comment says apt is signature-checked (N4), the header states bash 4.3 after the trap fix (N6), and the install-step note moves to a build-time row (M3, M5).

**Documentation the plan changes:** `docs/installing.md` (the unverified table, the key-rotation paragraph and the build-flow diagram) and `changelog.d/391.md`. No wiki module.

**Questions this skill resolved from intake:** none were open. No `/codeo:issue` was filed; no optional skill was missing except `engineering:architecture` and `engineering:system-design`, whose structure was applied directly.

### Footprint

```
files:      tools/pins.sh, tests/pins.test.sh, tests/image-verify.test.sh, templates/containers/.devcontainer/Dockerfile, .devcontainer/Dockerfile, examples/csharp-angular/.devcontainer/Dockerfile, docs/installing.md, changelog.d/391.md, docs/plans/2026-12-14-close-pin-check-image-verification-391.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-14 — Q1-Q7 raised · cost: codeo 1.1.1 · 2m · fable-5-2 110k in + 992k cached / 11k out · time: model 1m57s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m03s · on linux-x86_64
- 2026-12-14 — Q1-Q7 answered (all recommendations taken); draft written to plan-draft.md and held at the review gate; engineering:architecture and system-design not installed, structure applied directly; the bash floor is 4.3, not the 4.4 the Notes first assumed, because Task 3 fixes the one 4.4-only construct · cost: codeo 1.1.1 · 12m · fable-5-2 116k in + 1.1M cached / 12k out · sonnet-5-5 170k in + 1M cached / 40k out · time: model 7m02s · tools 0m09s · network 0m00s · engineer 5m02s · idle 0m00s · wall 12m13s · on linux-x86_64
- 2026-12-14 — planned: docs/plans/2026-12-14-close-pin-check-image-verification-391.md · cost: codeo 1.1.1 · 92m · fable-5-2 116k in + 1.1M cached / 12k out · sonnet-5-5 349k in + 1.4M cached / 44k out · time: model 7m20s · tools 0m25s · network 0m00s · engineer 83m46s · idle 0m00s · wall 91m31s · on linux-x86_64

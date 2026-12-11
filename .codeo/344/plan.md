# Issue #344 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/344 |
| Branch | `feat/344-pin-verify-what-dev-container` |
| Updated | 2026-12-11 |

## Where this stands

Round 1. The Dockerfile, its tests, the release script and both upstream installers are read. Six
questions are open (Q1-Q6); nothing is drafted until they are answered. What I found that the issue
does not say is under `## Notes`: the main one is that neither installer script can be pinned by
"version and checksum" as it stands, which is what Q1 is about.

## Questions

### Q1 — Replace the two installer scripts with direct, pinned downloads?

**Why it matters:** the issue says "pin both installers by version and checksum". Read as "check the
script's checksum and pass it a version", that does not pin what is installed:
- `https://claude.ai/install.sh` always downloads the *latest* `claude` binary to bootstrap, whatever
  version it is given, checks it against a manifest fetched from the same host, and only then runs
  `claude install <version>`. A pinned script still runs an unpinned binary.
- `https://antigravity.google/cli/install.sh` takes no version at all: it reads a manifest and installs
  whatever is newest.
- A checksum on either script also fails the build every time the vendor edits the script, with nothing
  wrong in what is installed.

Both vendors publish versioned binaries with checksums (today: Claude 2.1.345 with a SHA256 per platform
in `downloads.claude.ai/claude-code-releases/2.1.345/manifest.json`; agy 1.5.29 with a SHA512 and a
versioned `storage.googleapis.com` URL per platform).
**Options:**
- (a) the Dockerfile stops running either script. It downloads the pinned binary for the build's
  architecture (`amd64` or `arm64`), checks it against a checksum recorded in the Dockerfile, and then does
  what the script did afterwards (`claude install <version>`; unpack `antigravity` to `~/.local/bin/agy`
  and run `agy install`). Recommended: it is the only option where the recorded checksum covers the code
  that runs. Cost: the Dockerfile carries the scripts' last steps, and four checksums (two tools, two
  architectures). An open point, settled by a real build during implement: whether `claude install
  <version>` fetches anything again when the binary running it is already that version; if it does, that
  second download is checked only by Claude itself and `docs/installing.md` says so.
- (b) keep both scripts, download each to a file, check its SHA256, then run it (Claude's with a version).
  Meets the issue's wording; leaves the Claude bootstrap binary and the whole agy version unpinned.
- (c) (a) for Claude, and for agy keep the script with a SHA256 check, because Google may remove old
  versioned archives (unknown) and a pinned agy URL would then fail the build until the next refresh.

**Answer:**
(a) replace both installer scripts with direct downloads of the pinned binary, each checked against a checksum recorded in the Dockerfile, for both architectures. ("Go with your picks", 2026-12-11: the engineer took the recommendation)

### Q2 — Which Claude Code version does a refresh pin, and does Claude keep updating itself in a running container?

**Why it matters:** two things decide what the pin is worth. First, the channel: the Dockerfile installs
`latest` today (2.1.345 now); Anthropic also publishes `stable` (2.1.332 now), about a week behind.
Second, the Dockerfile's comment says "Claude Code is left to update itself in a running container", and
agy updates itself in the background too. With that left on, the pin covers the image as built, and the
first self-update replaces the binary with one codeo never checked.
**Options:**
- (a) pin `latest` at refresh time, leave self-update on, and list "Claude Code and agy update themselves
  in a running container" in `docs/installing.md` as still unverified by codeo. Recommended: the build
  becomes reproducible and checked, which is the gap the issue names, and engineers are not held on a
  Claude that is one codeo release old.
- (b) pin `stable`, otherwise as (a).
- (c) pin and turn Claude's self-update off in the image (`DISABLE_AUTOUPDATER=1`), so the version changes
  only with a codeo release. Strictest; every project using the template then runs the Claude of its last
  template update, and agy has no such switch that I know of.

**Answer:**
(a) pin `latest` at refresh time, leave self-update on, and list the self-update of Claude Code and agy in `docs/installing.md` as still unverified. ("Go with your picks", 2026-12-11: the engineer took the recommendation)

### Q3 — Where do the pins live?

**Why it matters:** this decides what a refresh edits, what a project receives on `codeo update`, and
whether a running container notices a refresh. `image-check.sh` compares the hash of `.devcontainer/Dockerfile`
with the one recorded in the image, and nothing else.
**Options:**
- (a) in the Dockerfile itself: the digest on the `FROM` line (`FROM ubuntu:26.04@sha256:…`) and `ARG`
  lines above each step (`ARG GH_KEY_FINGERPRINTS=…`, `ARG CLAUDE_VERSION=…`, `ARG CLAUDE_SHA256_AMD64=…`
  and so on). Recommended: one file, the existing image check reports a stale image after every refresh
  with no new code, and the template, this repo's rendered copy and `examples/csharp-angular` already move
  together under existing tests.
- (b) a separate pins file beside the Dockerfile (like `.sbx/claude-image`), copied into the build. Easier
  for a script to rewrite; adds a file to `templates/containers.manifest` (which #336 is also changing),
  needs the image check widened to hash it, and makes the build depend on its context holding the file.

**Answer:**
(a) the pins live in the Dockerfile itself: the digest on the `FROM` line and `ARG` lines above each step. ("Go with your picks", 2026-12-11: the engineer took the recommendation)

### Q4 — How is the refresh done at a release?

**Why it matters:** the acceptance criteria ask for a refresh step in `docs/release-checklist.md`. Five
values move (base digest, key fingerprints, two versions with their checksums), and a pin nobody refreshes
ends in a failed build or a base without security fixes. `tools/release.sh prepare` today touches only a
fixed list of files, needs no network and restores the tree when a step fails.
**Options:**
- (a) a new `tools/pins.sh` with `refresh` (asks the registry and the two vendors' manifests with `curl`,
  rewrites the pins in the template Dockerfile, prints old → new for each) and `check` (no network: every
  pin is present and well-formed, and the three Dockerfiles agree), plus a checklist step, placed before
  `prepare` in the release worktree: run `refresh`, read the diff, run `bash scripts/containers.sh --force`,
  commit. `prepare` stays as it is, and `check` runs in the shell suite. Recommended: the engineer reads
  what changed before it ships, and `prepare` keeps working offline.
- (b) as (a), and `prepare` also calls `pins.sh refresh` itself, so the step cannot be forgotten. `prepare`
  then needs the network and a release silently carries whatever the vendors served that minute.
- (c) no tool: the checklist lists the commands to run by hand for each pin.

A changed `gh` key fingerprint is never written by `refresh` without the engineer seeing it in any option:
it is the one pin where "new" may mean "replaced by someone else". Under (a) and (b), `refresh` prints the
new fingerprints and stops unless run with `--accept-key`.

**Answer:**
(a) a new `tools/pins.sh` with `refresh` and `check`, run as a checklist step before `prepare`; `prepare` stays offline; `refresh` stops on a changed `gh` key unless run with `--accept-key`. ("Go with your picks", 2026-12-11: the engineer took the recommendation)

### Q5 — How is "a build fails when a pin does not match" proved?

**Why it matters:** it is the second acceptance criterion, and this container has no Docker, so the shell
suite cannot build the image. The lock's host is `container`, so a real build is a task you run on your
own machine.
**Options:**
- (a) the checks are plain lines in the Dockerfile (`sha256sum -c`, `sha512sum -c`, a `gpg --show-keys`
  comparison), the shell suite tests the text (each download is followed by its check inside the same `RUN`,
  no `| bash` is left, `FROM` carries a digest), and one task marked `Runs on: the engineer's host` has you
  run the build once as it is and once per pin with a wrong value passed as `--build-arg`, each of which
  must fail (three short failing builds and one full one). Recommended: the criterion is about a build, and
  only a build proves it.
- (b) move download-and-check into a script that the Dockerfile copies in and runs, and test that script
  in the suite with a stub `curl`. Proves the failure paths without Docker; adds a file to the manifest and
  a `COPY` that every build context (local folder, git URL, exported folder) must satisfy, and still leaves
  the real build unproved.
- (c) both.

If (a) or (c): which shell do you type in on the host (bash, zsh, PowerShell, cmd)? The build commands are
written as single lines that pass through any of them; I ask so I can label one if it cannot be.

**Answer:**
(a) plain check lines in the Dockerfile, a suite test of the Dockerfile's text, and one task marked `Runs on: the engineer's host` for the real builds. Shell: no answer given, so the build commands are written as single neutral lines, and any command that cannot be neutral is asked about then. ("Go with your picks", 2026-12-11: the engineer took the recommendation)

### Q6 — Does `examples/csharp-angular` get its own downloads pinned here?

**Why it matters:** `tests/example.test.sh` holds the example's Dockerfile equal to the template outside
its toolchain section, so the example receives the four pins of this issue in any case. Inside its
toolchain section it has five more unchecked downloads (`dotnet-install.sh`, NodeSource's `setup_22.x`
piped into `bash`, Docker's apt key, kubectl from `stable.txt`, Playwright's Chrome). The issue names
`.devcontainer/Dockerfile` only.
**Options:**
- (a) not here: the example follows the template, and its own toolchain downloads go to a new issue
  through `/codeo:issue`. Recommended: each of the five needs its own pin and refresh, which would double
  this change.
- (b) not here and no issue: an example shows a toolchain, and a project copying it owns those lines. The
  example's README says so in one sentence.
- (c) pin them here.

**Answer:**
(a) not here: the example follows the template, and its own toolchain downloads go to a new issue through `/codeo:issue`. ("Go with your picks", 2026-12-11: the engineer took the recommendation)

## Notes

Calls I made, stated so you can overrule any of them in an answer:

- One pull request. The change is one Dockerfile (three copies), one tool, tests and three pages.
- The `gh` key check compares the full set of primary-key fingerprints in the downloaded keyring with the
  recorded set, and fails on a missing or an extra key. The keyring holds two keys today,
  `2C6106201985B60E6C7AC87323F3D4EA75716059` (expired 2026-09) and
  `7F38BBB59D064DBCB3D84D725612B36462313325`. The fingerprints are recorded, not the file's hash, as the
  issue asks.
- The base image is pinned as `ubuntu:26.04@sha256:<index digest>`: the tag stays for the reader, the digest
  is what Docker uses, and the multi-architecture index digest serves both `amd64` and `arm64`.
- Ubuntu's and GitHub's apt packages stay unpinned by version. apt checks their signatures (GitHub's against
  the key this change verifies), and `docs/installing.md` will say that they are signed and not pinned.
- Out of scope, as the issue says: `codeo update`'s `SHA256SUMS` check and the sandbox image.

What I read from the network on 2026-12-11, for the draft (the real values are taken again at implement):
`claude.ai/install.sh`, `antigravity.google/cli/install.sh`, both tools' manifests for `linux` on `amd64`
and `arm64`, and the `gh` keyring. Nothing was run.

Other workflows in flight (`inflight.sh`, 2026-12-11): #336 at plan, with a footprint that includes
`templates/containers.manifest`, `docs/troubleshooting.md` and `.devcontainer/README.md`; #338 at init with
no footprint yet. Under Q3 (a) and Q5 (a) this plan touches none of #336's files; Q3 (b) or Q5 (b) would add
a manifest entry and so an overlap question. The formal check runs once the footprint is drafted.

- 2026-12-11 — agy not run: unusable output (exit 14). The engineer went on to commit, push and implement without a retry.
- 2026-12-11 — the engineer approved the draft by asking for it to be committed and pushed, then `/codeo:implement`.
- `engineering:architecture` and `engineering:system-design` were not available; their structure (context, options, trade-offs, consequences) is applied in Q1-Q6 and the plan's Architecture and Review Focus.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-pin-image-downloads-344.md` |
| Shape | an executable plan under `docs/plans/` (no reference doc: the trust model is documented in `docs/installing.md`, which Task 6 rewrites) |
| Tasks | 6: base digest and `gh` key check; Claude Code and agy from pinned checksummed downloads; `tools/pins.sh check`; `tools/pins.sh refresh`; host build proofs (`Runs on: the engineer's host`); documentation, release-checklist step and changelog fragment |

**Decisions** (Q1-Q6, all "go with your picks"): (1) the two installer scripts are replaced by direct downloads of the pinned binary per architecture, each checked against a checksum in the Dockerfile; (2) pin `latest` at refresh time and leave Claude Code's and agy's self-update on, listed as unverified; (3) pins are `ARG` lines in the Dockerfile; (4) a new `tools/pins.sh` with `check` and `refresh`, run before `release.sh prepare` as its own commit, with a changed `gh` key needing `--accept-key`; (5) the build checks are plain lines in the Dockerfile, tested as text in the suite, and proved by builds on the engineer's host; (6) the example's own toolchain downloads are not pinned here.

**Options rejected:** running the vendors' scripts with a checksum on the script (leaves the bootstrap binary and the agy version unpinned); a separate pins file (adds a manifest entry and widens the image check); `prepare` calling `refresh` (needs the network and ships whatever was served that minute); a stub-`curl` script inside the Dockerfile (still leaves the real build unproved).

**Documentation the plan changes:** `docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md`, and `changelog.d/344.md`. No wiki module.

**Intake questions resolved:** none open at intake. **Issues filed:** none. A follow-up for the example's toolchain downloads (Q6 a) is promised for `/codeo:issue`; no number yet. agy did not run (exit 14, unusable output).

### Footprint

```
files:      templates/containers/.devcontainer/Dockerfile, .devcontainer/Dockerfile, examples/csharp-angular/.devcontainer/Dockerfile, tools/pins.sh, tests/pins.test.sh, tests/devcontainer.test.sh, tests/agy-image.test.sh, docs/installing.md, docs/container-templates.md, docs/release-checklist.md, changelog.d/344.md, docs/plans/2026-12-11-pin-image-downloads-344.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-11 — Q1-Q6 raised · cost: codeo 1.1.1 · 2m · fable-5-2 100k in + 877k cached / 13k out · time: model 2m10s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m20s · on linux-x86_64
- 2026-12-11 — Q1-Q6 answered ("go with your picks"); draft written to plan-draft.md and held at the review gate: agy not run (exit 14, unusable output); engineer to choose retry or go on without agy; engineering:architecture and system-design not installed, structure applied directly · cost: codeo 1.1.1 · 8m · sonnet-5-5 73k in + 3.3M cached / 49k out · time: model 5m54s · tools 2m23s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m17s · on linux-x86_64
- 2026-12-11 — planned: docs/plans/2026-12-11-pin-image-downloads-344.md · cost: codeo 1.1.1 · 14m · sonnet-5-5 77k in + 4.1M cached / 54k out · time: model 6m27s · tools 2m33s · network 0m00s · engineer 4m59s · idle 0m00s · wall 13m59s · on linux-x86_64

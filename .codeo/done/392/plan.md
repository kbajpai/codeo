# Issue #392 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/392 |
| Branch | `feat/392-pin-verify-toolchain-downloads-c` |
| Updated | 2026-12-19 |

## Where this stands

Round 1, Q1-Q6 answered (all option (a)) and the draft approved by the engineer. The plan is written to `docs/plans/2026-12-19-pin-example-toolchain-downloads-392.md` (unstaged, for review). Nothing is open.

## Questions

### Q1 — How far does `pins.sh check` reach into toolchain sections?

**Why it matters:** the acceptance criterion says `pins.sh check` "covers the example Dockerfile".
Today the download rules (every `curl` or `wget` followed by its check, none piped into a shell) stop
at the `# ---- Project toolchain` marker in all three Dockerfiles, so the example's five downloads are
never judged. The answer decides how `check_instructions` changes and which existing tests are
rewritten.
**Options:**
- (a) Judge the toolchain section in all three files: the exemption goes. The template's section is
  comments and codeo's own is one `apt-get install`, so both pass today. Recommended: it is the smaller
  change and the stricter rule, and `pins.sh` only ever reads codeo's own three files, so an adopting
  project's section is unaffected. `check_ignores_the_toolchain_section` becomes its opposite, and the
  Dockerfile's line 4 comment ("What you add there is yours to pin and check") stays true for a
  project's copy.
- (b) Judge it in the example only; the template's and codeo's own stay exempt.
- (c) Leave the lint alone and only require the example's new pins to be present and well formed.

**Answer:**
(a) Judge the toolchain section in all three Dockerfiles and remove the exemption.

### Q2 — Does `pins.sh refresh` move the example's new pins?

**Why it matters:** `refresh` reads the nine existing pins from their vendors at each release. The
example gains roughly eight to ten more (.NET, Node, Docker's key, kubectl, Playwright). Without
`refresh` they are moved by hand or go stale, and a stale SDK or kubectl pin in an example is the
thing people copy. With it, `refresh` gains one fetch function per vendor and its tests gain a stub
per vendor: about half of this change's size.
**Options:**
- (a) `refresh` moves them, each from its vendor's own listing, written to the example's Dockerfile
  only; the Docker key follows the `--accept-key` rule the `gh` key has. Recommended.
- (b) `check` only: the pins are set once here and moved by hand; `docs/release-checklist.md` gains
  the manual step.
- (c) `check` only here, and `refresh` for them is filed as its own issue.

**Answer:**
(a) Yes: pins.sh refresh moves the example's new pins from each vendor's listing, writing them to examples/csharp-angular/.devcontainer/Dockerfile only. Apply the --accept-key guard to both Docker's and NodeSource's apt keyring fingerprints, matching GH_APT_FINGERPRINTS.

### Q3 — .NET: fetch the pinned SDK archive directly, or keep `dotnet-install.sh`?

**Why it matters:** the script is unversioned (Microsoft edits it in place), and it then downloads
the newest 10.0 SDK itself, which nothing pins. The core Dockerfile's approach for Claude Code and
agy is to run no vendor installer: fetch the pinned artifact, check it, install it.
**Options:**
- (a) Drop the script. Pin the SDK version and one SHA512 per architecture (Microsoft publishes both
  in `release-metadata/10.0/releases.json`), fetch the `tar.gz`, check it, unpack it into
  `DOTNET_ROOT`. Recommended: the whole SDK is pinned and checked, and `refresh` has a listing to read.
- (b) Keep the script, verified against Microsoft's detached signature (`dotnet-install.sig`) with
  the signing key pinned by fingerprint, and pass it an exact `--version`. The script is then verified;
  whether it checks the archive it downloads is its own business, and `docs/installing.md` says so.
- (c) Keep the script pinned by a recorded SHA256. A build breaks whenever Microsoft edits the script.

**Answer:**
(a) Drop dotnet-install.sh. Pin the .NET 10 SDK version and one SHA512 per architecture from Microsoft's release-metadata/10.0/releases.json, fetch and verify the tar.gz, and unpack into DOTNET_ROOT.

### Q4 — Node: stay on NodeSource's apt repository, or take the official archive?

**Why it matters:** the issue names NodeSource, and `setup_22.x` piped into `bash` is the one line
the lint refuses outright. Either option removes the pipe; they differ in what ends up pinned.
**Options:**
- (a) Stay on NodeSource: fetch its apt key, compare its fingerprint with a pinned `ARG` as for `gh`,
  write the `sources.list.d` entry by hand, `apt-get install nodejs`. The key is pinned; the Node
  version floats within 22.x and `apt` checks the package signature, the same standing `gh` has.
  Recommended: it keeps the source the issue names and adds one pin.
- (b) Official archive from `nodejs.org`: pin the version and one SHA256 per architecture (from
  `SHASUMS256.txt`), fetch, check, unpack into `/usr/local`. The exact Node build is pinned; NodeSource
  goes, and there are three pins to refresh.

**Answer:**
(a) Stay on NodeSource's apt repository: pin its apt keyring by fingerprint in an ARG, verify it before installing, write the sources.list.d entry by hand, and apt-get install nodejs (removing setup_22.x | bash).

### Q5 — Playwright's Chromium: what is pinned, and what is listed as unverifiable?

**Why it matters:** `npx --yes playwright install --with-deps chromium` takes the newest `playwright`
package, which downloads a Chromium build from Playwright's CDN. Playwright publishes no checksum for
that browser archive and does not check one, so this is the download the issue's "or listed as
unverifiable" clause most likely means. `pins.sh` also cannot see it: the lint knows `curl` and
`wget`, not `npx`.
**Options:**
- (a) Pin the `playwright` package version in an `ARG` (`npx --yes playwright@${PLAYWRIGHT_VERSION}`),
  which fixes the Chromium build it fetches; `pins.sh check` requires the `ARG` and that the `npx` line
  uses it; `docs/installing.md` lists the browser archive, and the npm packages `npx` fetches, as
  downloaded and not verified, with the reason. Recommended.
- (b) As (a), plus a recorded SHA256 of the installed `chrome` binary per architecture, compared
  after the install (as the build does for the installed `claude`). It pins the result, but the
  checksum is one we record ourselves from a first download, and it needs an arm64 build to obtain.
- (c) Fetch the Chromium archive ourselves from the CDN URL with a recorded checksum and unpack it
  where Playwright expects it. Brittle: the URL scheme and directory layout are Playwright's internals.

**Answer:**
(a) Pin the playwright package version in an ARG (npx --yes playwright@${PLAYWRIGHT_VERSION}), require the ARG and its use in pins.sh check, and list Playwright's Chromium download and the npx npm fetch as unverifiable in docs/installing.md with the reason.

### Q6 — Is the example image built for real as part of this change?

**Why it matters:** the repository's tests never build the example (they use stub `dotnet`, `npm`
and `kubectl`), so the suites can prove the text of the Dockerfile and the lint, not that the pinned
image builds or that a wrong pin stops it. #344 closed that gap with a task you ran on your host.
This session cannot run Docker. Such a task would be marked `Runs on: the engineer's host` and be the
plan's last.
**Options:**
- (a) Yes: one build of the example's Dockerfile on your host, then one failing build per new pin
  with a wrong `--build-arg`, reported back as in #344. Recommended.
- (b) One successful build only.
- (c) No real build; the text tests are the proof, and the plan says so.

If (a) or (b): which shell do you type in on that host (bash, zsh, PowerShell, cmd)? Each command
will be a single `docker build …` line, which every shell passes through unchanged; the answer is
only needed if one turns out not to be.

**Answer:**
(a) Yes: one successful build of the example Dockerfile on my host, plus one failing build per new pin with a wrong --build-arg. Shell: bash (change to zsh if you plan to run the Docker builds on your Mac instead of your Ubuntu host).

## Notes

- 2026-12-19 — Vendor endpoints reachable from this container (HTTP 200): `dl.k8s.io/release/stable.txt`,
  .NET's `release-metadata/10.0/releases.json`, `nodejs.org/dist/latest-v22.x/SHASUMS256.txt`, Docker's
  apt key, `dot.net/v1/dotnet-install.sig`, the npm registry's `playwright/latest`. Pin values can be
  read here during `/codeo:implement`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-pin-example-toolchain-downloads-392.md` (unstaged, awaiting the engineer's review and commit) |
| Shape | A plan under `docs/plans/`, 11 tasks; no separate reference doc, the decisions table is inside it |
| Documentation moved | `docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md` (`.devcontainer/README.md` only if its example paragraph turns wrong); no wiki module |

**Decisions (Q1-Q6, all option a).** `pins.sh check` judges the toolchain section in all three Dockerfiles (Q1); `refresh` moves the example's nine new pins, writing the example only, with `--accept-key` guarding the Docker, NodeSource and gh key fingerprints (Q2); .NET is the pinned SDK archive with a SHA512 check, no `dotnet-install.sh` (Q3); Node stays on NodeSource with its apt key pinned by fingerprint (Q4); Playwright is pinned by package version, required and used by `check`, and its Chromium archive and the `npx` fetch are listed in `docs/installing.md` as unverified (Q5); one successful build and five wrong-pin builds on the engineer's host, bash (Q6).

**Options rejected.** Example-only or presence-only lint; hand-moved pins; verifying `dotnet-install.sh` by signature or hash; the `nodejs.org` archive; recording a Chromium checksum ourselves or fetching its archive from the CDN; text tests with no real build.

**Order.** Tasks 1-5 edit the Dockerfile, 6-7 extend `check`, 8-9 extend `refresh`, 10 is documentation, 11 (`Runs on: the engineer's host`) is last. No environment resource is configured, so no task needs a lease.

**Intake questions resolved.** None; `init` left nothing open. Optional skills: `engineering:architecture` was used; `engineering:system-design` was not needed (no new components or service boundaries).

### Footprint

```
files:      tools/pins.sh, tests/pins.test.sh, tests/example.test.sh, templates/containers/.devcontainer/Dockerfile, .devcontainer/Dockerfile, examples/csharp-angular/.devcontainer/Dockerfile, docs/installing.md, docs/container-templates.md, docs/release-checklist.md, .devcontainer/README.md, changelog.d/392.md, docs/plans/2026-12-19-pin-example-toolchain-downloads-392.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-19 — Q1-Q6 raised · cost: codeo 1.4.0 · 2m · fable-5-2 106k in + 776k cached / 10k out · time: model 1m39s · tools 0m02s · network 0m07s · engineer 0m00s · idle 0m00s · wall 1m48s · on linux-x86_64
- 2026-12-19 — Q1-Q6 answered, plan drafted at .codeo/392/plan-draft.md, awaiting approval · cost: codeo 1.4.0 · 20m · fable-5-2 111k in + 902k cached / 10k out · sonnet-5-5 148k in + 1.2M cached / 35k out · time: model 6m00s · tools 0m11s · network 0m10s · engineer 13m14s · idle 0m00s · wall 19m35s · on linux-x86_64
- 2026-12-19 — planned: docs/plans/2026-12-19-pin-example-toolchain-downloads-392.md · cost: codeo 1.4.0 · 22m · fable-5-2 111k in + 902k cached / 10k out · sonnet-5-5 168k in + 1.9M cached / 40k out · time: model 6m28s · tools 0m11s · network 0m17s · engineer 14m43s · idle 0m00s · wall 21m39s · on linux-x86_64

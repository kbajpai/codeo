# Pin and Verify the C#/Angular Example's Toolchain Downloads Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Each of the five downloads in `examples/csharp-angular/.devcontainer/Dockerfile`'s toolchain section is pinned and checked (or listed as unverifiable with its reason), `tools/pins.sh check` judges that section, and `tools/pins.sh refresh` moves the new pins at each release.

**Architecture:** The example follows the core Dockerfile's pattern (#344): a vendor installer is never run; each artifact is fetched, checked against a recorded checksum or key fingerprint, then used. The new pins are `ARG` lines inside the example's toolchain section only (the three files stay byte-equal outside it). `pins.sh check` stops exempting toolchain sections and gains a second, example-only list of required pins; `refresh` reads each from its vendor.

**Tech Stack:** Dockerfile, bash, `curl`, `jq`, `gpg`, `sha256sum`/`sha512sum`, `bash tests/run.sh`, `shellcheck`.

**Spec:** `.codeo/392/init.md` (`## Outcome`: the three acceptance criteria); `.codeo/392/plan.md` Q1-Q6 and their answers; `docs/plans/2026-12-11-pin-image-downloads-344.md` (the pattern being followed); `docs/installing.md` ("What is downloaded and not verified").

```mermaid
flowchart TD
  subgraph build [docker build of the example, every step fails on a mismatch]
    A[".NET: tar.gz, sha512sum -c, unpack"] --> B["NodeSource key: fingerprints compared, then apt"]
    B --> C["Playwright: npx playwright@PINNED install"]
    C --> D["Docker key: fingerprints compared, then apt"]
    D --> E["kubectl: binary, sha256sum -c, install"]
  end
  subgraph tools [tools/pins.sh]
    K["check: judges all three toolchain sections,<br/>requires the nine example pins, refuses unpinned npx"]
    R["refresh: reads each pin from its vendor,<br/>writes the example only; key changes need --accept-key"]
  end
  K -. "reads" .-> build
  R -. "rewrites the ARG lines" .-> build
```

## Global Constraints

- **Invariants.** None configured (`.invariants` unset): no check is made.
- **Environment.** None configured (`environment.resource` unset): no task carries `Needs lease:`, and everything the suite proves runs in this checkout. The exclusive resource `skill` is not touched (no path is under `skills/**` or `tests/*-skill.test.sh`), so the footprint lists `exclusive: none`. Task 11 is the one task that runs on the engineer's host and sits last.
- **Shell.** The lock's `host` is `container`, so Task 11 is marked `Runs on: the engineer's host`. Q6 answered `bash`; each command in it is one `docker build` line with no variable, substitution, single quote, glob, `&&` or `./` path, so none is labelled `Shell:`.
- **Proof form.** The suite `shell` has no `filter`; each task's proof is `bash tests/run.sh <pattern>` (runs only the test files whose name contains the pattern; exit status 0 is a pass). The whole `bash tests/run.sh` is the last step of Task 10. Tasks 1-5 add cases to `tests/example.test.sh` that fail first; the strong proof of those five Dockerfile edits is Task 6-7's lint, which fails the repository's own `check_passes_on_this_repository` case if any is wrong.
- **Three copies stay equal outside the toolchain section.** `tests/example.test.sh` (`the_dockerfile_extends_the_template_only_inside_its_section`) and `tests/containers.test.sh` hold the template, codeo's own and the example's Dockerfile byte-equal outside `# ---- Project toolchain` … `# ---- End project toolchain`. Every new `ARG` and `RUN` therefore goes inside the example's section; the one edit outside it (Task 6, the line-4 comment) is made identically in all three.
- **The template names no `dotnet|nodejs|npm|terraform|google-cloud|gcloud|postgresql|kubectl|docker.io|docker-ce` and no `python`** (`tests/devcontainer.test.sh`, `tests/containers.test.sh`), comments included: the Task 6 comment says none of them.
- **`ARG` names avoid `KEY`, `SECRET`, `TOKEN` and `PASSWORD`**: BuildKit warns `SecretsUsedInArgOrEnv` on them (#344 renamed `GH_KEY_FINGERPRINTS` for it). The new names end `_APT_FINGERPRINTS`, `_VERSION` or `_SHA<n>_<ARCH>`.
- **Plain bash** for `tools/pins.sh` and its tests (no Python), bash 4.3 or later, `shellcheck` clean.
- **The Dockerfile is a seed file** (`containers.sh` writes it only when absent): no managed file changes, no `containers.sh --stamp`, and a project that copied the example keeps its own lines. `docs/container-templates.md` already says so.
- **What a pin proves.** A recorded checksum or fingerprint was read from the vendor over TLS when an engineer ran `refresh`; it stops a rebuild from changing and does not show who published the bytes. `docs/installing.md` says so already; Task 10 extends the lists.
- **Out of scope** (the issue): the core `pins.sh` and Dockerfile gaps, filed separately.
- **Documentation moved:** `docs/installing.md` (Task 10), `docs/container-templates.md` (Task 10), `docs/release-checklist.md` (Task 10), `.devcontainer/README.md` only if its example paragraph (line 700) is made wrong, which Task 10 checks. No `wiki` module is configured (`modules` unset), so no wiki page changes.

### Decisions (Q1-Q6) and the options not taken

| Q | Decided | Rejected, and why |
|---|---|---|
| Q1 | `check` judges the toolchain section in all three files; the exemption goes. | Example-only (an adopter's copy of the template would carry a rule the template does not obey); presence-only (leaves the `curl \| bash` class unjudged). |
| Q2 | `refresh` moves the nine new pins, writing the example only; the Docker and NodeSource key fingerprints need `--accept-key` like `gh`'s. | By-hand pins (stale SDK and kubectl pins in an example people copy). |
| Q3 | No `dotnet-install.sh`: pin the SDK version and one SHA512 per architecture from Microsoft's `releases.json`; fetch, check, unpack. | Verifying the script by signature (the script then downloads the SDK itself, unchecked); pinning the script's own hash (breaks on every upstream edit). |
| Q4 | Stay on NodeSource's apt repository; pin its key by fingerprint. The Node version floats within 22.x, `apt` checks the package signatures. | The `nodejs.org` archive (three more pins; the issue names NodeSource). |
| Q5 | Pin `playwright` by version (`PLAYWRIGHT_VERSION`); `check` requires the pin and its use; Chromium's archive and the `npx` fetch are listed as unverifiable. | Recording a checksum of the installed browser (we would record it ourselves from a first download, and an arm64 build is needed); fetching the archive ourselves (Playwright's internals). |
| Q6 | One successful build on the engineer's host plus one failing build per new pin that can fail by checksum or fingerprint. | Text tests alone (the example has never been built by this repository's tests). |

**Pinned values (read 2026-12-19).** Tasks 1-5 write these; Task 11 re-reads each and says so when one moved.

- `DOTNET_SDK_VERSION=10.0.405`
- `DOTNET_SHA512_AMD64=04194d97c08e371b9a91fa0617ad23dc6b228d3f7c776201c01af1433d569f95f3f30c88c6617c3bbc70f54eb8b4c4333a8b02bdb3ec80fb684dce54e2a37da5` (`dotnet-sdk-10.0.405-linux-x64.tar.gz`)
- `DOTNET_SHA512_ARM64=edd11c67120c01ca567547f5eaf018fbff6dad7f3bf09b2528b81f4e52c99aec931be3a486552578b988937ef3fabf7a097e9d9fdc91473c79503ae3cee8d7bb` (`dotnet-sdk-10.0.405-linux-arm64.tar.gz`)
- `NODESOURCE_APT_FINGERPRINTS=6F71F525282841EEDAF851B42F59B5F99B1BE0B4` (armored key at `https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key`; repository `https://deb.nodesource.com/node_22.x`, suite `nodistro`, component `main`)
- `DOCKER_APT_FINGERPRINTS=9DC858229FC7DD38854AE2D88D81803C0EBFCD88` (armored key at `https://download.docker.com/linux/ubuntu/gpg`)
- `KUBECTL_VERSION=v1.38.0`; `KUBECTL_SHA256_AMD64=1926169e7cc6b4db41157ea544fb523ef2bf610602d2685839e5628fea9c6cdd`; `KUBECTL_SHA256_ARM64=221b7e17e75568a6b65f8c73e8c2db5392784c0083328b83e9c80e603817eee0` (`https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/<arch>/kubectl` and its `.sha256`)
- `PLAYWRIGHT_VERSION=1.66.1`

## Review Focus

- **A vendor republishes different bytes at the same version.** The build stops at that step with the tool's own mismatch line; `refresh` then reports `CHANGED under the same version`, which the engineer reads before accepting (Task 8 pins it for the three new checksums).
- **A key rotates (Docker, NodeSource).** Every rebuild fails with `<name> keyring: fingerprints are …, expected …` until `refresh --accept-key`. Task 9 pins the refusal without the flag and the write with it.
- **A moved key URL.** The Dockerfile and `refresh` each hold the key's URL; if they drift, `refresh` pins a key the build never fetches. Task 9's test asserts the two URLs are equal.
- **Ubuntu's own `nodejs` package outranks NodeSource's**, so `node` is not 22. Task 2 writes an apt preference for `deb.nodesource.com` and the RUN fails unless `node --version` starts with `v22`.
- **`arm64` is never built here.** `check` and `refresh` cover its checksums' format and source; Task 11 builds the host's own architecture only and names the other as a command for a host of that kind.
- **`npx` with no version** anywhere in the three files, or `PLAYWRIGHT_VERSION` declared and never used: Task 7 refuses both.
- **A new vendor check that cannot fail the build** (`|| true` after it, `!` before it): the existing `check_run` rules already refuse these; Task 6 pins that they now apply to the toolchain section.

---

## Task 1: .NET SDK — pinned archive, no installer script

**Files:**
- Modify: `examples/csharp-angular/.devcontainer/Dockerfile` (the .NET `RUN`, inside the toolchain section)
- Test: `tests/example.test.sh`

**Interfaces:**
- Produces: `ARG DOTNET_SDK_VERSION`, `ARG DOTNET_SHA512_AMD64`, `ARG DOTNET_SHA512_ARM64` (values above), in the section before the .NET `RUN`. Task 7 requires these names; Task 8 rewrites them.

- [ ] **Step 1: Write the failing test** `the_dotnet_sdk_is_pinned_and_checked` in `tests/example.test.sh`, and add its name to the list of cases at the bottom of the file. Assertions on `$ex/.devcontainer/Dockerfile`: no line contains `dotnet-install`; `^ARG DOTNET_SDK_VERSION=10\.0\.[0-9]+$` once; `^ARG DOTNET_SHA512_AMD64=[0-9a-f]{128}$` once and the same for `ARM64`; in the joined `RUN` that holds `builds.dotnet.microsoft.com/dotnet/Sdk/${DOTNET_SDK_VERSION}/` the text `sha512sum -c` comes after that URL and before `tar `.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh example`. Expected: exit non-zero, `FAIL` naming `dotnet-install`.
- [ ] **Step 3: Edit the .NET `RUN`.** Keep the `apt-get install libicu-dev zlib1g libssl-dev`, the `ln -s` and `dotnet --version` parts. Replace the script with: pick `x64` or `arm64` and the matching SHA512 by `dpkg --print-architecture` (the `case` shape of the Claude and agy `RUN`s, `*)` refusing other architectures), `curl -fsSL "https://builds.dotnet.microsoft.com/dotnet/Sdk/${DOTNET_SDK_VERSION}/dotnet-sdk-${DOTNET_SDK_VERSION}-linux-${arch}.tar.gz" -o /tmp/dotnet.tar.gz`, then **immediately** `echo "${sum}  /tmp/dotnet.tar.gz" | sha512sum -c -`, then `mkdir -p "${DOTNET_ROOT}" && tar -xzf /tmp/dotnet.tar.gz -C "${DOTNET_ROOT}"`, `rm -f /tmp/dotnet.tar.gz`. End with `[ "$(dotnet --version)" = "${DOTNET_SDK_VERSION}" ]` so the build fails when the installed SDK is not the pinned one. Update the comment above the `RUN` (it still says "from Microsoft's dotnet-install script").
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh example containers`. Expected: exit 0.
- [ ] **Step 5: Commit** `git add tests/example.test.sh examples/csharp-angular/.devcontainer/Dockerfile` — `feat(example): pin and check the .NET SDK archive (#392)`.

## Task 2: Node — NodeSource's apt key pinned by fingerprint

**Files:**
- Modify: `examples/csharp-angular/.devcontainer/Dockerfile` (the Node `RUN`)
- Test: `tests/example.test.sh`

**Interfaces:**
- Produces: `ARG NODESOURCE_APT_FINGERPRINTS` (value above). The fingerprint pipeline is the template's `gh` one, character for character (`gpg --show-keys --with-colons … | awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}' | LC_ALL=C sort -u | paste -sd,`), so `tests/pins.test.sh`'s awk comparison and `refresh`'s `key_fingerprints` stay the one definition.

- [ ] **Step 1: Write the failing test** `node_comes_from_nodesource_with_a_pinned_key`: no line contains `setup_22` or `| bash`; `^ARG NODESOURCE_APT_FINGERPRINTS=[0-9A-F]{40}$` once; the Node `RUN` contains, in this order, `curl`, `gpg --show-keys`, the text `nodesource keyring: fingerprints are`, `/etc/apt/keyrings/nodesource.asc`, `apt-get install` and `nodejs`.
- [ ] **Step 2: Run:** `bash tests/run.sh example`. Expected: exit non-zero naming `setup_22`.
- [ ] **Step 3: Rewrite the Node `RUN`** on the `gh` `RUN`'s model: fetch the armored key to `/tmp/nodesource.asc`, compute `fp`, compare to `${NODESOURCE_APT_FINGERPRINTS}` and `exit 1` with `nodesource keyring: fingerprints are ${fp}, expected ${NODESOURCE_APT_FINGERPRINTS}`, `install -m 0644` it to `/etc/apt/keyrings/nodesource.asc` (armored, so the `.asc` name is required), write `/etc/apt/sources.list.d/nodesource.list` as `deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/nodesource.asc] https://deb.nodesource.com/node_22.x nodistro main`, write `/etc/apt/preferences.d/nodejs` giving `Package: nodejs`, `Pin: origin deb.nodesource.com`, `Pin-Priority: 600` (Ubuntu's own package must not win), `apt-get update`, `apt-get install -y --no-install-recommends nodejs`, `rm -rf /var/lib/apt/lists/*`, and `[ "$(node --version | cut -d. -f1)" = v22 ]`.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh example containers`. Expected: exit 0.
- [ ] **Step 5: Commit** — `feat(example): install Node from NodeSource with its apt key pinned (#392)`.

## Task 3: Docker CLI — Docker's apt key pinned by fingerprint

**Files:**
- Modify: `examples/csharp-angular/.devcontainer/Dockerfile` (the Docker CLI `RUN`)
- Test: `tests/example.test.sh`

**Interfaces:**
- Produces: `ARG DOCKER_APT_FINGERPRINTS` (value above).

- [ ] **Step 1: Write the failing test** `the_docker_apt_key_is_pinned_by_fingerprint`: `^ARG DOCKER_APT_FINGERPRINTS=[0-9A-F]{40}$` once; the Docker `RUN` has `gpg --show-keys` after the key's `curl` and before `/etc/apt/keyrings/docker.asc` is installed, and holds the text `docker keyring: fingerprints are`.
- [ ] **Step 2: Run:** `bash tests/run.sh example`. Expected: exit non-zero.
- [ ] **Step 3: Edit the Docker `RUN`** exactly as Task 2 does for NodeSource: key fetched to `/tmp/docker.asc`, fingerprints compared, then `install -m 0644 /tmp/docker.asc /etc/apt/keyrings/docker.asc` (replacing the direct `-o /etc/apt/keyrings/docker.asc` and its `chmod`), the rest of the `RUN` unchanged.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh example containers`. Expected: exit 0.
- [ ] **Step 5: Commit** — `feat(example): pin Docker's apt key by fingerprint (#392)`.

## Task 4: kubectl — pinned version and checksum

**Files:**
- Modify: `examples/csharp-angular/.devcontainer/Dockerfile` (the kubectl `RUN`)
- Test: `tests/example.test.sh`

**Interfaces:**
- Produces: `ARG KUBECTL_VERSION`, `ARG KUBECTL_SHA256_AMD64`, `ARG KUBECTL_SHA256_ARM64`.

- [ ] **Step 1: Write the failing test** `kubectl_is_pinned_and_checked`: no line contains `stable.txt`; `^ARG KUBECTL_VERSION=v[0-9]+\.[0-9]+\.[0-9]+$` once; two `^ARG KUBECTL_SHA256_(AMD64|ARM64)=[0-9a-f]{64}$` lines; in the kubectl `RUN`, `sha256sum -c` comes after the `curl` and before `chmod` or `install`.
- [ ] **Step 2: Run:** `bash tests/run.sh example`. Expected: exit non-zero naming `stable.txt`.
- [ ] **Step 3: Edit the `RUN`:** the `case` on `dpkg --print-architecture` (amd64 → `KUBECTL_SHA256_AMD64`, arm64 → `ARM64`, else refuse), `curl -fsSL "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/$(dpkg --print-architecture)/kubectl" -o /tmp/kubectl`, `echo "${sum}  /tmp/kubectl" | sha256sum -c -`, `install -m 0755 /tmp/kubectl /usr/local/bin/kubectl`, `rm -f /tmp/kubectl`, `kubectl version --client`.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh example containers`. Expected: exit 0.
- [ ] **Step 5: Commit** — `feat(example): pin and check kubectl (#392)`.

## Task 5: Playwright — pinned package version

**Files:**
- Modify: `examples/csharp-angular/.devcontainer/Dockerfile` (the Chromium `RUN`)
- Test: `tests/example.test.sh`

**Interfaces:**
- Produces: `ARG PLAYWRIGHT_VERSION`; the `RUN` calls `npx --yes playwright@${PLAYWRIGHT_VERSION} install --with-deps chromium`. Task 7's lint requires exactly this form.

- [ ] **Step 1: Write the failing test** `playwright_is_pinned_by_version`: `^ARG PLAYWRIGHT_VERSION=[0-9]+\.[0-9]+\.[0-9]+$` once; the file contains `npx --yes playwright@${PLAYWRIGHT_VERSION} install`; no line contains `npx --yes playwright install`.
- [ ] **Step 2: Run:** `bash tests/run.sh example`. Expected: exit non-zero.
- [ ] **Step 3: Edit the `RUN`** to the pinned form; add a comment line saying the pin fixes which Chromium build Playwright downloads, that the archive itself is not checked (Playwright publishes no checksum) and that `docs/installing.md` lists it as unverified.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh example containers devcontainer`. Expected: exit 0.
- [ ] **Step 5: Commit** — `feat(example): pin the Playwright package version (#392)`.

## Task 6: `pins.sh check` judges the toolchain section (Q1 a)

**Files:**
- Modify: `tools/pins.sh` (`check_instructions`; the header comment), `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/Dockerfile`, `examples/csharp-angular/.devcontainer/Dockerfile` (line 4, identically)
- Test: `tests/pins.test.sh`

**Interfaces:**
- Produces: `check_instructions` runs `check_run` and `check_add` on every `RUN` and `ADD` in the file, section or not. The section markers stay: the section's start and end are still tracked, so a missing `# ---- End project toolchain` is still a fault (message reworded; the test keeps asserting the substring `End project toolchain`).

- [ ] **Step 1: Write the failing tests.** Replace `check_ignores_the_toolchain_section` with `check_judges_the_toolchain_section`: for each of the three files, add inside the section `RUN curl -fsSL https://example.test/x -o /tmp/x` and expect status 1 and one line holding the file's path and `line `; then add `RUN curl -fsSL https://example.test/i.sh | bash` inside and expect `pipes curl or wget into a shell`; then, with a checked download (`curl … -o /tmp/x && echo "<64 hex>  /tmp/x" | sha256sum -c -`) inside, expect status 0 and empty output. In the header-words loop (`for word in 'bash 4.3' …`) add the word `toolchain`.
- [ ] **Step 2: Run:** `bash tests/run.sh pins`. Expected: exit non-zero; `check_judges_the_toolchain_section` fails (status 0 where 1 was wanted). The lint does not judge the section yet, so `check_passes_on_this_repository` is still green here; it is Step 5 that proves Tasks 1-5, and a fault printed there names the Dockerfile line to send back.
- [ ] **Step 3: Remove the exemption** (`[[ $in_section -eq 0 ]] || continue` in `check_instructions`); reword the missing-end message so it no longer says "nothing below its start is checked"; rewrite the header comment's "and, outside the Project toolchain section only:" to say the rules apply to every `RUN` and `ADD`, toolchain section included.
- [ ] **Step 4: Reword line 4 of the three Dockerfiles, identically**, to say every download in the file, the toolchain section included, is pinned and checked in codeo's own three files, except what `claude install` and `agy install` fetch themselves, and that what an adopting project adds to its own section is its own to pin and check. The sentence names none of `dotnet`, `nodejs`, `npm`, `kubectl`, `docker.io`, `docker-ce`, `python`.
- [ ] **Step 5: Prove it.** Run: `bash tests/run.sh pins example containers image-verify devcontainer agy-image`. Expected: exit 0. Then `bash tools/pins.sh check`. Expected: no output, exit 0.
- [ ] **Step 6: Commit** — `feat(pins): check judges the toolchain section too (#392)`.

## Task 7: `pins.sh check` requires the example's pins and refuses an unpinned `npx` (Q5 a)

**Files:**
- Modify: `tools/pins.sh`
- Test: `tests/pins.test.sh`

**Interfaces:**
- Consumes: Tasks 1-5's `ARG` names.
- Produces in `tools/pins.sh`:
  - `readonly EXAMPLE_PIN_NAMES=(DOTNET_SDK_VERSION DOTNET_SHA512_AMD64 DOTNET_SHA512_ARM64 NODESOURCE_APT_FINGERPRINTS DOCKER_APT_FINGERPRINTS KUBECTL_VERSION KUBECTL_SHA256_AMD64 KUBECTL_SHA256_ARM64 PLAYWRIGHT_VERSION)`; Tasks 8-9 loop over it.
  - `example_file()` printing `examples/csharp-angular/.devcontainer/Dockerfile`.
  - `pin_ok` accepts the nine: `DOTNET_SDK_VERSION` and `PLAYWRIGHT_VERSION` `^[0-9]+\.[0-9]+\.[0-9]+$`; `DOTNET_SHA512_*` 128 hex; `KUBECTL_VERSION` `^v[0-9]+\.[0-9]+\.[0-9]+$`; `KUBECTL_SHA256_*` 64 hex; the two `*_APT_FINGERPRINTS` by the `GH_APT_FINGERPRINTS` rule (sorted, comma-separated, 40 upper-case hex each).
  - Fault lines (tests assert these substrings): `<NAME>: want exactly one ARG <NAME>= line`, `<NAME>: malformed value [<v>]`, `<NAME> is never used (no \${<NAME>})`, and `line <n>: npx runs <word> with no pinned version (use npx --yes <package>@<x.y.z or \${NAME}>)`.

- [ ] **Step 1: Write the failing tests** in `tests/pins.test.sh`: `check_names_each_missing_example_pin` and `check_names_a_malformed_example_pin` (both over the nine names, on the example only, as the existing nine-pin cases are on the template); `check_refuses_an_example_pin_that_is_never_used` (delete the one `${DOTNET_SDK_VERSION}` use, expect the `never used` line); `check_refuses_an_unpinned_npx` (add `RUN npx --yes playwright install chromium` inside the section of each of the three files; expect the `npx runs playwright` line; and `npx --yes playwright@1.2.3 install` passes); `check_requires_the_playwright_run_to_use_the_pin` (replace `${PLAYWRIGHT_VERSION}` with `1.2.3` in the example's `npx` line: expect a fault naming `PLAYWRIGHT_VERSION`). Extend `pin_names`' sibling array in the test with the nine example names.
- [ ] **Step 2: Run:** `bash tests/run.sh pins`. Expected: exit non-zero, the five new cases failing.
- [ ] **Step 3: Implement** the list, `example_file`, the `pin_ok` arms and, in `check`, a second loop over `EXAMPLE_PIN_NAMES` for the example file only (present once, well formed, `${NAME}` used elsewhere in the file) beside the existing nine-pin loop; in `check_run` the `npx` rule: for each stage whose command word is `npx` (path-qualified or not), skip its `-`options, and fault when the first word has no `@<x.y.z>` or `@${NAME}` suffix. `PLAYWRIGHT_VERSION`'s use is the `npx` rule plus the "used" rule, so no Playwright-specific code is needed.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh pins` and `shellcheck tools/pins.sh tests/pins.test.sh`. Expected: exit 0 and no shellcheck output; `bash tools/pins.sh check` prints nothing.
- [ ] **Step 5: Commit** — `feat(pins): check requires the example's pins and refuses an unpinned npx (#392)`.

## Task 8: `pins.sh refresh` — the version-and-checksum pins (Q2 a)

**Files:**
- Modify: `tools/pins.sh`
- Test: `tests/pins.test.sh`

**Interfaces:**
- Consumes: `EXAMPLE_PIN_NAMES`, `example_file` (Task 7); `get`, `NEW`, `stage_file`, `DIFFERS`, `LINE` (existing).
- Produces: `fetch_dotnet`, `fetch_kubectl`, `fetch_playwright`, each returning 1 after one `pins:` line, filling `NEW[...]`. The example's rewritten lines come out of the same `refresh` loop as the nine existing pins; the printed lines are `pins: <NAME> unchanged` or `pins: <NAME> <old> -> <new>` (with `CHANGED under the same version` when `DOTNET_SHA512_*` or `KUBECTL_SHA256_*` moved under an unmoved `DOTNET_SDK_VERSION` or `KUBECTL_VERSION`).
  - `fetch_dotnet`: channel = the example's current `DOTNET_SDK_VERSION` without its last component (`10.0`); reads `https://builds.dotnet.microsoft.com/dotnet/release-metadata/<channel>/releases.json`, takes `."latest-sdk"`, finds the release whose SDK has that version, and reads the `linux-x64` and `linux-arm64` `.tar.gz` entries' `hash`; refuses (one `pins:` line) when an entry's `url` is not `https://builds.dotnet.microsoft.com/dotnet/Sdk/<version>/dotnet-sdk-<version>-linux-<x64|arm64>.tar.gz`, because the Dockerfile builds that URL itself.
  - `fetch_kubectl`: `https://dl.k8s.io/release/stable.txt` (must match `^v[0-9]+\.[0-9]+\.[0-9]+$`), then `…/<version>/bin/linux/<amd64|arm64>/kubectl.sha256` (must be 64 hex).
  - `fetch_playwright`: `https://registry.npmjs.org/playwright/latest`, `.version`.

- [ ] **Step 1: Write the failing tests.** Extend `make_fixtures` with the vendor answers above (fixture file names by the existing `fixture_name`), and add: `refresh_moves_the_example_version_and_checksum_pins` (the seven pins in the example change to the fixtures' values, the other two files are byte-identical to before, `check` passes afterwards, each pin prints a `->` line), `refresh_notes_a_new_dotnet_or_kubectl_checksum_under_the_same_version`, `refresh_refuses_a_dotnet_url_the_dockerfile_does_not_build`, `refresh_refuses_a_kubectl_checksum_that_is_not_64_hex`, `refresh_writes_nothing_when_a_new_vendor_fetch_fails` (delete one new fixture; tree checksum unchanged, status 1), and update `refresh_rewrites_every_pin_in_all_three_files` and `refresh_twice_reports_unchanged` so they expect the new lines.
- [ ] **Step 2: Run:** `bash tests/run.sh pins`. Expected: exit non-zero (the new cases fail).
- [ ] **Step 3: Implement** the three fetch functions; call them in `refresh` after `fetch_gh_key`, before anything is written; extend the "every file's value of every pin" loop with a second pass over `EXAMPLE_PIN_NAMES` against the example file only (a missing or doubled `ARG` line stops the run before a write, as for the nine); extend the `companion` `case`.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh pins` and `shellcheck tools/pins.sh tests/pins.test.sh`. Expected: exit 0, no shellcheck output.
- [ ] **Step 5: Commit** — `feat(pins): refresh moves the example's version and checksum pins (#392)`.

## Task 9: `pins.sh refresh` — the two apt keys and the `--accept-key` guard (Q2 a)

**Files:**
- Modify: `tools/pins.sh`
- Test: `tests/pins.test.sh`

**Interfaces:**
- Produces: `fetch_apt_key <NAME> <url>` (one function, three callers: the existing `fetch_gh_key` keeps its name and its `gh` URL; new calls for `DOCKER_APT_FINGERPRINTS` with `https://download.docker.com/linux/ubuntu/gpg` and `NODESOURCE_APT_FINGERPRINTS` with `https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key`). The guard stops with exit 1, writes nothing and prints `pins: the <NAME> changed; read it, then run refresh --accept-key` when any `*_APT_FINGERPRINTS` line changes and `--accept-key` is absent.

- [ ] **Step 1: Write the failing tests.** `refresh_stops_on_a_changed_docker_or_nodesource_key_set_without_accept_key` (one case per name: status 1, tree unchanged, the message names the pin and `--accept-key`), `refresh_writes_a_changed_docker_and_nodesource_key_set_with_accept_key`, `refresh_reports_a_second_key_change_even_when_gh_is_unchanged`, and `the_dockerfile_and_refresh_fetch_each_key_from_the_same_url` (grep the example's Dockerfile for the two URLs and `tools/pins.sh` for the same two strings). Fixtures for the two keys are `gpg --export` files like `key_a`.
- [ ] **Step 2: Run:** `bash tests/run.sh pins`. Expected: exit non-zero.
- [ ] **Step 3: Implement** `fetch_apt_key` (the existing `fetch_gh_key` body, parameterised) and replace the `GH_APT_FINGERPRINTS`-only guard in `refresh` with a loop over the three `*_APT_FINGERPRINTS` names.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh pins` and `shellcheck tools/pins.sh tests/pins.test.sh`. Expected: exit 0, no shellcheck output.
- [ ] **Step 5: Commit** — `feat(pins): refresh guards the Docker and NodeSource apt keys like gh's (#392)`.

## Task 10: Documentation and the changelog fragment

**Files:**
- Modify: `docs/installing.md`, `docs/container-templates.md`, `docs/release-checklist.md`, `tools/pins.sh` (header lines for the example's pins, if Tasks 7-9 left any stale), `.devcontainer/README.md` (only if line 700 is now wrong)
- Create: `changelog.d/392.md`
- Test: `tests/pins.test.sh`

What each page must say afterwards:

- `docs/installing.md`, "What is downloaded and not verified": **table**: the `apt` packages row also names Docker's and NodeSource's repositories (signature-checked, versions not pinned); new row *Playwright's Chromium and its `npx` packages* (the example's image build; the `playwright` package is pinned by `PLAYWRIGHT_VERSION`, which fixes the browser build it downloads, but Playwright publishes no checksum for the archive and codeo records none, and the npm packages `npx` fetches are not checked beyond npm's own integrity data from the same registry); the pinned-checksums row also names the .NET and kubectl checksums. **"What is pinned"**: one bullet each for the .NET SDK (version and SHA512 per architecture, from Microsoft's release metadata), kubectl (version and SHA256 per architecture), the NodeSource and Docker apt keys (by fingerprint, as `gh`'s), and Playwright (by package version). **"The nine values …"**: the paragraph says the nine are in all three Dockerfiles and the example holds nine more, and that the example's toolchain no longer runs `dotnet-install.sh` or `setup_22.x`. **Diagram**: a second Mermaid `flowchart TD` for the example's five steps, as in this plan's diagram. The `gh`-rotation sentence says `--accept-key` now covers three keys.
- `docs/container-templates.md`, "The C# + Angular example": the Dockerfile bullet says its downloads are pinned and checked and `tools/pins.sh check` judges them; the "has not been built by this repository's tests" sentence stays true and gains one clause saying the engineer built it on their host for #392 (Task 11 records how).
- `docs/release-checklist.md` (the refresh step, lines 101-116): the paragraph says `refresh` also reads the example's nine pins, that a `CHANGED under the same version` line on a .NET or kubectl checksum is read twice, and that a changed Docker or NodeSource key needs `--accept-key` and the engineer's say, like `gh`'s.
- `changelog.d/392.md`: the three header lines of `changelog.d/489.md` (`Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`), a blank line, then one bullet ending `(#392)`.

- [ ] **Step 1: Write the failing test** `installing_md_names_every_pin` in `tests/pins.test.sh`: each of the eighteen pin names (the nine in `pin_names` and the nine in the example list) appears in `docs/installing.md`; and `docs/installing.md` contains `Chromium` in a row that also holds `not` and `checksum`.
- [ ] **Step 2: Run:** `bash tests/run.sh pins`. Expected: exit non-zero naming the first missing pin.
- [ ] **Step 3: Write the three pages** as above, plus the fragment.
- [ ] **Step 4: Prove it.** Run: `bash tests/run.sh pins links env-docs`. Expected: exit 0 (every link resolves). Then the whole suite: `bash tests/run.sh`. Expected: exit 0.
- [ ] **Step 5: Commit** — `docs: the example's pinned downloads, the unverified Chromium, the refresh step (#392)`.

## Task 11: Build the example on the engineer's host

Runs on: the engineer's host

**Files:** none changed unless a build fails; a failure sends the plan back to the task that owns the line (`Dockerfile` edits: Tasks 1-5).

The branch must be pushed first. Each command is one line; the build context is the branch's remote subdirectory, as in #344, so nothing needs cloning on the host. `<branch>` is `feat/392-pin-verify-toolchain-downloads-c`. The host's architecture is assumed `amd64` (the `_ARM64` pins are covered by `check` and `refresh` only); on an `arm64` host swap `AMD64` for `ARM64` in the pin names below.

- [ ] **Step 1: The good build.** Run: `docker build --progress=plain --no-cache "https://github.com/kbajpai/codeo.git#feat/392-pin-verify-toolchain-downloads-c:examples/csharp-angular/.devcontainer"`. Expected: the build finishes; no `SecretsUsedInArgOrEnv` warning; the output holds the `dotnet --version` result `10.0.405`, `node --version` starting `v22`, `kubectl version --client` printing `v1.38.0`, and the Playwright install finishing.
- [ ] **Step 2: Five failing builds**, each the same command with one added `--build-arg`, each expected to fail at its own step and to print the line shown (record each step's `N of M`):
  1. `--build-arg DOTNET_SHA512_AMD64=` followed by 128 zeros — `sha512sum: WARNING: 1 computed checksum did NOT match`, before `tar`.
  2. `--build-arg NODESOURCE_APT_FINGERPRINTS=0000000000000000000000000000000000000000` — `nodesource keyring: fingerprints are 6F71F5…, expected 0000…`, exit 1, before the key is installed.
  3. `--build-arg DOCKER_APT_FINGERPRINTS=0000000000000000000000000000000000000000` — `docker keyring: fingerprints are 9DC858…, expected 0000…`.
  4. `--build-arg KUBECTL_SHA256_AMD64=` followed by 64 zeros — `sha256sum: WARNING: 1 computed checksum did NOT match`, before `install`.
  5. `--build-arg PLAYWRIGHT_VERSION=0.0.1` — npm's `No matching version found for playwright@0.0.1` (this is a missing version, not a checksum: the line shows the pin is used, not that bytes were verified).
- [ ] **Step 3: Report back** into `.codeo/392/implement.md`'s notes: each command's outcome, the `docker build` step numbers, whether any pinned value in the table above had moved (re-read from the vendor, and corrected in the Dockerfile by `bash tools/pins.sh refresh` when so), and the `SecretsUsedInArgOrEnv` answer. Then commit the note with the dossier. Expected: the six outcomes recorded; a failure of the good build or a passing wrong-pin build is a defect to send back, not to record and move on.

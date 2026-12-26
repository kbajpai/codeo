# Development image: Ubuntu with git, jq, gh and Claude Code, running as the non-root user dev. It is
# stack-neutral on purpose: no language runtimes, SDKs or cloud CLIs. Add yours in the "Project toolchain"
# section below, and nowhere else, so an update of this template stays a small diff.
# Every download in this file, the "Project toolchain" section included, is pinned and checked, except what claude install and agy install fetch themselves, and what a toolchain installer such as npx fetches itself (apt packages are signature-checked, not version-pinned): the pins are the ARG lines (UBUNTU_DIGEST, GH_APT_FINGERPRINTS, ...). In your own project, what you add to your section is yours to pin and check.
# Overriding one with --build-arg is only for proving that a build fails when a pin is wrong; never to move a pin.
# To move a pin, change the ARG line itself.
ARG UBUNTU_DIGEST=sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd
FROM ubuntu:26.04@${UBUNTU_DIGEST}

ARG USERNAME=dev
ARG USER_UID=1000

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl git gnupg jq less locales openssh-client \
    && locale-gen en_US.UTF-8 \
    && rm -rf /var/lib/apt/lists/*

# gh comes from GitHub's own apt repository; Ubuntu's package lags behind.
ARG GH_APT_FINGERPRINTS=2C6106201985B60E6C7AC87323F3D4EA75716059,7F38BBB59D064DBCB3D84D725612B36462313325
RUN install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /tmp/gh-keyring.gpg \
    && fp="$(gpg --show-keys --with-colons /tmp/gh-keyring.gpg | awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}' | LC_ALL=C sort -u | paste -sd,)" \
    && { [ "$fp" = "${GH_APT_FINGERPRINTS}" ] || { echo "gh keyring: fingerprints are ${fp}, expected ${GH_APT_FINGERPRINTS}" >&2; exit 1; }; } \
    && install -m 0644 /tmp/gh-keyring.gpg /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && rm -f /tmp/gh-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

# Ubuntu 26.04 ships a user named ubuntu that holds UID 1000; remove it so dev can have that UID.
# The gh, git and gemini directories are created here, owned by dev, so an empty named volume mounted over any of them takes dev's
# ownership. Passwordless sudo is intentionally absent: codeo-container.sh adjusts volume ownership from the host via docker exec -u root.
RUN userdel -r ubuntu \
    && useradd --uid "${USER_UID}" --create-home --shell /bin/bash "${USERNAME}" \
    && install -d -o "${USERNAME}" -g "${USERNAME}" /home/${USERNAME}/.config /home/${USERNAME}/.config/gh /home/${USERNAME}/.config/git /home/${USERNAME}/.claude /home/${USERNAME}/.gemini

# ---- Project toolchain (yours) -------------------------------------------------------------------
# Runs as root, before the dev user takes over. A C# backend, an Angular frontend and Kubernetes manifests:
# .NET 10 SDK, Node 22, Playwright's Chromium (for ng test; it has amd64 and arm64 builds), the Docker CLI
# (no engine, no socket) and kubectl.

# .NET SDK from Microsoft's release archive, system-wide, with the native libraries it needs. No installer script runs: the
# archive is pinned by version and checked against the SHA512 Microsoft lists in release-metadata/10.0/releases.json.
ARG DOTNET_SDK_VERSION=10.0.405
ARG DOTNET_SHA512_AMD64=04194d97c08e371b9a91fa0617ad23dc6b228d3f7c776201c01af1433d569f95f3f30c88c6617c3bbc70f54eb8b4c4333a8b02bdb3ec80fb684dce54e2a37da5
ARG DOTNET_SHA512_ARM64=edd11c67120c01ca567547f5eaf018fbff6dad7f3bf09b2528b81f4e52c99aec931be3a486552578b988937ef3fabf7a097e9d9fdc91473c79503ae3cee8d7bb
ENV DOTNET_ROOT=/usr/share/dotnet \
    DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1
RUN apt-get update \
    && apt-get install -y --no-install-recommends libicu-dev zlib1g libssl-dev \
    && rm -rf /var/lib/apt/lists/* \
    && case "$(dpkg --print-architecture)" in \
        amd64) arch=x64; sum="${DOTNET_SHA512_AMD64}" ;; \
        arm64) arch=arm64; sum="${DOTNET_SHA512_ARM64}" ;; \
        *) echo "no pinned .NET SDK for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://builds.dotnet.microsoft.com/dotnet/Sdk/${DOTNET_SDK_VERSION}/dotnet-sdk-${DOTNET_SDK_VERSION}-linux-${arch}.tar.gz" -o /tmp/dotnet.tar.gz \
    && echo "${sum}  /tmp/dotnet.tar.gz" | sha512sum -c - \
    && mkdir -p "${DOTNET_ROOT}" \
    && tar -xzf /tmp/dotnet.tar.gz -C "${DOTNET_ROOT}" \
    && rm -f /tmp/dotnet.tar.gz \
    && ln -s "${DOTNET_ROOT}/dotnet" /usr/local/bin/dotnet \
    && [ "$(dotnet --version)" = "${DOTNET_SDK_VERSION}" ]

# Node 22 LTS from NodeSource's apt repository, its signing key pinned by fingerprint.
ARG NODESOURCE_APT_FINGERPRINTS=6F71F525282841EEDAF851B42F59B5F99B1BE0B4
RUN install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key -o /tmp/nodesource.asc \
    && fp="$(gpg --show-keys --with-colons /tmp/nodesource.asc | awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}' | LC_ALL=C sort -u | paste -sd,)" \
    && { [ "$fp" = "${NODESOURCE_APT_FINGERPRINTS}" ] || { echo "nodesource keyring: fingerprints are ${fp}, expected ${NODESOURCE_APT_FINGERPRINTS}" >&2; exit 1; }; } \
    && install -m 0644 /tmp/nodesource.asc /etc/apt/keyrings/nodesource.asc \
    && rm -f /tmp/nodesource.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/nodesource.asc] https://deb.nodesource.com/node_22.x nodistro main" \
        > /etc/apt/sources.list.d/nodesource.list \
    && printf 'Package: nodejs\nPin: origin deb.nodesource.com\nPin-Priority: 600\n' > /etc/apt/preferences.d/nodejs \
    && apt-get update \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && [ "$(node --version | cut -d. -f1)" = v22 ]

# Headless Chromium for the Angular tests: Ubuntu's chromium package is a snap and Google Chrome has no
# arm64 build, so use Playwright's, installed with its system libraries into a shared path. The pinned package
# version fixes which Chromium build Playwright downloads; the archive itself is not checked, because Playwright
# publishes no checksum (docs/installing.md lists it as unverified).
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/playwright
ARG PLAYWRIGHT_VERSION=1.66.1
RUN npx --yes playwright@${PLAYWRIGHT_VERSION} install --with-deps chromium \
    && chmod -R a+rX "${PLAYWRIGHT_BROWSERS_PATH}" \
    && ln -s "$(find "${PLAYWRIGHT_BROWSERS_PATH}" -type f -path '*chromium-*' \( -name chrome -o -name headless_shell \) | head -n 1)" /usr/local/bin/chromium \
    && printf '#!/bin/sh\nexec /usr/local/bin/chromium --no-sandbox "$@"\n' >/usr/local/bin/chromium-nosandbox \
    && chmod 0755 /usr/local/bin/chromium-nosandbox \
    && rm -rf /var/lib/apt/lists/* /root/.npm
# The wrapper adds --no-sandbox, which Chromium needs in a container; Karma's stock ChromeHeadless uses it.
ENV CHROME_BIN=/usr/local/bin/chromium-nosandbox

# The Docker CLI only, from Docker's apt repository: no engine, and no socket is mounted.
ARG DOCKER_APT_FINGERPRINTS=9DC858229FC7DD38854AE2D88D81803C0EBFCD88
RUN curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /tmp/docker.asc \
    && fp="$(gpg --show-keys --with-colons /tmp/docker.asc | awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}' | LC_ALL=C sort -u | paste -sd,)" \
    && { [ "$fp" = "${DOCKER_APT_FINGERPRINTS}" ] || { echo "docker keyring: fingerprints are ${fp}, expected ${DOCKER_APT_FINGERPRINTS}" >&2; exit 1; }; } \
    && install -m 0644 /tmp/docker.asc /etc/apt/keyrings/docker.asc \
    && rm -f /tmp/docker.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" \
        > /etc/apt/sources.list.d/docker.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends docker-ce-cli docker-buildx-plugin docker-compose-plugin \
    && rm -rf /var/lib/apt/lists/*

# kubectl from the official release, pinned by version and checked against its recorded SHA-256.
ARG KUBECTL_VERSION=v1.38.0
ARG KUBECTL_SHA256_AMD64=1926169e7cc6b4db41157ea544fb523ef2bf610602d2685839e5628fea9c6cdd
ARG KUBECTL_SHA256_ARM64=221b7e17e75568a6b65f8c73e8c2db5392784c0083328b83e9c80e603817eee0
RUN case "$(dpkg --print-architecture)" in \
        amd64) sum="${KUBECTL_SHA256_AMD64}" ;; \
        arm64) sum="${KUBECTL_SHA256_ARM64}" ;; \
        *) echo "no pinned kubectl for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/$(dpkg --print-architecture)/kubectl" -o /tmp/kubectl \
    && echo "${sum}  /tmp/kubectl" | sha256sum -c - \
    && install -m 0755 /tmp/kubectl /usr/local/bin/kubectl \
    && rm -f /tmp/kubectl \
    && kubectl version --client
# ---- End project toolchain -----------------------------------------------------------------------

USER ${USERNAME}
WORKDIR /home/${USERNAME}

ENV CLAUDE_CONFIG_DIR=/home/${USERNAME}/.claude \
    PATH=/home/${USERNAME}/.local/bin:${PATH} \
    LANG=en_US.UTF-8

# Claude Code is left to update itself in a running container, and so is agy. The installer's first run writes state
# (including a machine id) into the config directory; keep only settings.json so none of it is baked in.
# Each download is pinned by version and checked against a recorded checksum before it runs. The build checks the downloaded binary,
# then the installed one: the file `claude install` put on PATH must match the same checksum. The last step, `claude install`,
# is what claude.ai/install.sh ran as it stood on 2026-12-11. The final claude --version fails the build if nothing installed.
ARG CLAUDE_VERSION=2.1.358
ARG CLAUDE_SHA256_AMD64=b4867406bbf4053e627d466a46dde08b509962e4f0cd240deefc08ed440617d5
ARG CLAUDE_SHA256_ARM64=8e28298e689f84b8fbe66f09ecf9acade601a50383a2bf4631bb33dd1c21c401
RUN case "$(dpkg --print-architecture)" in \
        amd64) arch=x64; sum="${CLAUDE_SHA256_AMD64}" ;; \
        arm64) arch=arm64; sum="${CLAUDE_SHA256_ARM64}" ;; \
        *) echo "no pinned Claude Code build for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://downloads.claude.ai/claude-code-releases/${CLAUDE_VERSION}/linux-${arch}/claude" -o /tmp/claude \
    && echo "${sum}  /tmp/claude" | sha256sum -c - \
    && chmod +x /tmp/claude \
    && /tmp/claude install "${CLAUDE_VERSION}" \
    && echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - \
    && rm -f /tmp/claude \
    && find "${CLAUDE_CONFIG_DIR}" -mindepth 1 -maxdepth 1 ! -name settings.json -exec rm -rf {} + \
    && claude --version

# agy (the Antigravity CLI) is optional: it is the second reviewer /codeo:qc, plan, issue and triage can use. The image installs
# it so an engineer can sign in later; signing in is never required, and codeo reviews with Claude alone without it. It lands in
# dev's ~/.local/bin, on PATH above. The download is checked against its recorded SHA512 before it is unpacked, and the installed
# binary on PATH is re-checked against the unpacked binary's SHA512 after `agy install` runs; `agy install` is the last step of
# antigravity.google/cli/install.sh as it stood on 2026-12-11. The final agy --version fails the build if nothing was installed.
# `agy install || true` is kept because agy is optional and the vendor's own installer ignores a failure of that step the same way;
# the post-install sha512sum check and agy --version fail the build when the binary was tampered with or missing.
ARG AGY_URL_AMD64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.4-4620199824064512/linux-x64/cli_linux_x64.tar.gz
ARG AGY_SHA512_AMD64=ec5844c3130cd78b9ccdb10ec9bf6f6ec960933b4cc3efe7c23c6a80b4635591d2a4b3cc9d8e25c5afe0b60adddca3452cbea67112bade42f09240ad5e1d3272
ARG AGY_URL_ARM64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.4-4620199824064512/linux-arm/cli_linux_arm64.tar.gz
ARG AGY_SHA512_ARM64=4ccca64dd7eb8aafcc0513350f4d7f3b46c71c2a71751eca329a0c492b4c59fe627d9e741786dcba0fb02c70143747392eb1380573ce0629690868afee409265
RUN case "$(dpkg --print-architecture)" in \
        amd64) url="${AGY_URL_AMD64}"; sum="${AGY_SHA512_AMD64}" ;; \
        arm64) url="${AGY_URL_ARM64}"; sum="${AGY_SHA512_ARM64}" ;; \
        *) echo "no pinned agy build for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "${url}" -o /tmp/agy.tar.gz \
    && echo "${sum}  /tmp/agy.tar.gz" | sha512sum -c - \
    && tar -xzf /tmp/agy.tar.gz -C /tmp antigravity \
    && bin_sum="$(sha512sum /tmp/antigravity | awk '{print $1}')" \
    && install -D -m 0755 /tmp/antigravity "/home/${USERNAME}/.local/bin/agy" \
    && rm -f /tmp/agy.tar.gz /tmp/antigravity \
    && { agy install || true; } \
    && echo "${bin_sum}  $(readlink -f "$(command -v agy)")" | sha512sum -c - \
    && find "/home/${USERNAME}/.gemini" -mindepth 1 -maxdepth 1 -exec rm -rf {} + \
    && agy --version

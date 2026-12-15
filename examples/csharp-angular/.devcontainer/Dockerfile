# Development image: Ubuntu with git, jq, gh and Claude Code, running as the non-root user dev. It is
# stack-neutral on purpose: no language runtimes, SDKs or cloud CLIs. Add yours in the "Project toolchain"
# section below, and nowhere else, so an update of this template stays a small diff.
# Every download outside the "Project toolchain" section is pinned and checked, except what claude install and agy install fetch themselves (apt packages are signature-checked, not version-pinned): the pins are the ARG lines (UBUNTU_DIGEST, GH_APT_FINGERPRINTS, ...). What you add there is yours to pin and check.
# Overriding one with --build-arg is only for proving that a build fails when a pin is wrong; never to move a pin.
# To move a pin, change the ARG line itself.
ARG UBUNTU_DIGEST=sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd
FROM ubuntu:26.04@${UBUNTU_DIGEST}

ARG USERNAME=dev
ARG USER_UID=1000

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl git gnupg jq less locales openssh-client sudo \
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
# The gh and git directories are created here, owned by dev, so an empty named volume mounted over either takes dev's
# ownership. dev gets passwordless sudo because the start script uses it to take ownership of a
# repository clone that a named volume holds as root.
RUN userdel -r ubuntu \
    && useradd --uid "${USER_UID}" --create-home --shell /bin/bash "${USERNAME}" \
    && install -d -o "${USERNAME}" -g "${USERNAME}" /home/${USERNAME}/.config /home/${USERNAME}/.config/gh /home/${USERNAME}/.config/git /home/${USERNAME}/.claude \
    && echo "${USERNAME} ALL=(root) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME}

# ---- Project toolchain (yours) -------------------------------------------------------------------
# Runs as root, before the dev user takes over. A C# backend, an Angular frontend and Kubernetes manifests:
# .NET 10 SDK, Node 22, Playwright's Chromium (for ng test; it has amd64 and arm64 builds), the Docker CLI
# (no engine, no socket) and kubectl.

# .NET SDK from Microsoft's dotnet-install script, system-wide, with the native libraries it needs.
ENV DOTNET_ROOT=/usr/share/dotnet \
    DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1
RUN apt-get update \
    && apt-get install -y --no-install-recommends libicu-dev zlib1g libssl-dev \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL https://dot.net/v1/dotnet-install.sh -o /tmp/dotnet-install.sh \
    && bash /tmp/dotnet-install.sh --channel 10.0 --install-dir "${DOTNET_ROOT}" \
    && rm /tmp/dotnet-install.sh \
    && ln -s "${DOTNET_ROOT}/dotnet" /usr/local/bin/dotnet \
    && dotnet --version

# Node 22 LTS from NodeSource.
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && node --version

# Headless Chromium for the Angular tests: Ubuntu's chromium package is a snap and Google Chrome has no
# arm64 build, so use Playwright's, installed with its system libraries into a shared path.
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/playwright
RUN npx --yes playwright install --with-deps chromium \
    && chmod -R a+rX "${PLAYWRIGHT_BROWSERS_PATH}" \
    && ln -s "$(find "${PLAYWRIGHT_BROWSERS_PATH}" -type f -path '*chromium-*' \( -name chrome -o -name headless_shell \) | head -n 1)" /usr/local/bin/chromium \
    && printf '#!/bin/sh\nexec /usr/local/bin/chromium --no-sandbox "$@"\n' >/usr/local/bin/chromium-nosandbox \
    && chmod 0755 /usr/local/bin/chromium-nosandbox \
    && rm -rf /var/lib/apt/lists/* /root/.npm
# The wrapper adds --no-sandbox, which Chromium needs in a container; Karma's stock ChromeHeadless uses it.
ENV CHROME_BIN=/usr/local/bin/chromium-nosandbox

# The Docker CLI only, from Docker's apt repository: no engine, and no socket is mounted.
RUN curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc \
    && chmod a+r /etc/apt/keyrings/docker.asc \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" \
        > /etc/apt/sources.list.d/docker.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends docker-ce-cli docker-buildx-plugin docker-compose-plugin \
    && rm -rf /var/lib/apt/lists/*

# kubectl from the official release, for this machine's architecture.
RUN KUBECTL_VERSION="$(curl -fsSL https://dl.k8s.io/release/stable.txt)" \
    && curl -fsSL "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/$(dpkg --print-architecture)/kubectl" -o /usr/local/bin/kubectl \
    && chmod +x /usr/local/bin/kubectl \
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
ARG CLAUDE_VERSION=2.1.346
ARG CLAUDE_SHA256_AMD64=b76dfbed1b73751a5485bb8d44ea15325854909ac82010a77143b6210c220d06
ARG CLAUDE_SHA256_ARM64=da5e5a2b886c5d1322ceaeb7f187007f7fb43bed5420e570d8de7f136d2f9efb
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
# dev's ~/.local/bin, on PATH above. The download is checked against its recorded SHA512 before it is unpacked; `agy install` is
# the last step of antigravity.google/cli/install.sh as it stood on 2026-12-11. The final agy --version fails the build if
# nothing was installed. `agy install || true` is kept because agy is optional and the vendor's own installer ignores a failure of
# that step the same way; the agy --version on the last line fails the build when no usable binary exists.
ARG AGY_URL_AMD64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.29-4984632496750592/linux-x64/cli_linux_x64.tar.gz
ARG AGY_SHA512_AMD64=c1a8daa2fba8a7e03d2281c524bf48ff8f76d83d8f91b8dda24d9638b913eed3c98a83bc7b2d3e46ca285ce908bc363ac0d04332a37b53ffa24bab989f892c26
ARG AGY_URL_ARM64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.29-4984632496750592/linux-arm/cli_linux_arm64.tar.gz
ARG AGY_SHA512_ARM64=040fbdca9f8baac95744e03d5861229745861d694ef59c5c52d24b9fc430e31f99f3a355debac8692dde8a9f260e2a85842c9611d0df4dc52cf92149b3ec1b3b
RUN case "$(dpkg --print-architecture)" in \
        amd64) url="${AGY_URL_AMD64}"; sum="${AGY_SHA512_AMD64}" ;; \
        arm64) url="${AGY_URL_ARM64}"; sum="${AGY_SHA512_ARM64}" ;; \
        *) echo "no pinned agy build for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "${url}" -o /tmp/agy.tar.gz \
    && echo "${sum}  /tmp/agy.tar.gz" | sha512sum -c - \
    && tar -xzf /tmp/agy.tar.gz -C /tmp antigravity \
    && install -D -m 0755 /tmp/antigravity "/home/${USERNAME}/.local/bin/agy" \
    && rm -f /tmp/agy.tar.gz /tmp/antigravity \
    && { agy install || true; } \
    && agy --version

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
# The gh, git and gemini directories are created here, owned by dev, so an empty named volume mounted over any of them takes dev's
# ownership. dev gets passwordless sudo because the start script uses it to take ownership of a
# repository clone that a named volume holds as root.
RUN userdel -r ubuntu \
    && useradd --uid "${USER_UID}" --create-home --shell /bin/bash "${USERNAME}" \
    && install -d -o "${USERNAME}" -g "${USERNAME}" /home/${USERNAME}/.config /home/${USERNAME}/.config/gh /home/${USERNAME}/.config/git /home/${USERNAME}/.claude /home/${USERNAME}/.gemini \
    && echo "${USERNAME} ALL=(root) NOPASSWD:ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME}

# ---- Project toolchain (yours) -------------------------------------------------------------------
# codeo is plain bash: shellcheck is the tool its shell suites lint with. python3 is there for bulk and scripted edits in a session; nothing committed here uses it. mandoc renders codeo.1 in tests/manpage.test.sh.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        shellcheck \
        python3 \
        mandoc \
    && rm -rf /var/lib/apt/lists/*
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
ARG CLAUDE_VERSION=2.1.356
ARG CLAUDE_SHA256_AMD64=556830751c7013615cc6a1effdffc6fa8b6f7e851ac618426c58cc319fff68bc
ARG CLAUDE_SHA256_ARM64=2efbdee23bb8df854289dd31c3a52cb898038fc076142d737e514508b56842b2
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
ARG AGY_URL_AMD64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.2-5702762789470208/linux-x64/cli_linux_x64.tar.gz
ARG AGY_SHA512_AMD64=97ce6d696c04f8cc871a92097c043e0f9d092298963a7ec2af8d9b5f72d83dc2b62ebb067fbf2ab8d4d06bbabb91408504dbfd24f93f557fd39d40088cdae971
ARG AGY_URL_ARM64=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.6.2-5702762789470208/linux-arm/cli_linux_arm64.tar.gz
ARG AGY_SHA512_ARM64=5c5bdf9015fb5df32726e4e79d87ff19739288135281958f8c79291e2b14421283a454c3933600cc11dc0e4bc905bc62103d09df5b53046604afea968a35d05d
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
    && find "/home/${USERNAME}/.gemini" -mindepth 1 -maxdepth 1 -exec rm -rf {} + \
    && agy --version

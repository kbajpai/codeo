# Development image: Ubuntu with git, jq, gh and Claude Code, running as the non-root user dev. It is
# stack-neutral on purpose: no language runtimes, SDKs or cloud CLIs. Add yours in the "Project toolchain"
# section below, and nowhere else, so an update of this template stays a small diff.
# Every download in this file is pinned and checked: the pins are the ARG lines (UBUNTU_DIGEST, GH_KEY_FINGERPRINTS, ...).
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
ARG GH_KEY_FINGERPRINTS=2C6106201985B60E6C7AC87323F3D4EA75716059,7F38BBB59D064DBCB3D84D725612B36462313325
RUN install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg -o /tmp/gh-keyring.gpg \
    && fp="$(gpg --show-keys --with-colons /tmp/gh-keyring.gpg | awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}' | LC_ALL=C sort | paste -sd,)" \
    && { [ "$fp" = "${GH_KEY_FINGERPRINTS}" ] || { echo "gh keyring: fingerprints are ${fp}, expected ${GH_KEY_FINGERPRINTS}" >&2; exit 1; }; } \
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

# Claude Code is left to update itself in a running container. The installer's first run writes state
# (including a machine id) into the config directory; keep only settings.json so none of it is baked in.
# The final claude --version fails the build if the download did not install anything (a failed curl
# piped into bash exits 0 under /bin/sh).
RUN curl -fsSL https://claude.ai/install.sh | bash -s latest \
    && find "${CLAUDE_CONFIG_DIR}" -mindepth 1 -maxdepth 1 ! -name settings.json -exec rm -rf {} + \
    && claude --version

# agy (the Antigravity CLI) is optional: it is the second reviewer /codeo:qc, plan, issue and triage can use. The image installs
# it so an engineer can sign in later; signing in is never required, and codeo reviews with Claude alone without it. It lands in
# dev's ~/.local/bin, on PATH above. The installer checks the download's SHA512; the final agy --version fails the build if
# nothing was installed (a failed curl piped into bash exits 0 under /bin/sh).
RUN curl -fsSL https://antigravity.google/cli/install.sh | bash && agy --version

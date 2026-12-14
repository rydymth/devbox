# devbox: a dev container for Swift and Go, edited in terminal Emacs.
#   Swift 6 + Go; sourcekit-lsp + gopls (LSP); lldb-dap + delve (debugging);
#   Emacs 29 with evil (Vim keys), eglot, dape, vertico/consult, magit; GitHub Copilot.
#
# Used two ways:
#   - GitHub Codespaces: .github/workflows/image.yml publishes this image to
#     ghcr.io/<owner>/devbox, and each project's .devcontainer/devcontainer.json uses it.
#   - Locally: devbox.ps1 builds (or pulls) it and runs it with podman.
# A first build takes ~15 min (Swift toolchain, Emacs packages).
FROM ubuntu:24.04

ARG NODE_MAJOR=22
ARG LAZYGIT_VERSION=0.55.1
ARG SWIFT_VERSION=6.4.3

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Asia/Kolkata \
    LANG=C.UTF-8 \
    COLORTERM=truecolor \
    DEVBOX=1 \
    DEVBOX_EMACS_DIR=/opt/devbox/emacs \
    GOPATH=/root/go \
    PATH=/usr/local/go/bin:/root/go/bin:$PATH

# Base tools and Emacs (terminal build, 29.x on Ubuntu 24.04, with native compilation).
RUN apt-get update && apt-get install -y --no-install-recommends \
        emacs-nox build-essential ca-certificates curl wget unzip xz-utils zstd git less \
        ripgrep fd-find tmux locales tzdata gnupg jq procps iproute2 openssh-client \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
    && rm -rf /var/lib/apt/lists/*

# Go (latest stable) + gopls (LSP) + delve (debugger).
RUN GOV=$(curl -fsSL 'https://go.dev/VERSION?m=text' | head -1) \
    && curl -fsSL "https://go.dev/dl/${GOV}.linux-amd64.tar.gz" | tar -xz -C /usr/local \
    && GOBIN=/usr/local/bin go install golang.org/x/tools/gopls@latest \
    && GOBIN=/usr/local/bin go install github.com/go-delve/delve/cmd/dlv@latest \
    && go clean -cache -modcache \
    && go version

# Swift toolchain (swift, sourcekit-lsp, lldb-dap, swift-format) + the libraries it needs on
# Ubuntu 24.04 (list from swift.org).
RUN apt-get update && apt-get install -y --no-install-recommends \
        binutils libc6-dev libcurl4-openssl-dev libedit2 libgcc-13-dev libncurses-dev \
        libpython3-dev libsqlite3-0 libstdc++-13-dev libxml2-dev libz3-dev pkg-config \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL "https://download.swift.org/swift-${SWIFT_VERSION}-release/ubuntu2404/swift-${SWIFT_VERSION}-RELEASE/swift-${SWIFT_VERSION}-RELEASE-ubuntu24.04.tar.gz" \
       | tar -xz -C /opt \
    && ln -s /opt/swift-${SWIFT_VERSION}-RELEASE-ubuntu24.04 /opt/swift
# Appended, not prepended: the toolchain ships its own clang/lldb and should not shadow
# the system ones. Swift finds its own tools relative to itself.
ENV PATH=$PATH:/opt/swift/usr/bin
RUN swift --version && command -v sourcekit-lsp lldb-dap

# GitHub Copilot: the language server behind Emacs' inline suggestions (copilot.el), and the
# Copilot CLI (`copilot`). Node is here only to run these two; it isn't a project language.
RUN curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && npm install -g @github/copilot-language-server @github/copilot \
    && npm cache clean --force \
    && command -v copilot-language-server copilot

# lazygit, for when you want it (magit is the default: SPC g g).
RUN curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz" \
      | tar -xz -C /usr/local/bin lazygit

# Emacs config: baked in so every package is installed at build time, not on first start.
# ~/.emacs.d holds only two stubs (which load /opt/devbox/emacs) plus state.
# Locally, devbox.ps1 mounts the repo's emacs/ over /opt/devbox/emacs; in a codespace,
# install.sh (dotfiles) links it to a git clone. Either way, config edits apply on the next
# Emacs start, without rebuilding the image.
COPY emacs /opt/devbox/emacs
COPY emacs-home /opt/devbox/emacs-home
RUN mkdir -p /root/.emacs.d && cp /opt/devbox/emacs-home/*.el /root/.emacs.d/ \
    && timeout 1800 emacs --batch -l /root/.emacs.d/early-init.el -l /root/.emacs.d/init.el \
    && ls -d /opt/devbox/elpa/evil-collection-* /opt/devbox/elpa/dape-* /opt/devbox/elpa/magit-* \
             /opt/devbox/elpa/copilot-* /opt/devbox/elpa/swift-mode-* /opt/devbox/elpa/go-mode-* >/dev/null

COPY bashrc-devbox.sh /etc/profile.d/devbox.sh
COPY tmux.conf /root/.tmux.conf
COPY post-create.sh /opt/devbox/post-create.sh
RUN echo '. /etc/profile.d/devbox.sh' >> /root/.bashrc

LABEL org.opencontainers.image.description="Terminal Emacs (evil, eglot, dape, Copilot) with Swift and Go"
WORKDIR /workspaces
CMD ["sleep", "infinity"]

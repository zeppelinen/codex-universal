FROM ubuntu:24.04

# BuildKit automatically sets these
ARG TARGETARCH
ARG TARGETOS

ENV LANG="C.UTF-8"
ENV HOME=/root

ENV HELMFILE_VERSION=v1.1.5


### BASE ###

RUN apt-get update \
    && apt-get upgrade -y \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        binutils \
        sudo \
        build-essential \
        bzr \
        curl \
        default-libmysqlclient-dev \
        dnsutils \
        gettext \
        git \
        git-lfs \
        gnupg2 \
        inotify-tools \
        iputils-ping \
        jq \
        libbz2-dev \
        libc6 \
        libc6-dev \
        libcurl4-openssl-dev \
        libdb-dev \
        libedit2 \
        libffi-dev \
        libgcc-13-dev \
        libgcc1 \
        libgdbm-compat-dev \
        libgdbm-dev \
        libgdiplus \
        libgssapi-krb5-2 \
        liblzma-dev \
        libncurses-dev \
        libncursesw5-dev \
        libnss3-dev \
        libpq-dev \
        libpsl-dev \
        libpython3-dev \
        libreadline-dev \
        libsqlite3-dev \
        libssl-dev \
        libstdc++-13-dev \
        libunwind8 \
        libuuid1 \
        libxml2-dev \
        libz3-dev \
        make \
        vim \
        moreutils \
        iproute2 \
        netcat-openbsd \
        openssh-client \
        pkg-config \
        protobuf-compiler \
        python3-pip \
        ripgrep \
        rsync \
        software-properties-common \
        sqlite3 \
        swig3.0 \
        tk-dev \
        tzdata \
        unixodbc-dev \
        unzip \
        uuid-dev \
        vim \
        xz-utils \
        zip \
        zlib1g \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

### PYTHON ###

ARG PYENV_VERSION=v2.5.5
ARG PYTHON_VERSION=3.11.12

# Install pyenv
ENV PYENV_ROOT=/root/.pyenv
ENV PATH=$PYENV_ROOT/bin:$PATH
RUN git -c advice.detachedHead=0 clone --branch ${PYENV_VERSION} --depth 1 https://github.com/pyenv/pyenv.git "${PYENV_ROOT}" \
    && echo 'export PYENV_ROOT="$HOME/.pyenv"' >> /etc/profile \
    && echo 'export PATH="$$PYENV_ROOT/shims:$PYENV_ROOT/bin:$PATH"' >> /etc/profile \
    && echo 'eval "$(pyenv init - bash)"' >> /etc/profile \
    && cd ${PYENV_ROOT} && src/configure && make -C src \
    && pyenv install 3.10 3.11.12 3.12 3.13 \
    && pyenv global ${PYTHON_VERSION}
# Install pipx for common global package managers (e.g. poetry)
ENV PIPX_BIN_DIR=/root/.local/bin
ENV PATH=$PIPX_BIN_DIR:$PATH
RUN apt-get update && apt-get install -y pipx \
    && rm -rf /var/lib/apt/lists/* \
    && pipx install poetry uv openai go-task-bin\
    && pipx ensurepath \
    && export PATH="$PATH:/root/.local/bin" \
    && for pyv in $(ls ${PYENV_ROOT}/versions/); do \
        ${PYENV_ROOT}/versions/$pyv/bin/pip install --upgrade pip ruff black mypy pyright isort; \
    done
# Reduce the verbosity of uv - impacts performance of stdout buffering
ENV UV_NO_PROGRESS=1

### NODE ###

ARG NVM_VERSION=v0.40.2
ARG NODE_VERSION=22

ENV NVM_DIR=/root/.nvm
# Corepack tries to do too much - disable some of its features:
# https://github.com/nodejs/corepack/blob/main/README.md
ENV COREPACK_DEFAULT_TO_LATEST=0
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT=0
ENV COREPACK_ENABLE_AUTO_PIN=0
ENV COREPACK_ENABLE_STRICT=0
RUN git -c advice.detachedHead=0 clone --branch ${NVM_VERSION} --depth 1 https://github.com/nvm-sh/nvm.git "${NVM_DIR}" \
    && echo 'source /root/.nvm/nvm.sh' >> /root/.bashrc \
    && echo "prettier\neslint\ntypescript" > $NVM_DIR/default-packages \
    && . $NVM_DIR/nvm.sh \
    && nvm install 22 \
    && nvm alias default $NODE_VERSION \
    && corepack enable \
    && corepack install -g yarn pnpm npm @openai/codex

### BUN ###

ARG BUN_VERSION=1.2.14

ENV BUN_INSTALL=/root/.bun
ENV PATH="$BUN_INSTALL/bin:$PATH"

RUN mkdir -p "$BUN_INSTALL/bin" \
    && if [ "$TARGETARCH" = "arm64" ]; then \
         BUN_ZIP="bun-linux-aarch64.zip"; BUN_DIR="bun-linux-aarch64"; \
       else \
         BUN_ZIP="bun-linux-x64-baseline.zip"; BUN_DIR="bun-linux-x64-baseline"; \
       fi \
    && curl -L --fail "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/${BUN_ZIP}" -o /tmp/bun.zip \
    && unzip -q /tmp/bun.zip -d "$BUN_INSTALL/bin" \
    && mv "$BUN_INSTALL/bin/${BUN_DIR}/bun" "$BUN_INSTALL/bin/bun" \
    && chmod +x "$BUN_INSTALL/bin/bun" \
    && rm -rf "$BUN_INSTALL/bin/${BUN_DIR}" /tmp/bun.zip \
    && echo 'export BUN_INSTALL=/root/.bun' >> /etc/profile \
    && echo 'export PATH="$BUN_INSTALL/bin:$PATH"' >> /etc/profile

### JAVA ###

ARG JAVA_VERSION=21
ARG GRADLE_VERSION=8.14
ARG GRADLE_DOWNLOAD_SHA256=61ad310d3c7d3e5da131b76bbf22b5a4c0786e9d892dae8c1658d4b484de3caa

ENV GRADLE_HOME=/opt/gradle
RUN apt-get update && apt-get install -y --no-install-recommends \
        openjdk-${JAVA_VERSION}-jdk \
    && rm -rf /var/lib/apt/lists/* \
    && curl -LO "https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip" \
    && echo "${GRADLE_DOWNLOAD_SHA256} *gradle-${GRADLE_VERSION}-bin.zip" | sha256sum --check - \
    && unzip gradle-${GRADLE_VERSION}-bin.zip \
    && rm gradle-${GRADLE_VERSION}-bin.zip \
    && mv "gradle-${GRADLE_VERSION}" "${GRADLE_HOME}/" \
    && ln -s "${GRADLE_HOME}/bin/gradle" /usr/bin/gradle

### SWIFT ###

ARG SWIFT_VERSION=6.1

# Install swift.
# RUN #mkdir /tmp/swiftly \
#    && cd /tmp/swiftly \
#    && curl -O https://download.swift.org/swiftly/linux/swiftly-$(uname -m).tar.gz \
#    && tar zxf swiftly-$(uname -m).tar.gz \
#    && ./swiftly init --quiet-shell-followup -y \
#    && echo '. ~/.local/share/swiftly/env.sh' >> /etc/profile \
#    && bash -lc "swiftly install --use ${SWIFT_VERSION}" \
#    && rm -rf /tmp/swiftly

### RUBY ###

# RUN #apt-get update && apt-get install -y --no-install-recommends \
#        ruby-full \
#    && rm -rf /var/lib/apt/lists/*

### RUST ###

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal \
    && . "$HOME/.cargo/env" \
    && rustup show && \
    echo 'source $HOME/.cargo/env' >> /root/.bashrc

### GO ###

ARG GO_VERSION=1.24.9

# Go defaults GOROOT to /usr/local/go - we just need to update PATH
ENV PATH=/usr/local/go/bin:$HOME/go/bin:$PATH
RUN set -eux; \
    case "$TARGETARCH" in \
      amd64) GO_TARBALL_ARCH=amd64 ;; \
      arm64) GO_TARBALL_ARCH=arm64 ;; \
      *) echo "Unsupported arch: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    tmpdir="$(mktemp -d)"; cd "$tmpdir"; \
    curl -fSLO "https://dl.google.com/go/go${GO_VERSION}.linux-${GO_TARBALL_ARCH}.tar.gz"; \
    rm -rf /usr/local/go; \
    tar -C /usr/local -xzf "go${GO_VERSION}.linux-${GO_TARBALL_ARCH}.tar.gz"; \
    rm -rf "$tmpdir"; \
    echo 'export PATH="/usr/local/go/bin:$HOME/go/bin:$PATH"' >> /root/.bashrc

### BAZEL ###

RUN case "$TARGETARCH" in \
      amd64) BAZELISK_ARCH=amd64 ;; \
      arm64) BAZELISK_ARCH=arm64 ;; \
      *) echo "Unsupported arch: $TARGETARCH" >&2; exit 1 ;; \
    esac \
    && curl -L --fail "https://github.com/bazelbuild/bazelisk/releases/download/v1.26.0/bazelisk-linux-${BAZELISK_ARCH}" -o /usr/local/bin/bazelisk \
    && chmod +x /usr/local/bin/bazelisk \
    && ln -s /usr/local/bin/bazelisk /usr/local/bin/bazel

### LLVM ###
RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        cmake \
        ccache \
        python3 \
        ninja-build \
        nasm \
        yasm \
        gawk \
        lsb-release \
        wget \
        software-properties-common \
        gnupg \
    && rm -rf /var/lib/apt/lists/* \
    && bash -c "$(wget -O - https://apt.llvm.org/llvm.sh)"

### KUBERNETES TOOLS ###

# Install kubectl
RUN curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.32/deb/Release.key | gpg --dearmor -o /usr/share/keyrings/kubernetes-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/kubernetes-archive-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.33/deb/ /" > /etc/apt/sources.list.d/kubernetes.list \
    && apt-get update && apt-get install -y kubectl \
    && rm -rf /var/lib/apt/lists/*

# Install helm
RUN curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# Install kustomize
RUN curl -s "https://raw.githubusercontent.com/kubernetes-sigs/kustomize/master/hack/install_kustomize.sh" | bash

# Install helmfile (already arch-aware)
RUN curl -L \
    "https://github.com/helmfile/helmfile/releases/download/${HELMFILE_VERSION}/helmfile_${HELMFILE_VERSION#v}_${TARGETOS}_${TARGETARCH}.tar.gz" \
    -o /tmp/helmfile.tar.gz \
 && tar -xzf /tmp/helmfile.tar.gz -C /usr/local/bin helmfile \
 && rm /tmp/helmfile.tar.gz


### SETUP SCRIPTS ###

COPY setup_universal.sh /opt/codex/setup_universal.sh
RUN chmod +x /opt/codex/setup_universal.sh

COPY entrypoint.sh /opt/entrypoint.sh
RUN chmod +x /opt/entrypoint.sh

ENTRYPOINT  ["/opt/entrypoint.sh"]

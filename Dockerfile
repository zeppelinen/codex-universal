FROM ubuntu:24.04

ARG NODE_MAJOR=22
ARG DOTNET_SDK_VERSION=10.0
ARG GRADLE_VERSION=8.10.2
ARG HELMFILE_VERSION=1.1.7

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    HOME=/root \
    GOPATH=/root/go \
    BUN_INSTALL=/root/.bun \
    DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1 \
    NPM_CONFIG_UPDATE_NOTIFIER=false \
    NPM_CONFIG_PREFIX=/root/.npm-global \
    JAVA_HOME=/usr/lib/jvm/default-java \
    GRADLE_HOME=/opt/gradle

ENV PATH=/root/.bun/bin:/root/.npm-global/bin:/root/.yarn/bin:/root/go/bin:${GRADLE_HOME}/bin:/root/.local/bin:${PATH}

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Base tooling + compilers + common headers/libs used by language ecosystems.
RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        wget \
        gnupg2 \
        dirmngr \
        lsb-release \
        software-properties-common \
        apt-transport-https \
        git \
        git-lfs \
        openssh-client \
        jq \
        vim \
        ripgrep \
        unzip \
        zip \
        xz-utils \
        sudo \
        build-essential \
        gcc \
        g++ \
        clang \
        llvm \
        lld \
        make \
        cmake \
        ninja-build \
        pkg-config \
        gdb \
        libc6-dev \
        zlib1g-dev \
        libssl-dev \
        libffi-dev \
        libbz2-dev \
        libreadline-dev \
        libsqlite3-dev \
        liblzma-dev \
        libncurses-dev \
        libxml2-dev \
        libcurl4-openssl-dev \
        libdb-dev \
        libgdbm-dev \
        libgdbm-compat-dev \
        libnss3-dev \
        libedit-dev \
        tk-dev \
        uuid-dev \
        unixodbc-dev \
        default-libmysqlclient-dev \
        libpq-dev \
        python3 \
        python3-dev \
        python3-pip \
        python3-venv \
        pipx \
        ansible \
    && rm -rf /var/lib/apt/lists/*

# Golang
RUN apt-get update \
    && apt-get install -y --no-install-recommends golang-go \
    && rm -rf /var/lib/apt/lists/*

# Go tools
RUN go install github.com/go-task/task/v3/cmd/task@latest \
    && ln -sf /root/go/bin/task /usr/local/bin/task

# Java for Android builds: JDK 17 + Maven + Gradle.
RUN apt-get update \
    && apt-get install -y --no-install-recommends openjdk-17-jdk maven \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL "https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip" -o /tmp/gradle.zip \
    && unzip -q /tmp/gradle.zip -d /opt \
    && mv "/opt/gradle-${GRADLE_VERSION}" "${GRADLE_HOME}" \
    && ln -sf "${GRADLE_HOME}/bin/gradle" /usr/local/bin/gradle \
    && rm -f /tmp/gradle.zip

# .NET SDK from Microsoft's Ubuntu 24.04 repository.
RUN wget -q https://packages.microsoft.com/config/ubuntu/24.04/packages-microsoft-prod.deb -O /tmp/packages-microsoft-prod.deb \
    && dpkg -i /tmp/packages-microsoft-prod.deb \
    && rm -f /tmp/packages-microsoft-prod.deb \
    && apt-get update \
    && apt-get install -y --no-install-recommends dotnet-sdk-${DOTNET_SDK_VERSION} \
    && rm -rf /var/lib/apt/lists/*

# PHP 8.4 + common extensions + Composer.
RUN add-apt-repository -y ppa:ondrej/php \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        php8.4-cli \
        php8.4-common \
        php8.4-dev \
        php8.4-bcmath \
        php8.4-curl \
        php8.4-gd \
        php8.4-intl \
        php8.4-mbstring \
        php8.4-mysql \
        php8.4-pgsql \
        php8.4-readline \
        php8.4-soap \
        php8.4-sqlite3 \
        php8.4-xml \
        php8.4-zip \
        php8.4-opcache \
    && curl -fsSL https://getcomposer.org/installer -o /tmp/composer-setup.php \
    && php8.4 /tmp/composer-setup.php --install-dir=/usr/local/bin --filename=composer \
    && rm -f /tmp/composer-setup.php \
    && rm -rf /var/lib/apt/lists/*

# Bun runtime (arch-agnostic installer).
RUN curl -fsSL https://bun.sh/install | bash

# Node.js + npm + yarn.
RUN curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash - \
    && apt-get update \
    && apt-get install -y --no-install-recommends nodejs \
    && corepack enable \
    && corepack prepare yarn@stable --activate \
    && mkdir -p /root/.npm-global/bin /root/.yarn/bin \
    && echo 'export BUN_INSTALL="/root/.bun"' >> /root/.bashrc \
    && echo 'export PATH="/root/.bun/bin:/root/.npm-global/bin:/root/.yarn/bin:/root/go/bin:/opt/gradle/bin:$PATH"' >> /root/.bashrc \
    && rm -rf /var/lib/apt/lists/*

# Kubernetes tools: kubectl, kubectx/kubens, helm, helmfile.
RUN KUBECTL_VERSION="$(curl -fsSL https://dl.k8s.io/release/stable.txt)" \
    && ARCH="$(dpkg --print-architecture)" \
    && case "${ARCH}" in \
        amd64) HELMFILE_ARCH=amd64 ;; \
        arm64) HELMFILE_ARCH=arm64 ;; \
        *) echo "Unsupported architecture for helmfile: ${ARCH}" >&2; exit 1 ;; \
    esac \
    && curl -fsSLo /tmp/kubectl "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/$(dpkg --print-architecture)/kubectl" \
    && install -m 0755 /tmp/kubectl /usr/local/bin/kubectl \
    && rm -f /tmp/kubectl \
    && curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash \
    && curl -fsSLo /tmp/helmfile.tar.gz "https://github.com/helmfile/helmfile/releases/download/v${HELMFILE_VERSION}/helmfile_${HELMFILE_VERSION}_linux_${HELMFILE_ARCH}.tar.gz" \
    && tar -xzf /tmp/helmfile.tar.gz -C /tmp helmfile \
    && install -m 0755 /tmp/helmfile /usr/local/bin/helmfile \
    && rm -f /tmp/helmfile /tmp/helmfile.tar.gz \
    && git clone --depth 1 https://github.com/ahmetb/kubectx /opt/kubectx \
    && ln -sf /opt/kubectx/kubectx /usr/local/bin/kubectx \
    && ln -sf /opt/kubectx/kubens /usr/local/bin/kubens \
    && rm -rf /var/lib/apt/lists/* /tmp/*

# Cloud and release tooling: awscli, gcloud, sentry-cli.
RUN apt-get update \
    && curl -fsSLo /tmp/awscliv2.zip "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip" \
    && unzip -q /tmp/awscliv2.zip -d /tmp \
    && /tmp/aws/install --bin-dir /usr/local/bin --install-dir /usr/local/aws-cli --update \
    && rm -rf /tmp/aws /tmp/awscliv2.zip \
    && curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
        | gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
        > /etc/apt/sources.list.d/google-cloud-sdk.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends google-cloud-cli \
    && curl -sL https://sentry.io/get-cli/ | bash \
    && rm -rf /var/lib/apt/lists/* /tmp/*

# Install AI CLIs with Bun.
RUN bun add -g @openai/codex @google/gemini-cli @anthropic-ai/claude-code

WORKDIR /code

CMD ["bash"]

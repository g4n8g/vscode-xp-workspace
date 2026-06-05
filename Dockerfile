# VSCode XP Web: VSCode XP Web Environment Dockerfile
# Author: Anton Kutepov (@aw350m33d)
# License: MIT

# Базовый образ multi-arch: на Apple Silicon билдится нативно под arm64.
# xp-kbt поставляется только как amd64-бинарь; на arm64-хосте он исполняется
# через binfmt+qemu (Docker Desktop / OrbStack регистрируют обработчик
# автоматически), все остальные компоненты работают нативно.
# Тег `latest` у codercom/code-server — Debian-based. Для воспроизводимости
# после первого успешного билда лучше запинить конкретную версию,
# например `4.96.4` (проверьте актуальный тег на Docker Hub).
FROM codercom/code-server:latest

LABEL maintainer="Anton Kutepov (@aw350m33d)"
LABEL description="Dockerfile for XP web workspace."

ARG NB_USER=coder
ARG KBT_VERSION=27.4.607
ARG DOTNET_SDK_VERSION=8.0
ARG INSTALL_RU_PACK=false

ENV NB_USER=${NB_USER}
ENV HOME=/home/${NB_USER}
ENV PATH="${HOME}/.local/bin:${PATH}"
ENV USER_SETTINGS=${HOME}/.local/share/code-server/User

USER ${NB_USER}
WORKDIR ${HOME}

# Системные пакеты. --no-install-recommends и очистка списков
# уменьшают итоговый слой; всё в одном RUN, чтобы временные файлы не
# попали в нижележащие слои.
RUN set -eux; \
    sudo dpkg --add-architecture amd64; \
    sudo apt-get update; \
    sudo apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        python3 \
        python3-pip \
        git \
        openssh-client \
        libicu76 \
        libc6:amd64 \
        libcrypt1:amd64 \
        libgcc-s1:amd64 \
        libstdc++6:amd64 \
        zlib1g:amd64 \
        unzip \
        wget \
        qemu-user-static; \
    sudo apt-get clean; \
    sudo rm -rf /var/lib/apt/lists/*; \
    sudo chown -R ${NB_USER}:${NB_USER} ${HOME}

# .NET SDK ставится официальным скриптом dotnet-install.sh, а не из
# apt-репозитория Microsoft. Причина: ключ packages.microsoft.com
# использует SHA1-подпись, которую Debian sqv с 2026-02-01 отвергает.
# Скрипт скачивает self-contained тарбол и не требует apt-ключей.
RUN set -eux; \
    sudo mkdir -p /usr/share/dotnet; \
    sudo chown ${NB_USER}:${NB_USER} /usr/share/dotnet; \
    curl -fsSL https://dot.net/v1/dotnet-install.sh -o /tmp/dotnet-install.sh; \
    chmod +x /tmp/dotnet-install.sh; \
    /tmp/dotnet-install.sh --channel ${DOTNET_SDK_VERSION} --install-dir /usr/share/dotnet; \
    /tmp/dotnet-install.sh --channel 6.0 --runtime dotnet --install-dir /usr/share/dotnet; \
    sudo ln -sf /usr/share/dotnet/dotnet /usr/local/bin/dotnet; \
    rm /tmp/dotnet-install.sh
ENV DOTNET_ROOT=/usr/share/dotnet
ENV PATH="${PATH}:/usr/share/dotnet"

# xp-kbt (amd64 only). Правила открываются пользователем как workspace
# через Dev Containers и не клонируются внутрь образа.
RUN set -eux; \
    wget -q https://github.com/vxcontrol/xp-kbt/releases/download/${KBT_VERSION}/kbt.${KBT_VERSION}-linux.tar.gz -O /tmp/xp-kbt.tar.gz; \
    mkdir -p ${HOME}/xp-kbt; \
    tar -xzf /tmp/xp-kbt.tar.gz -C ${HOME}/xp-kbt; \
    rm /tmp/xp-kbt.tar.gz

# Совместимость SecurityExpertsCommunity.xp 3.20.4 с siemj из xp-kbt 27.4:
# расширение пишет ptsiem_sdk=..., а siemj ожидает sdk=....
RUN set -eux; \
    mv ${HOME}/xp-kbt/extra-tools/siemj/siemj ${HOME}/xp-kbt/extra-tools/siemj/siemj.real; \
    mv ${HOME}/xp-kbt/xp-sdk/fpta_filler ${HOME}/xp-kbt/xp-sdk/fpta_filler.real; \
    printf '%s\n' \
        '#!/bin/sh' \
        'set -eu' \
        'config=""' \
        'prev=""' \
        'for arg in "$@"; do' \
        '    if [ "$prev" = "-c" ] || [ "$prev" = "--config" ]; then' \
        '        config="$arg"' \
        '        break' \
        '    fi' \
        '    case "$arg" in' \
        '        -c=*|--config=*) config="${arg#*=}"; break ;;' \
        '    esac' \
        '    prev="$arg"' \
        'done' \
        'if [ -n "$config" ] && [ -f "$config" ] && ! grep -q "^sdk=" "$config" && grep -q "^ptsiem_sdk=" "$config"; then' \
        '    ptsiem_sdk=$(sed -n "s/^ptsiem_sdk=//p" "$config" | head -1)' \
        '    tmp="${config}.tmp.$$"' \
        '    awk -v sdk="$ptsiem_sdk" '\''BEGIN{added=0} /^ptsiem_sdk=/ && !added {print "sdk=" sdk; added=1} {print}'\'' "$config" > "$tmp"' \
        '    mv "$tmp" "$config"' \
        'fi' \
        'export TMPDIR=/tmp' \
        'export TEMP=/tmp' \
        'export TMP=/tmp' \
        'exec /home/coder/xp-kbt/extra-tools/siemj/siemj.real "$@"' \
        > ${HOME}/xp-kbt/extra-tools/siemj/siemj; \
    chmod +x ${HOME}/xp-kbt/extra-tools/siemj/siemj; \
    printf '%s\n' \
        '#!/bin/sh' \
        'set -eu' \
        'mkdir -p /tmp/pyinstaller' \
        'chmod 700 /tmp/pyinstaller 2>/dev/null || true' \
        'export TMPDIR=/tmp/pyinstaller' \
        'export TEMP=/tmp/pyinstaller' \
        'export TMP=/tmp/pyinstaller' \
        'export PYINSTALLER_RESET_ENVIRONMENT=1' \
        'export HOME=/home/coder' \
        'export XDG_CACHE_HOME=/tmp/pyinstaller' \
        'cd /tmp' \
        'for name in $(env | sed -n "s/^\(LD_[A-Za-z0-9_]*\)=.*/\1/p"); do' \
        '    unset "$name"' \
        'done' \
        'for name in $(env | sed -n "s/^\(_PYI[A-Za-z0-9_]*\)=.*/\1/p"); do' \
        '    unset "$name"' \
        'done' \
        'exec /home/coder/xp-kbt/xp-sdk/fpta_filler.real "$@"' \
        > ${HOME}/xp-kbt/xp-sdk/fpta_filler; \
    chmod +x ${HOME}/xp-kbt/xp-sdk/fpta_filler

# Настройки code-server. Dev Containers получает настройки XP из
# .devcontainer/devcontainer.json для текущей открытой папки.
RUN set -eux; \
    mkdir -p ${USER_SETTINGS} /tmp/vscode-xp; \
    printf '{\n    "xpConfig.kbtBaseDirectory": "%s/xp-kbt",\n    "xpConfig.outputDirectoryPath": "/tmp/vscode-xp",\n    "cSpell.language": "en,ru"\n}' "${HOME}" > ${USER_SETTINGS}/settings.json

# Расширения. Базовое — только vscode-xp. Русская локаль и spell-checker
# опциональны: пересоберите с --build-arg INSTALL_RU_PACK=true.
RUN set -eux; \
    code-server --install-extension SecurityExpertsCommunity.xp; \
    if [ "${INSTALL_RU_PACK}" = "true" ]; then \
        code-server --install-extension streetsidesoftware.code-spell-checker-russian; \
        code-server --install-extension MS-CEINTL.vscode-language-pack-ru; \
    fi

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD curl -fsS http://localhost:8080/healthz || exit 1

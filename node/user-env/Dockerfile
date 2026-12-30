# 知料用户隔离环境镜像（运行在 zhiliao-node 工作机上的每用户容器）
#
# 只提供「在 /workspace 里干活」需要的工具；不安装 sshd，不暴露端口。
# 容器以 --user <uid>:<gid> 非 root 运行，UID/GID 默认 1000，由 zhiliao-node 注入。
#
# 构建（在仓库根目录）：
#   docker build -t zhiliao-user-env:latest -f node/user-env/Dockerfile node/
# 需要 BuildKit（Docker 23+ 默认开启）。
#
# 可选构建参数：
#   --build-arg WITH_BUILD_TOOLS=true   额外安装 gcc/g++/make（体积约 +380MB，容器内可编译原生模块）
#   --build-arg WITH_OPENCODE=false     不预装 OpenCode CLI（体积约 -100MB）
#   --build-arg NODE_VERSION=22.20.0    内置 Node 版本

ARG NODE_VERSION=22.20.0

# ---------- 阶段一：准备 Node 运行时 ----------
FROM docker.m.daocloud.io/library/python:3.12-slim AS nodedist
ARG NODE_VERSION
ARG TARGETARCH
RUN set -eux; \
    if [ -f /etc/apt/sources.list.d/debian.sources ]; then \
        sed -i -E 's@https?://(deb|security)\.debian\.org@http://mirrors.aliyun.com@g' \
            /etc/apt/sources.list.d/debian.sources; \
    fi; \
    apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates curl; \
    rm -rf /var/lib/apt/lists/*; \
    case "${TARGETARCH:-amd64}" in \
        amd64) node_arch=x64 ;; \
        arm64) node_arch=arm64 ;; \
        *) echo "不支持的架构：${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    mkdir -p /opt/node; \
    curl -fsSL \
      "https://npmmirror.com/mirrors/node/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${node_arch}.tar.gz" \
      | tar -xz -C /opt/node --strip-components=1; \
    test -x /opt/node/bin/node; \
    test -f /opt/node/lib/node_modules/npm/bin/npm-cli.js

# ---------- 阶段二：公共运行时 ----------
FROM docker.m.daocloud.io/library/python:3.12-slim AS runtime-base

ARG USER_UID=1000
ARG USER_GID=1000
ARG WITH_BUILD_TOOLS=false
ARG WITH_OPENCODE=true
ARG OPENCODE_VERSION=1.19.6
ARG NPM_REGISTRY=https://registry.npmmirror.com

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    HOME=/home/zhiliao \
    PATH=/home/zhiliao/.npm-global/bin:/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin

COPY --from=nodedist /opt/node /usr/local

RUN set -eux; \
    if [ -f /etc/apt/sources.list.d/debian.sources ]; then \
        sed -i -E 's@https?://(deb|security)\.debian\.org@http://mirrors.aliyun.com@g' \
            /etc/apt/sources.list.d/debian.sources; \
    fi; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        bash ca-certificates curl git openssh-client jq less procps \
        python3-venv ripgrep util-linux vim-tiny; \
    if [ "${WITH_BUILD_TOOLS}" = "true" ]; then \
        apt-get install -y --no-install-recommends build-essential pkg-config; \
    fi; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/* /usr/share/doc /usr/share/man /var/cache/apt/archives/*.deb; \
    groupadd -g "${USER_GID}" zhiliao; \
    useradd -m -u "${USER_UID}" -g "${USER_GID}" -s /bin/bash zhiliao; \
    npm config set prefix /home/zhiliao/.npm-global --global; \
    printf '%s\n' 'export PATH=/home/zhiliao/.npm-global/bin:$PATH' > /etc/profile.d/npm-global.sh; \
    rm -rf /home/zhiliao/.npm; \
    chown -R "${USER_UID}:${USER_GID}" /home/zhiliao

# 预装 OpenCode CLI 到 /usr/local（不在用户 home 卷里，不会被挂载盖住）
RUN --mount=type=cache,target=/tmp/npm-cache set -eux; \
    if [ "${WITH_OPENCODE}" = "true" ]; then \
        HOME=/tmp/opencode-home npm install -g --prefix /usr/local --no-fund --no-audit \
            --cache /tmp/npm-cache \
            --registry "${NPM_REGISTRY}" "opencode-ai@${OPENCODE_VERSION}"; \
        HOME=/tmp/opencode-home opencode --version; \
        rm -rf /tmp/opencode-home /home/zhiliao/.local /home/zhiliao/.cache /home/zhiliao/.config; \
    fi; \
    chown -R "${USER_UID}:${USER_GID}" /home/zhiliao

# ---------- 最终镜像 ----------
FROM runtime-base AS runtime

# ACP 宿主与内置 Agent：由发布包内的 Linux x86_64 预编译二进制提供
COPY bin/zhiliao-acp-host /usr/local/bin/zhiliao-acp-host
COPY bin/zhiliao-agent /usr/local/bin/zhiliao-agent
RUN chmod 0755 /usr/local/bin/zhiliao-acp-host /usr/local/bin/zhiliao-agent

USER zhiliao
WORKDIR /workspace

CMD ["sleep", "infinity"]

#!/usr/bin/env bash
# 在工作机上安装 / 升级 zhiliao-node（systemd 常驻）。
#
# 用法（仓库根目录，以 root 执行）：
#   sudo bash node/install.sh \
#     --server http://<服务端地址>:8079 \
#     --name node-a \
#     --join-token "<NODE_JOIN_TOKEN>" \
#     --secret "<ZHILIAO_JWT_SECRET>" \
#     --data-plane-url ws://<本机可被浏览器访问的地址>:8090
#
# 常用可选参数：
#   --key <lnk_xxx>        直接用管理端创建的节点密钥（不经过自注册）
#   --image <name>         用户容器镜像（默认 zhiliao-user-env:latest）
#   --listen <addr:port>   数据面监听地址（默认 0.0.0.0:8090）
#   --users-dir <dir>      用户工作区根目录（默认 /data/users）
#   --memory <MB>          单用户容器内存上限（默认 2048）
#   --cpus <n>             单用户容器 CPU 上限（默认 2.0）
#   --capacity <n>         节点可承载的并发用户容器数（默认 10）
#   --labels <str>         节点标签（可选）
#   --skip-image           跳过用户环境镜像构建（镜像已存在时）
#
# 前置条件：
#   - Linux x86_64，已安装 Docker（systemd 已启动）
#   - 已执行 bash scripts/fetch-release.sh，node/bin/ 下已有配套二进制
#   - 用户环境镜像已构建，或本脚本自动构建（docker build -f node/user-env/Dockerfile node/）
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NODE_DIR="$ROOT/node"

SERVER=""
NODE_NAME=""
NODE_KEY=""
JOIN_TOKEN="${NODE_JOIN_TOKEN:-}"
DATA_PLANE_URL="${NODE_DATA_PLANE_URL:-}"
JWT_SECRET=""
LISTEN="0.0.0.0:8090"
USERS_DIR="/data/users"
TENANT_IMAGE="${USER_ENV_IMAGE:-zhiliao-user-env:latest}"
MEMORY_MB="2048"
CPUS="2.0"
PIDS_LIMIT="512"
CAPACITY="10"
LABELS="${NODE_LABELS:-}"
SKIP_IMAGE="${NODE_SKIP_IMAGE:-0}"

BIN_SRC="$NODE_DIR/bin"
INSTALL_BIN_DIR="/opt/zhiliao-node/bin"
KEY_FILE="/var/lib/zhiliao-node/node.key"
UNIT_SRC="$NODE_DIR/zhiliao-node.service"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --server) SERVER="$2"; shift 2 ;;
    --name) NODE_NAME="$2"; shift 2 ;;
    --key) NODE_KEY="$2"; shift 2 ;;
    --join-token) JOIN_TOKEN="$2"; shift 2 ;;
    --data-plane-url) DATA_PLANE_URL="$2"; shift 2 ;;
    --secret) JWT_SECRET="$2"; shift 2 ;;
    --listen) LISTEN="$2"; shift 2 ;;
    --users-dir) USERS_DIR="$2"; shift 2 ;;
    --image) TENANT_IMAGE="$2"; shift 2 ;;
    --memory) MEMORY_MB="$2"; shift 2 ;;
    --cpus) CPUS="$2"; shift 2 ;;
    --pids) PIDS_LIMIT="$2"; shift 2 ;;
    --capacity) CAPACITY="$2"; shift 2 ;;
    --labels) LABELS="$2"; shift 2 ;;
    --skip-image) SKIP_IMAGE=1; shift ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

die() { echo "[node-install] 失败：$*" >&2; exit 1; }
log() { echo "[node-install] $*"; }

[[ "$(id -u)" -eq 0 ]] || die "请用 root 执行（需要写 /etc、/opt 与 systemd）"
[[ "$(uname -s)" == "Linux" ]] || die "仅支持 Linux"
[[ "$(uname -m)" == "x86_64" ]] || die "本安装包仅支持 x86_64（当前 $(uname -m)）"
for flag in server name secret; do
  case "$flag" in
    server) value="$SERVER" ;;
    name) value="$NODE_NAME" ;;
    secret) value="$JWT_SECRET" ;;
  esac
  [[ -n "$value" ]] || die "缺少 --$flag"
done
if [[ -z "$NODE_KEY" && -z "$JOIN_TOKEN" ]]; then
  die "缺少 --key 或 --join-token（自注册至少要给加入令牌）"
fi
[[ -n "$DATA_PLANE_URL" ]] || die "缺少 --data-plane-url（例如 ws://<本机公网地址>:8090）"

command -v docker >/dev/null 2>&1 || die "本机没有 docker，请先安装并启动 Docker"

for b in zhiliao-node zhiliao-daemon zhiliao-xlsx zhiliao-agent zhiliao-acp-host; do
  [[ -x "$BIN_SRC/$b" ]] || die "缺少二进制 node/bin/$b（先执行 bash scripts/fetch-release.sh）"
done
[[ -f "$UNIT_SRC" ]] || die "找不到 $UNIT_SRC"

# 控制面连通性预检
if ! curl -fsS --max-time 5 "${SERVER%/}/api/version" >/dev/null 2>&1; then
  log "警告：本机访问不到 ${SERVER%/}/api/version，请确认网络与防火墙"
fi

# 1) 构建用户环境镜像（可选）
if [[ "$SKIP_IMAGE" != "1" ]]; then
  if ! docker image inspect "$TENANT_IMAGE" >/dev/null 2>&1; then
    log "构建用户环境镜像 $TENANT_IMAGE（首次较慢）..."
    docker build \
      --build-arg "WITH_BUILD_TOOLS=${NODE_ENV_BUILD_TOOLS:-false}" \
      --build-arg "WITH_OPENCODE=${NODE_ENV_OPENCODE:-true}" \
      -t "$TENANT_IMAGE" \
      -f "$NODE_DIR/user-env/Dockerfile" "$NODE_DIR"
  else
    log "已存在镜像 $TENANT_IMAGE（重新构建请先 docker rmi 或手动执行 docker build）"
  fi
fi

# 2) 安装二进制
log "安装二进制到 /usr/local/bin 与 $INSTALL_BIN_DIR"
install -D -m 0755 "$BIN_SRC/zhiliao-node" /usr/local/bin/zhiliao-node
install -d -m 0755 "$INSTALL_BIN_DIR"
for b in zhiliao-daemon zhiliao-xlsx zhiliao-agent zhiliao-acp-host; do
  install -m 0755 "$BIN_SRC/$b" "$INSTALL_BIN_DIR/$b"
done

# 3) 数据面网络与目录
docker network inspect zhiliao-isolation >/dev/null 2>&1 || docker network create zhiliao-isolation
mkdir -p "$USERS_DIR" "$(dirname "$KEY_FILE")"

# 4) 写入环境文件（0600）
install -d -m 0755 /etc/zhiliao-node
umask 077
cat >/etc/zhiliao-node/env <<EOF
ZHILIAO_SERVER_URL=${SERVER%/}
ZHILIAO_NODE_NAME=${NODE_NAME}
ZHILIAO_NODE_KEY='${NODE_KEY}'
ZHILIAO_JOIN_TOKEN='${JOIN_TOKEN}'
ZHILIAO_NODE_KEY_FILE=${KEY_FILE}
ZHILIAO_NODE_DATA_PLANE_URL=${DATA_PLANE_URL}
ZHILIAO_NODE_LABELS='${LABELS}'
ZHILIAO_JWT_SECRET='${JWT_SECRET}'
ZHILIAO_NODE_LISTEN=${LISTEN}
ZHILIAO_USERS_DIR=${USERS_DIR}
ZHILIAO_USER_IMAGE=${TENANT_IMAGE}
ZHILIAO_USER_NETWORK=zhiliao-isolation
ZHILIAO_USER_MEMORY_MB=${MEMORY_MB}
ZHILIAO_USER_CPUS=${CPUS}
ZHILIAO_USER_PIDS_LIMIT=${PIDS_LIMIT}
ZHILIAO_NODE_CAPACITY=${CAPACITY}
ZHILIAO_DAEMON_BINARY=${INSTALL_BIN_DIR}/zhiliao-daemon
ZHILIAO_XLSX_BINARY=${INSTALL_BIN_DIR}/zhiliao-xlsx
ZHILIAO_AGENT_COMMAND=zhiliao-acp-host
EOF
chmod 0600 /etc/zhiliao-node/env
umask 022

# 5) 安装 systemd 服务
log "写入 systemd unit：/etc/systemd/system/zhiliao-node.service"
install -m 0644 "$UNIT_SRC" /etc/systemd/system/zhiliao-node.service
systemctl daemon-reload
systemctl enable zhiliao-node >/dev/null 2>&1 || true
systemctl restart zhiliao-node
sleep 1
systemctl --no-pager --lines=15 status zhiliao-node || true

echo
echo "[node-install] 完成。健康检查：curl http://127.0.0.1:${LISTEN##*:}/healthz"
echo "[node-install] 若使用加入令牌自注册，管理端「系统管理 → 执行节点」应自动出现节点 ${NODE_NAME}。"
echo "[node-install] 别忘了在管理端把用户分配到该节点，并确保防火墙放行数据面端口 ${LISTEN##*:}。"

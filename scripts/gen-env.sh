#!/usr/bin/env bash
# 生成带随机密钥的 .env（基于 .env.example）。
# 用法：
#   bash scripts/gen-env.sh          # 生成 .env；已存在则不覆盖
#   bash scripts/gen-env.sh --force  # 覆盖已有 .env
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

FORCE=0
[[ "${1:-}" == "--force" ]] && FORCE=1

if [[ -f .env && "$FORCE" != "1" ]]; then
  echo "[gen-env] 已存在 .env，未覆盖。需要重新生成请加 --force（注意：更改 JWT/COLLAB 密钥会使已签发登录态/协同票据失效）" >&2
  exit 1
fi

if ! command -v openssl >/dev/null 2>&1; then
  echo "[gen-env] 缺少 openssl，请先安装" >&2
  exit 1
fi

# 1) 生成随机值
JWT=$(openssl rand -hex 32)
DAEMON=$(openssl rand -hex 32)
COLLAB=$(openssl rand -hex 32)
DBPW=$(openssl rand -hex 16)
ADMINPW=$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-20)
JOIN=$(openssl rand -hex 24)

cp .env.example .env
sed -i \
  -e "s|^ZHILIAO_JWT_SECRET=.*|ZHILIAO_JWT_SECRET=${JWT}|" \
  -e "s|^ZHILIAO_DAEMON_TICKET_SECRET=.*|ZHILIAO_DAEMON_TICKET_SECRET=${DAEMON}|" \
  -e "s|^ZHILIAO_COLLAB_SECRET=.*|ZHILIAO_COLLAB_SECRET=${COLLAB}|" \
  -e "s|^ZHILIAO_DB_PASSWORD=.*|ZHILIAO_DB_PASSWORD=${DBPW}|" \
  -e "s|^ZHILIAO_ADMIN_PASSWORD=.*|ZHILIAO_ADMIN_PASSWORD=${ADMINPW}|" \
  -e "s|^NODE_JOIN_TOKEN=.*|NODE_JOIN_TOKEN=${JOIN}|" \
  .env
chmod 600 .env

HOST_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
if [[ -n "$HOST_IP" ]]; then
  sed -i "s|^ZHILIAO_PUBLIC_URL=.*|ZHILIAO_PUBLIC_URL=http://${HOST_IP}:8079|" .env
fi

echo "[gen-env] 已生成 .env（权限 600）"
echo "  管理员账号：admin"
echo "  管理员密码：${ADMINPW}"
echo "  节点加入令牌（NODE_JOIN_TOKEN）：${JOIN}"
echo "  JWT 密钥（安装节点 --secret 用）：${JWT}"
echo "  请妥善保存以上信息；公网部署前请核对 .env 中的 ZHILIAO_PUBLIC_URL。"

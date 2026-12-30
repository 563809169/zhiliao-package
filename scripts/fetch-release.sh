#!/usr/bin/env bash
# 下载 Release 附件（大文件分卷）、合并、解压前端产物并校验 SHA-256。
#
# 用法（仓库根目录）：
#   bash scripts/fetch-release.sh
#   ZHILIAO_RELEASE_BASE=https://your-mirror/v0.2.0 bash scripts/fetch-release.sh   # 使用镜像地址
#
# 完成后目录：
#   backend/zhiliao-server-0.2.0.jar
#   frontend/dist/index.html ...
#   node/bin/{zhiliao-node,zhiliao-daemon,zhiliao-xlsx,zhiliao-agent,zhiliao-acp-host}
#   client/zhiliao-client-0.2.0-x86_64.AppImage
#   client/zhiliao-client_0.2.0_amd64.deb
#   client/zhiliao-client-0.2.0-x64-setup.exe
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

BASE="${ZHILIAO_RELEASE_BASE:-https://github.com/563809169/zhiliao-package/releases/download/v0.2.0}"
TMP="$ROOT/.fetch-tmp"
mkdir -p "$TMP"

log() { echo "[fetch] $*"; }
die() { echo "[fetch] 失败：$*" >&2; exit 1; }

command -v curl >/dev/null 2>&1 || die "缺少 curl"
command -v sha256sum >/dev/null 2>&1 || die "缺少 sha256sum"

# 下载单个附件到缓存目录；已存在且非空则跳过
download() { # $1 = 附件文件名, $2 = 保存路径
  local name="$1" out="$2"
  if [[ -s "$TMP/$name" ]]; then
    log "已缓存：$name"
  else
    log "下载：$name"
    curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$TMP/$name" "$BASE/$name" \
      || die "下载失败：$BASE/$name"
  fi
}

# 按分卷后缀 aa / ab / ac ... 依次下载并合并（遇到不存在的分卷即停止）
join_parts() { # $1 = 输出文件, $2 = 附件前缀（不含 .part-aa）
  local out="$1" prefix="$2"
  local -a parts=()
  local c name
  mkdir -p "$(dirname "$out")"
  : > "$TMP/.join"
  for c in aa ab ac ad ae af ag ah ai aj ak al am an; do
    name="${prefix}.part-${c}"
    if [[ -s "$TMP/$name" ]]; then
      log "已缓存：$name"
    else
      log "下载：$name"
      if ! curl -fsSL --retry 2 --retry-delay 2 --connect-timeout 20 -o "$TMP/$name" "$BASE/$name" 2>/dev/null; then
        rm -f "$TMP/$name"
        break
      fi
    fi
    parts+=("$name")
    cat "$TMP/$name" >> "$TMP/.join"
  done
  [[ ${#parts[@]} -gt 0 ]] || die "找不到分卷附件：${prefix}.part-aa"
  mv -f "$TMP/.join" "$out"
  log "已合并 ${#parts[@]} 卷 → $out"
}

# ---------- 1. 后端 jar ----------
if [[ ! -s backend/zhiliao-server-0.2.0.jar ]]; then
  join_parts backend/zhiliao-server-0.2.0.jar "zhiliao-server-0.2.0.jar"
else
  log "已存在 backend/zhiliao-server-0.2.0.jar，跳过"
fi

# ---------- 2. 节点二进制 ----------
if [[ ! -s node/zhiliao-node-0.2.0-linux-x64.tar.gz ]]; then
  download zhiliao-node-0.2.0-linux-x64.tar.gz "$TMP/zhiliao-node-0.2.0-linux-x64.tar.gz"
  mv -f "$TMP/zhiliao-node-0.2.0-linux-x64.tar.gz" node/zhiliao-node-0.2.0-linux-x64.tar.gz
else
  log "已存在 node/zhiliao-node-0.2.0-linux-x64.tar.gz，跳过下载"
fi
if [[ ! -x node/bin/zhiliao-node ]]; then
  mkdir -p node
  tar -xzmf node/zhiliao-node-0.2.0-linux-x64.tar.gz -C node
  chmod +x node/bin/*
  log "已解压节点二进制 → node/bin/"
else
  log "已存在 node/bin/zhiliao-node，跳过解压"
fi

# ---------- 3. 客户端安装包 ----------
if [[ ! -s client/zhiliao-client-0.2.0-x86_64.AppImage ]]; then
  join_parts client/zhiliao-client-0.2.0-x86_64.AppImage "zhiliao-client-0.2.0-x86_64.AppImage"
  chmod +x client/zhiliao-client-0.2.0-x86_64.AppImage
else
  log "已存在 AppImage，跳过"
fi
if [[ ! -s client/zhiliao-client_0.2.0_amd64.deb ]]; then
  join_parts client/zhiliao-client_0.2.0_amd64.deb "zhiliao-client_0.2.0_amd64.deb"
else
  log "已存在 deb，跳过"
fi
if [[ ! -s client/zhiliao-client-0.2.0-x64-setup.exe ]]; then
  join_parts client/zhiliao-client-0.2.0-x64-setup.exe "zhiliao-client-0.2.0-x64-setup.exe"
else
  log "已存在 Windows 安装包，跳过"
fi

# ---------- 4. 前端产物（分卷随仓库提供） ----------
FRONT_PARTS=(frontend/dist.tar.gz.part-*)
[[ -e "${FRONT_PARTS[0]}" ]] || die "缺少 frontend/dist.tar.gz.part-*"
if [[ ! -f frontend/dist/index.html ]]; then
  mkdir -p frontend/dist
  cat "${FRONT_PARTS[@]}" | tar -xzmf - -C frontend/dist
  log "已解压前端产物 → frontend/dist/"
else
  log "已存在 frontend/dist/index.html，跳过解压"
fi

# ---------- 5. 校验 ----------
log "校验 SHA-256 ..."
sha256sum -c scripts/checksums.sha256 || die "校验失败：文件损坏或版本不匹配，请删除 .fetch-tmp 与相关产物后重试"
rm -rf "$TMP"

echo
log "全部就绪。下一步："
log "  bash scripts/gen-env.sh && docker compose up -d --build"

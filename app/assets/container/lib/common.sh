#!/usr/bin/env bash
# 公共函数库：日志、执行、发行版适配
# 被其余脚本 source，不单独执行。

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config.sh
source "${SETUP_DIR}/config.sh"

# ---------- 日志 ----------
_ts() { date '+%F %T'; }
# P2-21 修复：去掉 `|| echo`（tee 失败时已输出的内容会再 echo 一遍导致重复）。
# 先确保日志目录存在，让 tee 基本不会因目录缺失而失败。
mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
log()  { printf '[%s] %s\n' "$(_ts)" "$*" | tee -a "$LOG_FILE" 2>/dev/null; }
warn() { log "WARN: $*"; }
err()  { log "ERROR: $*" >&2; }
die()  { err "$*"; exit 1; }

# ---------- 前置检查 ----------
need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "缺少命令：$1（请先安装：$2）"
}
ok() { log "[OK] $*"; }

# ---------- 容器内执行 ----------
# 用法：in_container "apt-get update && apt-get install -y xxx"
# P1-7 审计修复：Alpine 无 bash，按发行版选择 shell（Alpine 用 sh）。
in_container() {
  local script="$1" shell
  case "$DISTRO" in
    alpine) shell="sh" ;;
    *)      shell="bash" ;;
  esac
  proot-distro login "$DISTRO" -- "$shell" -lc "$script"
}

# 进入容器（交互）
enter_container() {
  proot-distro login "$DISTRO"
}

# ---------- 发行版适配 ----------
# 统一包安装入口：pkg_install <包名...>
# Debian/Ubuntu 走 apt（非交互），Alpine 走 apk。
pkg_install() {
  local packages="$*"
  case "$DISTRO" in
    debian|ubuntu)
      in_container "export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get install -y --no-install-recommends $packages"
      ;;
    alpine)
      in_container "apk add --no-cache $packages"
      ;;
    *) die "未知发行版：$DISTRO（仅支持 debian|ubuntu|alpine）" ;;
  esac
}

# 设置镜像源（在国内网络下加速）
configure_mirror() {
  local base
  [ "$USE_MIRROR" = "aliyun" ] && base="$MIRROR_ALIYUN" || base="$MIRROR_TUNA"
  log "配置镜像源：$base"
  case "$DISTRO" in
    debian|ubuntu)
      in_container "sed -i -E 's|https?://deb.debian.org|$base|g; s|https?://archive.ubuntu.com|$base|g; s|https?://security.ubuntu.com|$base|g' /etc/apt/sources.list /etc/apt/sources.list.d/* 2>/dev/null || true"
      ;;
    alpine)
      in_container "sed -i -E 's|https?://dl-cdn.alpinelinux.org|$base|g' /etc/apk/repositories"
      ;;
  esac
  ok "镜像源已配置"
}

# ---------- 状态辅助 ----------
distro_installed() {
  proot-distro list 2>/dev/null | grep -qiE "^[[:space:]]*${DISTRO}([[:space:]]|$)"
}

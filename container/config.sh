#!/usr/bin/env bash
# 四生云铁助手 · 容器脚本全局配置
# 所有可覆盖项都用 ${VAR:-default}，方便在 CI/真机上按需注入。
#
# P2-1 审计修复（2026-12-02）：密码不再硬编码固定值。
#  - 首次安装时用 /dev/urandom 随机生成 root 与 VNC 两个【不同】密码；
#  - 持久化到 $HOME/.yuntie/access.env（仅本用户可读），后续 source 时读取，保证幂等；
#  - 同时把 VNC 密码写到公共可读位置，供 App 侧读取展示（App 无法写容器私有目录）。
#  - 用户可用环境变量 ROOT_PASSWORD / VNC_PASSWORD 显式覆盖。

DISTRO="${DISTRO:-debian}"                 # 发行版：debian | ubuntu | alpine
VNC_DISPLAY="${VNC_DISPLAY:-:1}"
VNC_GEOMETRY="${VNC_GEOMETRY:-1920x1080}"
VNC_DEPTH="${VNC_DEPTH:-24}"
SYSTEM_LOCALE="${SYSTEM_LOCALE:-zh_CN.UTF-8}"

# ---- 随机密码持久化（P2-1 / P1-8）----
_YUNTIE_STATE="${HOME:-/data/data/com.termux/files/home}/.yuntie"
mkdir -p "$_YUNTIE_STATE" 2>/dev/null || true
ACCESS_ENV="${ACCESS_ENV:-${_YUNTIE_STATE}/access.env}"
if [ -z "${ROOT_PASSWORD:-}" ] || [ -z "${VNC_PASSWORD:-}" ]; then
  if [ -f "$ACCESS_ENV" ]; then
    # shellcheck source=/dev/null
    source "$ACCESS_ENV" 2>/dev/null || true
  fi
fi
_gen_pw() { head -c 24 /dev/urandom 2>/dev/null | base64 2>/dev/null | tr -dc 'A-Za-z0-9' | head -c 16; }
if [ -z "${ROOT_PASSWORD:-}" ]; then ROOT_PASSWORD="$(_gen_pw)"; fi
if [ -z "${VNC_PASSWORD:-}" ]; then VNC_PASSWORD="$(_gen_pw)"; fi
# 两个密码必须不同（用途不同：root 是 sudo 级，VNC 只是看屏幕）
[ "$ROOT_PASSWORD" = "$VNC_PASSWORD" ] && VNC_PASSWORD="$(_gen_pw)"
# 写回持久化文件（仅当缺失或内容变化时），权限 600
if [ ! -f "$ACCESS_ENV" ] || ! grep -qF "ROOT_PASSWORD='$ROOT_PASSWORD'" "$ACCESS_ENV" 2>/dev/null; then
  printf "ROOT_PASSWORD='%s'\nVNC_PASSWORD='%s'\n" "$ROOT_PASSWORD" "$VNC_PASSWORD" > "$ACCESS_ENV" 2>/dev/null || true
  chmod 600 "$ACCESS_ENV" 2>/dev/null || true
fi
# P1-9 审计修复：VNC 密码不再明文写公共 Download。
# vnc.info 只写 Termux 私有目录（仅本 App/Termux 可读）。App 通过 RUN_COMMAND
# 让 Termux 复制到公共交换目录临时文件，读后即删（见 MainActivity.vncInfo）。
VNC_INFO_FILE="${VNC_INFO_FILE:-${_YUNTIE_STATE}/vnc.info}"

# 公共交换目录：只放命令结果/完成标志等【非敏感】数据，供 App 轮询
EXCHANGE_DIR="${EXCHANGE_DIR:-/sdcard/Download/QGS-Fe-log}"
INSTALL_DONE="${INSTALL_DONE:-${EXCHANGE_DIR}/install.done}"

# 容器内助手安装路径（遵循 FHS，单一 root 账号）
M7A_DIR="${M7A_DIR:-/opt/march7th}"
M7A_DATA="${M7A_DATA:-${M7A_DIR}/userdata}"

# 镜像源（清华为主，阿里备用）
MIRROR_TUNA="${MIRROR_TUNA:-https://mirrors.tuna.tsinghua.edu.cn}"
MIRROR_ALIYUN="${MIRROR_ALIYUN:-https://mirrors.aliyun.com}"
USE_MIRROR="${USE_MIRROR:-tuna}"            # tuna | aliyun

M7A_REPO="${M7A_REPO:-https://github.com/moesnow/March7thAssistant.git}"
M7A_REF="${M7A_REF:-main}"

# Termux 侧日志（/sdcard 无需 root 可写）
LOG_FILE="${LOG_FILE:-/sdcard/yuntie-install.log}"

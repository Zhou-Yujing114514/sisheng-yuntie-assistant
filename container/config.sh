#!/usr/bin/env bash
# 四生云铁助手 · 容器脚本全局配置
# 所有可覆盖项都用 ${VAR:-default}，方便在 CI/真机上按需注入。
# 注意：这些密码按需求文档固定，勿暴露到公网。

DISTRO="${DISTRO:-debian}"                 # 发行版：debian | ubuntu | alpine
ROOT_PASSWORD="${ROOT_PASSWORD:-sswwgzs123}"
VNC_PASSWORD="${VNC_PASSWORD:-sswwgzs123}"
VNC_DISPLAY="${VNC_DISPLAY:-:1}"
VNC_GEOMETRY="${VNC_GEOMETRY:-1920x1080}"
VNC_DEPTH="${VNC_DEPTH:-24}"
SYSTEM_LOCALE="${SYSTEM_LOCALE:-zh_CN.UTF-8}"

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

#!/usr/bin/env bash
# 阶段①：在 Termux 中用 proot-distro 安装 Arm64 Linux 容器
#        并配置 root 单账号 + 完整中文环境（避免豆腐块）
# 运行位置：Termux（宿主），非容器内。

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SETUP_DIR}/lib/common.sh"

setup_distro() {
  log "===== 阶段① 安装容器：${DISTRO} ====="
  need_cmd proot-distro "pkg update && pkg install -y proot-distro"

  if distro_installed; then
    log "容器 ${DISTRO} 已存在，跳过安装（幂等）"
  else
    log "从国内源拉取 ${DISTRO} rootfs ..."
    proot-distro install "$DISTRO" || die "容器安装失败，检查网络/存储"
  fi

  configure_mirror

  # ---- 换源后系统升级（需求⑥⑦：先换源，再 update && upgrade，非交互）----
  log "换源后升级系统包（apt/apk update && upgrade）..."
  case "$DISTRO" in
    debian|ubuntu)
      # DEBIAN_FRONTEND=noninteractive + -y 自动回答 Y/N，规避自动化卡住（见风险提示）
      in_container "export DEBIAN_FRONTEND=noninteractive; apt-get update && apt-get upgrade -y --no-install-recommends" \
        || warn "系统升级失败（不影响后续，可手动 apt-get upgrade）"
      ;;
    alpine)
      in_container "apk update && apk upgrade --no-cache" \
        || warn "系统升级失败（不影响后续，可手动 apk upgrade）"
      ;;
  esac
  ok "系统包已升级到镜像源最新"

  # ---- 单一 root 账号 + 固定密码 ----
  log "设置 root 密码 ..."
  in_container "echo 'root:${ROOT_PASSWORD}' | chpasswd" \
    || die "设置 root 密码失败"
  ok "root 账号就绪（密码见 config.sh）"

  # ---- 中文环境 ----
  log "配置中文 locale 与字体 ..."
  case "$DISTRO" in
    debian|ubuntu)
      pkg_install "fonts-noto-cjk fonts-wqy-zenhei locales"
      in_container "sed -i 's/^# *zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen 2>/dev/null || echo 'zh_CN.UTF-8 UTF-8' >> /etc/locale.gen; locale-gen || true"
      in_container "update-locale LANG=${SYSTEM_LOCALE} || true"
      ;;
    alpine)
      pkg_install "font-noto-cjk musl-locales"
      in_container "echo 'export LANG=${SYSTEM_LOCALE}' > /etc/profile.d/00-locale.sh"
      ;;
  esac
  in_container "echo 'export LANG=${SYSTEM_LOCALE} LC_ALL=${SYSTEM_LOCALE}' > /etc/profile.d/lang.sh"
  ok "中文环境已配置（字体 + locale）"

  log "===== 阶段① 完成：容器 ${DISTRO} 可用 ====="
  log "进入容器命令：proot-distro login ${DISTRO}"
}

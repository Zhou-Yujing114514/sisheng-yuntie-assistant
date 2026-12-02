#!/usr/bin/env bash
# 阶段⑤：清理安装缓存与临时镜像包
#         **保留 XFCE + TigerVNC 程序本体**（用户确认"不删了"）
# 运行位置：Termux（宿主）。

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SETUP_DIR}/lib/common.sh"

cleanup_cache() {
  log "===== 阶段⑤ 清理冗余（保留 VNC/XFCE）====="
  case "$DISTRO" in
    debian|ubuntu)
      # P2-23 修复：不再删 /var/lib/apt/lists/*——删掉后绕过 pkg_install 直接 apt 装包
      # 会失败（"Unable to locate package"）。apt-get clean 已足够清下载缓存。
      in_container "apt-get clean && rm -rf /tmp/* /var/tmp/*" || true
      ;;
    alpine)
      in_container "apk cache clean && rm -rf /tmp/* /var/tmp/*" || true
      ;;
  esac
  in_container "rm -rf /root/.cache/uv /root/.cache/pip 2>/dev/null || true"
  # 安全校验：VNC 与 XFCE 关键组件必须仍在
  if in_container "command -v vncserver >/dev/null && command -v startxfce4 >/dev/null"; then
    ok "清理完成，VNC/XFCE 已保留"
  else
    warn "清理后发现 VNC/XFCE 缺失，请检查！"
  fi
  log "===== 阶段⑤ 完成 ====="
}

#!/usr/bin/env bash
# 阶段③：XFCE 桌面 + TigerVNC（1920×1080 强制横屏，鼠标式）
#        VNC 密码固定 sswwgzs123，随容器启动自启
# 运行位置：Termux（宿主），内部通过 proot-distro login 执行。

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SETUP_DIR}/lib/common.sh"

setup_desktop() {
  log "===== 阶段③ 安装 XFCE + TigerVNC ====="

  case "$DISTRO" in
    debian|ubuntu)
      pkg_install "xfce4 xfce4-goodies tigervnc-standalone-server tigervnc-common x11-xserver-utils dbus-x11"
      ;;
    alpine)
      pkg_install "xfce4 xfce4-terminal tigervnc x11 xbody xset"
      ;;
  esac

  # VNC 密码（非交互写入）
  log "设置 VNC 密码 ..."
  in_container "mkdir -p /root/.vnc && printf '%s\n%s\n' '${VNC_PASSWORD}' '${VNC_PASSWORD}' | vncpasswd -f > /root/.vnc/passwd && chmod 600 /root/.vnc/passwd"
  ok "VNC 密码已设置"

  # 启动脚本：固定分辨率、非自适应、XFCE 会话
  in_container "mkdir -p /root/.vnc && cat > /root/.vnc/xstartup <<'EOF'
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
export LANG=${SYSTEM_LOCALE}
xsetroot -solid grey
startxfce4 &
EOF
chmod +x /root/.vnc/xstartup"
  ok "xstartup 已配置（XFCE 会话）"

  # 自启脚本：进入容器即可手动 startvnc / stopvnc
  in_container "cat > /usr/local/bin/startvnc <<'EOF'
#!/bin/sh
export LANG=${SYSTEM_LOCALE}
vncserver ${VNC_DISPLAY} -geometry ${VNC_GEOMETRY} -depth ${VNC_DEPTH} -localhost no
EOF
chmod +x /usr/local/bin/startvnc
cat > /usr/local/bin/stopvnc <<'EOF'
#!/bin/sh
vncserver -kill ${VNC_DISPLAY}
EOF
chmod +x /usr/local/bin/stopvnc"
  ok "startvnc / stopvnc 命令已就绪"

  log "===== 阶段③ 完成：VNC ${VNC_DISPLAY} @ ${VNC_GEOMETRY}（强制横屏）====="
}

#!/usr/bin/env bash
# 阶段③：XFCE 桌面 + TigerVNC（1920×1080 强制横屏，鼠标式）
#        VNC 密码首次安装时随机生成（见 config.sh），随容器启动自启
#        P1-8：VNC 只监听回环（-localhost yes），不再暴露到局域网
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

  # VNC 密码（随机生成，见 config.sh；非交互写入 vncpasswd）
  log "设置 VNC 密码（随机生成）..."
  in_container "mkdir -p /root/.vnc && printf '%s\n%s\n' '${VNC_PASSWORD}' '${VNC_PASSWORD}' | vncpasswd -f > /root/.vnc/passwd && chmod 600 /root/.vnc/passwd"
  # P1-9 审计修复：vnc.info 只写 Termux 私有目录（config.sh 中 VNC_INFO_FILE 已改为 $_YUNTIE_STATE），
  # 不再明文落公共 Download。App 通过 RUN_COMMAND 临时复制读后即删。
  mkdir -p "$(dirname "$VNC_INFO_FILE")" 2>/dev/null || true
  printf 'address=127.0.0.1:5901\npassword=%s\ngeometry=%s\n' "$VNC_PASSWORD" "$VNC_GEOMETRY" > "$VNC_INFO_FILE" 2>/dev/null \
    || warn "VNC 连接信息写入失败"
  chmod 600 "$VNC_INFO_FILE" 2>/dev/null || true
  ok "VNC 密码已设置（随机，仅本机私有目录）"

  # 启动脚本：固定分辨率、非自适应、XFCE 会话
  in_container "mkdir -p /root/.vnc && cat > /root/.vnc/xstartup <<'EOF'
#!/bin/sh
unset SESSION_MANAGER
unset DBUS_SESSION_BUS_ADDRESS
export LANG=${SYSTEM_LOCALE}
xsetroot -solid grey
exec startxfce4
EOF
chmod +x /root/.vnc/xstartup"
  ok "xstartup 已配置（XFCE 会话）"

  # 自启脚本：进入容器即可手动 startvnc / stopvnc
  in_container "cat > /usr/local/bin/startvnc <<'EOF'
#!/bin/sh
export LANG=${SYSTEM_LOCALE}
vncserver ${VNC_DISPLAY} -geometry ${VNC_GEOMETRY} -depth ${VNC_DEPTH} -localhost yes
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

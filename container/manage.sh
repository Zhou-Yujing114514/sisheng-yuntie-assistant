#!/usr/bin/env bash
# 四生云铁助手 · 容器与助手管理 CLI（在 Termux 内运行）
# 命令：
#   start     启动容器侧 VNC 服务
#   stop      停止 VNC 服务
#   status    查看容器/VNC/助手状态
#   vnc       打印 VNC 连接信息
#   shell     进入容器交互 shell
#   logs      查看安装日志
#   assistant 在容器内启动三月七助手（图形界面，需在 VNC 内运行）

set -uo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SETUP_DIR}/lib/common.sh"

usage() {
  cat <<'EOF'
用法: bash manage.sh <命令>
  start      启动 VNC 服务（容器后台）
  stop       停止 VNC 服务
  status     查看容器 / VNC / 助手状态
  vnc        打印 VNC 连接信息（地址/端口/分辨率）
  shell      进入容器交互 shell
  assistant  在容器内启动助手图形界面（先 start）
  logs       查看安装/运行日志

  环境变量：DISTRO=debian|ubuntu|alpine（默认 debian）
EOF
}

cmd="${1:-status}"
case "$cmd" in
  start)
    log "启动 VNC ..."
    in_container "startvnc" && ok "VNC 已启动（${VNC_DISPLAY} @ ${VNC_GEOMETRY}）"
    ;;
  stop)
    log "停止 VNC ..."
    in_container "stopvnc" && ok "VNC 已停止"
    ;;
  status)
    if distro_installed; then ok "容器 ${DISTRO}: 已安装"; else warn "容器 ${DISTRO}: 未安装"; fi
    if in_container "pgrep -f 'Xvnc|Xorg' >/dev/null 2>&1"; then
      ok "VNC 服务: 运行中"
    else
      warn "VNC 服务: 未运行"
    fi
    if in_container "test -d ${M7A_DIR}/.git"; then ok "助手: 已部署"; else warn "助手: 未部署"; fi
    ;;
  vnc)
    cat <<EOF
  VNC 地址: 127.0.0.1:$(5900 + ${VNC_DISPLAY#:})
  VNC 密码: ${VNC_PASSWORD}
  分辨率:   ${VNC_GEOMETRY}（强制横屏，勿自动适应）
  提示:     Android 侧请用 App 内嵌 VNC 客户端连接
EOF
    ;;
  shell)
    enter_container
    ;;
  assistant)
    log "在 VNC 内启动三月七助手 ..."
    in_container "cd ${M7A_DIR} && export DISPLAY=${VNC_DISPLAY} && nohup uv run python main.py >/root/m7a.log 2>&1 &" \
      && ok "助手已启动，日志: 容器内 /root/m7a.log"
    ;;
  logs)
    tail -n 80 "$LOG_FILE" 2>/dev/null || echo "暂无日志: $LOG_FILE"
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    usage; exit 1
    ;;
esac

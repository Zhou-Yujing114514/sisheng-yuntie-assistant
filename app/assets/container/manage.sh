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
#   update    跟进三月七助手上游更新（Git pull + 依赖同步）
#   version   查看当前助手版本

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
  update     跟进三月七助手上游更新（不定死版本，随官方适配星铁）
  version    查看当前助手版本/commit

  环境变量：DISTRO=debian|ubuntu|alpine（默认 debian）
EOF
}

# P1-5 修复：把整个 case 包进 main() 函数，
# 否则 update 分支里的 `local old_head new_head` 在脚本顶层会报
# "local: can only be used in a function"，且因无 set -e 继续执行导致逻辑恒判「有新版本」。
main() {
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
  VNC 地址: 127.0.0.1:$((5900 + ${VNC_DISPLAY#:}))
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
  version)
    if in_container "test -f /root/yuntie-m7a-version.txt"; then
      in_container "cat /root/yuntie-m7a-version.txt"
    elif in_container "test -d ${M7A_DIR}/.git"; then
      in_container "cd ${M7A_DIR} && git log -1 --format='%H %cd %s' --date=iso"
    else
      warn "助手未部署，无版本信息"
    fi
    ;;
  update)
    log "跟进三月七助手上游更新 ..."
    if ! in_container "test -d ${M7A_DIR}/.git"; then die "助手未部署，请先 install.sh"; fi
    local old_head new_head
    old_head="$(in_container "cd ${M7A_DIR} && git rev-parse --short HEAD" || true)"
    in_container "cd ${M7A_DIR} && git fetch origin ${M7A_REF} && git pull --ff-only origin ${M7A_REF}" \
      || die "上游更新失败（可能有本地改动，请检查）"
    new_head="$(in_container "cd ${M7A_DIR} && git rev-parse --short HEAD" || true)"
    if [ "$old_head" != "$new_head" ]; then
      log "已更新 $old_head → $new_head，同步依赖 ..."
      in_container "cd ${M7A_DIR} && uv sync --only-group docker" || warn "依赖同步失败"
      in_container "cd ${M7A_DIR} && echo \"\$(git rev-parse HEAD) \$(git log -1 --format=%cd --date=iso) origin/${M7A_REF}\" > /root/yuntie-m7a-version.txt" || true
      ok "更新完成（建议重新下载 OCR/浏览器资源：install.sh --step=② 部署助手）"
    else
      ok "已是最新版本（$new_head）"
    fi
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    usage; exit 1
    ;;
esac
}

main "$@"

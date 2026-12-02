#!/usr/bin/env bash
# 四生云铁助手 · 一键安装入口（在 Termux 内运行）
# 编排需求文档的 6 步初始化流程：
#   ① 安装 Linux 容器（Arm64，国内源，root 单账号）
#   ② 部署三月七助手（源码 + 系统浏览器）
#   ③ 安装 XFCE + TigerVNC（1920×1080 强制横屏）
#   ④ 提示用户在 VNC 内扫码初始化（本脚本打印引导，实际扫码由用户完成）
#   ⑤ 清理缓存（保留 VNC/XFCE）
#   ⑥ 权限申请说明
#
# 用法：
#   bash install.sh                        # 默认 debian
#   DISTRO=ubuntu bash install.sh          # 指定发行版
#   USE_MIRROR=aliyun bash install.sh      # 换阿里源
#   bash install.sh --step distro          # 只跑某一步（调试用）

set -uo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SETUP_DIR}/lib/common.sh"

# P0-1 修复：set -u 下无参数时 $1 未定义会直接 unbound variable 退出。
# 用 ${1:-} 给默认值，并仅在 --step= 前缀时取值，否则视为「跑全部」。
ONLY_STEP="${1:-}"
case "$ONLY_STEP" in
  --step=*) ONLY_STEP="${ONLY_STEP#--step=}" ;;
  *)        ONLY_STEP="" ;;
esac
# 步骤名白名单校验：防止 --step=typo 跳过所有步骤却返回成功
if [ -n "$ONLY_STEP" ]; then
  case "$ONLY_STEP" in
    ①|②|③|④|⑤|distro|assistant|desktop|login|cleanup) ;;
    *) die "未知步骤 --step=$ONLY_STEP（可选：distro/assistant/desktop/login/cleanup）" ;;
  esac
fi

run_step() {
  local name="$1" fn="$2"
  if [ -n "$ONLY_STEP" ] && [ "$ONLY_STEP" != "$name" ]; then
    log "跳过步骤 $name（--step=$ONLY_STEP）"; return 0
  fi
  log ""
  log "############################################"
  log "# $name"
  log "############################################"
  $fn || die "步骤【$name】执行失败，已中止。修复后可重新运行（脚本幂等）。"
}

banner() {
  cat <<'EOF'
==========================================================
  四生云铁助手 · 容器一键安装
  帮助 Android 8/9/10 定制系统运行三月七小助手
----------------------------------------------------------
  重要提示：
  1. 容器 root / VNC 密码在首次安装时随机生成 —— 请勿暴露到公网
     密码保存在 \$HOME/.yuntie/access.env，VNC 密码另写入下载目录供 App 读取
  2. 请勿删除容器内助手所需文件，否则需卸载重装
  3. 首次运行需要稳定网络（拉取 rootfs + 源码 + 模型）
==========================================================
EOF
}

main() {
  banner
  log "发行版: $DISTRO | 源: $USE_MIRROR | 日志: $LOG_FILE"

  need_cmd proot-distro "pkg update && pkg install -y proot-distro"

  run_step "① 安装容器"         setup_distro
  run_step "② 部署助手"         setup_assistant
  run_step "③ 桌面与VNC"        setup_desktop

  # ④ 扫码登录引导（交互提示，不自动执行）
  if [ -z "$ONLY_STEP" ] || [ "$ONLY_STEP" = "④ 扫码初始化" ]; then
    log ""
    log "############################################"
    log "# ④ 扫码初始化（需用户操作）"
    log "############################################"
    cat <<'EOF'
  接下来请在 App 里进入 VNC 画面：
    1) 在 App 内点击「启动 VNC」（等价于容器内 startvnc）
    2) VNC 画面中启动三月七助手图形界面（main.py）
    3) 出现二维码后，用手机米游社 APP 扫码登录
    4) 本程序不收集、不中转任何账号密码
  登录完成后回来按回车继续清理 ...
EOF
    # P2-20 修复：后台执行（App 通过 Termux RUN_COMMAND 下发）时 stdin 不是终端，
    # read 会立即 EOF 返回空。检测非交互时直接跳过等待，避免"等扫码"形同虚设还刷屏。
    if [ -t 0 ]; then
      read -r -p "  登录完成后按 [回车] 继续，或输入 skip 跳过: " ans || true
      [ "${ans:-}" = "skip" ] && log "用户跳过等待，继续清理"
    else
      log "非交互模式（后台下发）：跳过回车等待，扫码请在 VNC 画面内自行完成"
    fi
  fi

  run_step "⑤ 清理缓存"         cleanup_cache

  # ⑥ 权限说明
  log ""
  log "############################################"
  log "# ⑥ 权限申请（App 侧负责）"
  log "############################################"
  cat <<'EOF'
  请在 App 首次启动时允许以下权限：
    - 通知权限（显示前台服务/保活通知）
    - 后台运行 / 电池优化白名单（防止容器被杀）
    - 文件存储权限（读写 /sdcard 日志与配置）
EOF

  log ""
  log "=============================================="
  log "  安装完成！日常使用请通过 App 操作。"
  log "  命令行管理：bash manage.sh <start|stop|status|vnc|shell|logs>"
  log "=============================================="
}

main "$@"

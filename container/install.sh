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
#   bash install.sh                          # 默认 debian，跑全部
#   DISTRO=ubuntu bash install.sh            # 指定发行版
#   USE_MIRROR=aliyun bash install.sh        # 换阿里源
#   bash install.sh --step distro            # 只跑某一步（调试用，空格/等号均可）
#   bash install.sh --step=distro            # 同上
# 短 id：distro / assistant / desktop / login / cleanup

set -uo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# P0-1 修复：必须 source 各步骤库，否则 setup_* 函数未定义，第一步就 die。
source "${SETUP_DIR}/lib/common.sh"
source "${SETUP_DIR}/lib/distro.sh"
source "${SETUP_DIR}/lib/assistant.sh"
source "${SETUP_DIR}/lib/desktop.sh"
source "${SETUP_DIR}/lib/cleanup.sh"

# 防御性断言：任何步骤库缺失函数在加载时就暴露，而不是运行到一半才 command not found。
for _fn in setup_distro setup_assistant setup_desktop cleanup_cache; do
  if ! declare -F "$_fn" >/dev/null 2>&1; then
    echo "FATAL: 步骤函数 $_fn 未定义，脚本库加载失败" >&2
    exit 1
  fi
done
unset _fn

# P1-8 修复：统一 --step 解析（空格与等号都支持），白名单用短 id。
ONLY_STEP=""
if [ "$#" -gt 0 ]; then
  case "$1" in
    --step=*)   ONLY_STEP="${1#--step=}" ;;
    --step)     ONLY_STEP="${2:-}" ;;
    distro|assistant|desktop|login|cleanup) ONLY_STEP="$1" ;;
    "")         ONLY_STEP="" ;;
    *)          die "未知参数 $1（用法：bash install.sh [--step distro|assistant|desktop|login|cleanup]）" ;;
  esac
fi
# 中文别名兼容旧文档
case "$ONLY_STEP" in
  ①|"① 安装容器") ONLY_STEP="distro" ;;
  ②|"② 部署助手") ONLY_STEP="assistant" ;;
  ③|"③ 桌面与VNC") ONLY_STEP="desktop" ;;
  ④|"④ 扫码初始化") ONLY_STEP="login" ;;
  ⑤|"⑤ 清理缓存") ONLY_STEP="cleanup" ;;
esac
if [ -n "$ONLY_STEP" ]; then
  case "$ONLY_STEP" in
    distro|assistant|desktop|login|cleanup) ;;
    *) die "未知步骤 --step=$ONLY_STEP（可选：distro/assistant/desktop/login/cleanup）" ;;
  esac
fi

run_step() {
  local id="$1" label="$2" fn="$3"
  if [ -n "$ONLY_STEP" ] && [ "$ONLY_STEP" != "$id" ]; then
    log "跳过步骤 $id（--step=$ONLY_STEP）"; return 0
  fi
  log ""
  log "############################################"
  log "# $label"
  log "############################################"
  "$fn" || die "步骤【$label】执行失败，已中止。修复后可重新运行（脚本幂等）。"
}

banner() {
  cat <<'EOF'
==========================================================
  四生云铁助手 · 容器一键安装
  帮助 Android 8/9/10 定制系统运行三月七小助手
----------------------------------------------------------
  重要提示：
  1. 容器 root / VNC 密码在首次安装时随机生成 —— 请勿暴露到公网
     密码保存在 \$HOME/.yuntie/access.env，VNC 密码写入 \$HOME/.yuntie/vnc.info
     （不再写公共下载目录，避免其他 App 读取）
  2. 请勿删除容器内助手所需文件，否则需卸载重装
  3. 首次运行需要稳定网络（拉取 rootfs + 源码 + 模型）
==========================================================
EOF
}

main() {
  banner
  log "发行版: $DISTRO | 源: $USE_MIRROR | 日志: $LOG_FILE"

  need_cmd proot-distro "pkg update && pkg install -y proot-distro"

  # 记录当前发行版到公共交换目录，供 App 原生侧 sendCommand 选择 login 目标
  mkdir -p "$EXCHANGE_DIR" 2>/dev/null || true
  printf '%s\n' "$DISTRO" > "$EXCHANGE_DIR/distro.txt" 2>/dev/null || true

  run_step distro    "① 安装容器"      setup_distro
  run_step assistant "② 部署助手"      setup_assistant
  run_step desktop   "③ 桌面与VNC"     setup_desktop

  # ④ 扫码登录引导（交互提示，不自动执行）
  if [ -z "$ONLY_STEP" ] || [ "$ONLY_STEP" = "login" ]; then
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

  run_step cleanup   "⑤ 清理缓存"      cleanup_cache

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

  # P0-4：安装完成标志，供 App 轮询判定真实完成（而非依赖假的 "OK" 字符串）。
  # 写在公共交换目录（App 可读）；仅在跑全部（无 --step）时写，调试单步不污染完成状态。
  if [ -z "$ONLY_STEP" ]; then
    mkdir -p "$EXCHANGE_DIR" 2>/dev/null || true
    : > "$EXCHANGE_DIR/step_result.txt" 2>/dev/null || true
    printf 'DONE\n' > "$INSTALL_DONE" 2>/dev/null || true
    log "已写入完成标志: $INSTALL_DONE"
  fi

  log ""
  log "=============================================="
  log "  安装完成！日常使用请通过 App 操作。"
  log "  命令行管理：bash manage.sh <start|stop|status|vnc|shell|logs>"
  log "=============================================="
}

main "$@"

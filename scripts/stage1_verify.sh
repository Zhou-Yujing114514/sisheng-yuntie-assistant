#!/usr/bin/env bash
# 阶段 1 验证脚本：容器部署脚本的静态与逻辑校验
# 验证项：
#   1. 所有 bash 脚本语法正确（bash -n）
#   2. config.sh 关键常量齐全（密码/发行版/源/路径）
#   3. 6 步初始化入口齐全（install.sh 编排了 distro/assistant/desktop/cleanup）
#   4. 发行版适配函数覆盖 apt/apk 三发行版
#   5. 浏览器方案为 Chrome for Testing arm64（阶段0已验证方案）
#   6. manage.sh 管理命令齐全
#   7. 保留了 VNC/XFCE（清理脚本不误删）
#
# 退出码非 0 表示阶段 1 脚本自检未通过。

set -uo pipefail
REPO="${GITHUB_WORKSPACE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
C="$REPO/container"
RESULT="$REPO/stage1-result.txt"
: > "$RESULT"

log() { echo "$*" | tee -a "$RESULT"; }
FAILED=0
pass() { log "[PASS] $*"; }
fail() { log "[FAIL] $*"; FAILED=1; }
check_grep() { # check_grep "描述" "文件" "正则"
  if grep -qE "$3" "$2" 2>/dev/null; then pass "$1"; else fail "$1"; fi
}

log "===== 阶段 1 容器脚本自检 $(date '+%F %T') ====="
log "仓库: $REPO"

# 1. bash 语法
log "--- 1. 脚本语法校验 ---"
SYNTAX_OK=1
while IFS= read -r f; do
  if bash -n "$f" 2>>"$RESULT"; then :; else log "语法错误: $f"; SYNTAX_OK=0; fi
done < <(find "$C" -type f -name '*.sh' | sort)
if [ "$SYNTAX_OK" -eq 1 ]; then
  pass "全部脚本 bash -n 通过"
else
  fail "存在语法错误脚本"
fi

# 2. config 关键常量
log "--- 2. 配置完整性 ---"
# P2-1 审计修复：密码不再固定，改为首次随机生成并持久化。自检须匹配新机制。
check_grep "root 密码随机生成" "$C/config.sh" 'ROOT_PASSWORD.*_gen_pw|ROOT_PASSWORD.*urandom'
check_grep "VNC 密码随机生成" "$C/config.sh" 'VNC_PASSWORD.*_gen_pw|VNC_PASSWORD.*urandom'
check_grep "密码持久化到状态文件" "$C/config.sh" 'ACCESS_ENV'
check_grep "三发行版可选" "$C/config.sh" 'debian.*ubuntu.*alpine'
check_grep "国内镜像源" "$C/config.sh" 'mirrors\.(tuna|aliyun)'
check_grep "VNC 分辨率 1920x1080" "$C/config.sh" 'VNC_GEOMETRY.*1920x1080'

# 3. 6 步编排
log "--- 3. 初始化流程编排 ---"
check_grep "入口编排①容器" "$C/install.sh" 'setup_distro'
check_grep "入口编排②助手" "$C/install.sh" 'setup_assistant'
check_grep "入口编排③桌面" "$C/install.sh" 'setup_desktop'
check_grep "入口编排⑤清理" "$C/install.sh" 'cleanup_cache'
check_grep "扫码初始化引导" "$C/install.sh" '扫码|米游社'
check_grep "权限申请说明" "$C/install.sh" '权限'

# 4. 发行版适配
log "--- 4. 发行版适配 ---"
check_grep "apt 适配" "$C/lib/common.sh" 'apt-get'
check_grep "apk 适配" "$C/lib/common.sh" 'apk add'
check_grep "镜像源适配" "$C/lib/common.sh" 'configure_mirror'

# 5. 浏览器方案（阶段0已验证）
log "--- 5. 浏览器方案 ---"
check_grep "Chrome for Testing" "$C/lib/assistant.sh" 'chrome-for-testing|Chrome for Testing'
check_grep "arm64 chrome 下载" "$C/lib/assistant.sh" 'linux-arm64|chrome-linux-arm64'
check_grep "chrome+driver 配套" "$C/lib/assistant.sh" 'chromedriver'

# 6. 管理命令
log "--- 6. 管理 CLI ---"
for cmd in start stop status vnc shell assistant logs; do
  check_grep "管理命令 $cmd" "$C/manage.sh" "^[[:space:]]*${cmd}\)"
done

# 7. 保留 VNC/XFCE
log "--- 7. 清理逻辑安全性 ---"
check_grep "清理保留 vncserver" "$C/lib/cleanup.sh" 'command -v vncserver'
check_grep "清理保留 startxfce4" "$C/lib/cleanup.sh" 'command -v startxfce4'
if grep -qiE 'apt-get remove.*(xfce|vnc)|apk del.*(xfce|vnc)|uninstall.*vnc' "$C/lib/cleanup.sh" 2>/dev/null; then
  fail "清理脚本疑似卸载 VNC/XFCE（用户要求保留）"
else
  pass "清理脚本未卸载 VNC/XFCE"
fi

log "===== 结论 ====="
if [ "$FAILED" -eq 0 ]; then
  log "STAGE1_PASS — 容器脚本自检通过，可进入阶段 2"
else
  log "STAGE1_FAIL — 存在未通过项"
fi
exit "$FAILED"

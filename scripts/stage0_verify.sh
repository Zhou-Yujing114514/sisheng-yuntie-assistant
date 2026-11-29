#!/usr/bin/env bash
# 阶段 0 验证脚本（在三月七助手源码目录内运行）
# 检查项：
#   1. 平台识别为 linux-arm64
#   2. CLI 版本与任务列表正常
#   3. 云游戏后端被识别（control_backend: cloud）
#   4. 系统 chromium + chromedriver 能被 Selenium 驱动，打开页面并读标题
#
# 退出码非 0 表示阶段 0 未通过，需重新评估架构。

set -uo pipefail

RESULT="$GITHUB_WORKSPACE/stage0-result.txt"
[ -z "${GITHUB_WORKSPACE:-}" ] && RESULT="./stage0-result.txt"
: > "$RESULT"

log() { echo "$*" | tee -a "$RESULT"; }
check() { # check "名称" 命令...
  local name="$1"; shift
  log "--- $name ---"
  if "$@" 2>&1 | tee -a "$RESULT"; then
    log "[PASS] $name"
    return 0
  else
    log "[FAIL] $name"
    return 1
  fi
}

FAILED=0
log "===== 阶段 0 验证 $(date '+%F %T') ====="
log "架构: $(uname -m)"

# 1. 平台目录识别
log "--- 平台识别 ---"
PLATFORM=$(python -c "
import sys; sys.path.insert(0,'.')
from module.game.cloud import CloudGameController
print(CloudGameController._get_platform_dir())
" 2>&1 | tee -a "$RESULT")
log "平台目录: $PLATFORM"
if echo "$PLATFORM" | grep -q 'arm64'; then
  log "[PASS] arm64 平台识别"
else
  log "[FAIL] 未识别为 arm64"; FAILED=1
fi

# 2. CLI 版本与任务列表
check "版本读取" python main.py --version || FAILED=1
check "任务列表" python main.py --list || FAILED=1

# 3. 云游戏后端状态
log "--- 后端识别 ---"
python main.py --status --non-interactive 2>&1 | tee -a "$RESULT"
if grep -q 'control_backend.*cloud' "$RESULT"; then
  log "[PASS] 云游戏后端被识别"
else
  log "[FAIL] 未识别到 cloud 后端"; FAILED=1
fi

# 4. Selenium 驱动 chromium（最关键）
log "--- Selenium 冒烟测试（chromium）---"
python - <<'PY' 2>&1 | tee -a "$RESULT"
from selenium import webdriver
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.chrome.service import Service
import os, shutil, glob

def find_bin(names, fallback=""):
    for n in names:
        p = shutil.which(n)
        if p and "/snap/" not in p:   # 排除 Ubuntu 24.04 的 snap 过渡包
            return p
    return fallback

def find_playwright_chrome():
    cands = glob.glob(os.path.expanduser("~/.cache/ms-playwright/chromium-*/chrome-linux*/chrome"))
    cands += glob.glob(os.path.expanduser("~/.cache/ms-playwright/chromium_headless_shell-*/chrome-linux*/headless_shell"))
    return cands[0] if cands else ""

# 优先级：环境变量 > Playwright 独立 chromium > 系统非 snap 浏览器
pw_chrome = find_playwright_chrome()
browser = os.environ.get("MARCH7TH_BROWSER_PATH") or pw_chrome or find_bin(
    ["chromium", "chromium-browser", "google-chrome"], "/usr/bin/chromium")
# 驱动策略：
# - Playwright chromium 版本较新，apt 的 chromedriver 版本不匹配 → 交给 Selenium Manager 自动匹配
# - 仅当用系统浏览器且未指定环境变量时，才用系统 chromedriver
driver = os.environ.get("MARCH7TH_DRIVER_PATH")
if not driver and not pw_chrome:
    driver = find_bin(["chromedriver"])
print("使用浏览器:", browser)
print("使用驱动:", driver or "(Selenium Manager 自动匹配)")

opts = Options()
opts.binary_location = browser
for a in ["--headless=new", "--no-sandbox", "--disable-dev-shm-usage", "--disable-gpu"]:
    opts.add_argument(a)
try:
    if driver:
        d = webdriver.Chrome(service=Service(driver), options=opts)
    else:
        d = webdriver.Chrome(options=opts)  # Selenium Manager 自动找/下驱动
    d.get("data:text/html,<title>m7a-arm64-ok</title><h1>OK</h1>")
    print("页面标题:", d.title)
    print("页面内容:", d.find_element("tag name", "h1").text)
    d.quit()
    print("SMOKE_TEST_OK")
except Exception as e:
    print("SMOKE_TEST_FAIL:", repr(e))
    raise
PY
if grep -q 'SMOKE_TEST_OK' "$RESULT"; then
  log "[PASS] arm64 chromium 可被 Selenium 驱动"
else
  log "[FAIL] chromium 驱动失败"; FAILED=1
fi

log "===== 结论 ====="
if [ "$FAILED" -eq 0 ]; then
  log "STAGE0_PASS — arm64 链路可用，可进入阶段 1"
else
  log "STAGE0_FAIL — 存在未通过项，需重新评估架构"
fi
exit "$FAILED"

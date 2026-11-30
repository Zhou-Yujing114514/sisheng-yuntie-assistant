#!/usr/bin/env bash
# 阶段②：容器内源码部署三月七小助手（不 fork，跟随官方更新）
#        使用 Chrome for Testing 官方 linux-arm64 chrome + driver（阶段0已验证）
# 运行位置：Termux（宿主），内部通过 proot-distro login 执行。

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SETUP_DIR}/lib/common.sh"

setup_assistant() {
  log "===== 阶段② 部署三月七助手 ====="

  # ---- 基础工具：git / curl / python / uv ----
  log "安装基础工具 ..."
  pkg_install "git curl ca-certificates python3 python3-pip"
  in_container "command -v uv >/dev/null 2>&1 || python3 -m pip install --break-system-packages -q uv" \
    || die "uv 安装失败"

  # ---- 拉取源码（含子模块）----
  # 需求⑤：跟随官方更新，不定死版本；每次安装都尝试更新并记录版本，
  # 以便上游为适配星铁更新而变动时我们能同步跟进，避免依赖/指令报错。
  if in_container "test -d ${M7A_DIR}/.git"; then
    log "助手源码已存在，检查并跟进上游更新 ..."
    local old_head new_head
    old_head="$(in_container "cd ${M7A_DIR} && git rev-parse --short HEAD 2>/dev/null" || true)"
    in_container "cd ${M7A_DIR} && git fetch origin ${M7A_REF} && git pull --ff-only origin ${M7A_REF}" \
      || warn "上游更新失败（保留现有版本，稍后可重试 manage.sh update）"
    new_head="$(in_container "cd ${M7A_DIR} && git rev-parse --short HEAD 2>/dev/null" || true)"
    if [ "$old_head" != "$new_head" ]; then
      log "助手已更新：$old_head → $new_head（需重新 uv sync）"
      in_container "cd ${M7A_DIR} && uv sync --only-group docker" || warn "更新后依赖同步失败"
    else
      log "助手已是最新版本（$new_head）"
    fi
  else
    log "克隆助手源码（含子模块）..."
    in_container "git clone --depth 1 --recurse-submodules --shallow-submodules -b ${M7A_REF} ${M7A_REPO} ${M7A_DIR}" \
      || die "助手源码克隆失败"
  fi

  # 记录当前版本到本地文件，便于审计/排障
  in_container "cd ${M7A_DIR} && echo \"\$(git rev-parse HEAD) \$(git log -1 --format=%cd --date=iso) origin/${M7A_REF}\" > /root/yuntie-m7a-version.txt" \
    || warn "版本记录写入失败（非致命）"

  # ---- Python 依赖（docker 组，无 GUI/Windows 专属包）----
  log "同步 Python 依赖 ..."
  in_container "cd ${M7A_DIR} && uv sync --only-group docker" \
    || die "uv sync 失败"

  # ---- i18n 编译（尽力而为，非浏览器链路必需）----
  in_container "cd ${M7A_DIR} && uv run --with polib python -m tools.i18n compile" \
    || warn "i18n 编译失败（不影响核心链路）"

  # ---- OCR 模型 ----
  in_container "cd ${M7A_DIR} && M7A_DATA_DIR=${M7A_DATA} uv run --only-group docker python build.py --task ocr" \
    || warn "OCR 下载失败（首次运行会自动重试）"

  # ---- 浏览器：Chrome for Testing 官方 arm64（版本天然配套）----
  setup_browser

  # ---- 云游戏后端环境变量（写入 profile，长期生效）----
  in_container "cat > /etc/profile.d/yuntie-m7a.sh <<'EOF'
export MARCH7TH_BROWSER_TYPE=chromium
export MARCH7TH_BROWSER_PATH=${M7A_DIR}/browser/chrome
export MARCH7TH_DRIVER_PATH=${M7A_DIR}/browser/chromedriver
export M7A_DATA_DIR=${M7A_DATA}
EOF"
  ok "云游戏后端环境变量已写入 /etc/profile.d"

  log "===== 阶段② 完成：助手源码 + 浏览器 + OCR 就绪 ====="
}

setup_browser() {
  log "下载 Chrome for Testing 官方 linux-arm64 chrome + chromedriver ..."
  in_container "cd ${M7A_DIR} && mkdir -p browser && python3 - <<'PY'
import json, urllib.request, zipfile, io, os, sys
url='https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions-with-downloads.json'
try:
    d=json.load(urllib.request.urlopen(url, timeout=30))
except Exception as e:
    print('WARN: 无法获取版本清单', e); sys.exit(0)
ch=d['channels']['Stable']; ver=ch['version']
print('Chrome for Testing 版本:', ver)
for key,dest in (('chrome','chrome'),('chromedriver','chromedriver')):
    link=next((x['url'] for x in ch['downloads'].get(key,[]) if x['platform']=='linux-arm64'), None)
    if not link:
        print('WARN: 无 arm64 包', key); continue
    print('下载', key, link)
    data=urllib.request.urlopen(link, timeout=180).read()
    z=zipfile.ZipFile(io.BytesIO(data))
    for n in z.namelist():
        if n.endswith('/'+dest) or n==dest:
            target=os.path.join('browser', dest)
            with open(target,'wb') as f: f.write(z.read(n))
            os.chmod(target, 0o755)
            print('installed', target)
PY" || warn "浏览器下载失败（可手动放置到 ${M7A_DIR}/browser/）"

  if in_container "test -x ${M7A_DIR}/browser/chrome"; then
    ok "Chrome for Testing arm64 就绪"
  else
    warn "未找到 chrome，启动前请手动放置"
  fi
}

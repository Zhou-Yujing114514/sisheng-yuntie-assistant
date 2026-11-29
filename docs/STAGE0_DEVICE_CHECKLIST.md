# 阶段 0 · 真机验证清单（XP31A / Termux proot）

> 云端 GitHub Actions 验证的是"原生 arm64 Linux"，真机验证的是"Termux proot 容器"。
> 两者环境不同，**真机这关也必须过**。请按顺序做，把每步结果发回。

---

## 准备

- XP31A 平板，Android 10，联网
- 装好 **Termux**（从 GitHub 官方源装，别混 F-Droid 的）
- 电池 50%+

## 步骤

### ① 装 proot-distro 与 Debian
在 Termux 里依次执行：
```sh
pkg update && pkg upgrade -y
pkg install -y proot-distro
proot-distro install debian
```
预期：`proot-distro list` 能看到 debian。

### ② 进容器，确认架构
```sh
proot-distro login debian
uname -m
```
预期输出：**`aarch64`**（这是 arm64 的关键证据）。

### ③ 装系统依赖
容器里执行（用国内源）：
```sh
apt update && apt install -y \
  chromium chromium-driver git curl \
  libgl1 libglib2.0-0 libnss3 libfontconfig1 \
  libx11-6 libx11-xcb1 libxcb1 libxcomposite1 \
  libxdamage1 libxrandr2 libxkbcommon0 \
  libatk1.0-0 libatk-bridge2.0-0 libcups2 \
  libdrm2 libgbm1 libasound2 \
  libpangocairo-1.0-0 libpango-1.0-0 libgtk-3-0 \
  fonts-noto-cjk
chromium --version
```
> 若你的容器是 **Ubuntu 24.04**，`libasound2` 要改成 `libasound2t64`；Debian 12 用上面的 `libasound2` 即可。

### ④ 装 Python + uv
```sh
apt install -y python3 python3-pip
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.local/bin/env
uv --version
```

### ⑤ 跑通助手 CLI（无需扫码的部分）
```sh
git clone --depth 1 https://github.com/moesnow/March7thAssistant.git
cd March7thAssistant
git submodule update --init --recursive --depth 1
uv sync --only-group docker
python -m tools.i18n compile
python main.py --version
python main.py --list | head -30
```

### ⑥ Selenium 冒烟测试（最关键）
设置 arm64 浏览器环境变量后跑：
```sh
export MARCH7TH_BROWSER_TYPE=chromium
export MARCH7TH_BROWSER_PATH=/usr/bin/chromium
export MARCH7TH_DRIVER_PATH=/usr/bin/chromedriver
python -c "
from selenium import webdriver
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.chrome.service import Service
import os
o=Options(); o.binary_location=os.environ['MARCH7TH_BROWSER_PATH']
for a in ['--headless=new','--no-sandbox','--disable-dev-shm-usage','--disable-gpu']: o.add_argument(a)
d=webdriver.Chrome(service=Service(os.environ['MARCH7TH_DRIVER_PATH']), options=o)
d.get('data:text/html,<title>ok</title><h1>OK</h1>')
print('TITLE:',d.title,'BODY:',d.find_element('tag name','h1').text)
d.quit()
print('SMOKE_TEST_OK')
"
```
预期：打印 `SMOKE_TEST_OK`。

---

## 结果回报模板

请把下面这些发回（截图或文字都行）：

| 步骤 | 预期 | 你的实际结果 |
|---|---|---|
| ② uname -m | `aarch64` | ? |
| ③ chromium --version | 有版本号 | ? |
| ④ uv --version | 有版本号 | ? |
| ⑤ --version / --list | 版本号 / 28 个任务 | ? |
| ⑥ SMOKE_TEST_OK | 通过 | ? |

**任何一步报错，把错误原文发回**，不要自行绕过。

---

## 已知风险提示

- proot 里 Chromium 可能因权限/sandbox 报错——脚本已加 `--no-sandbox`；
- Termux 在 Android 10 上后台稳定，但切到后台可能被系统回收，正式用需前台服务保活（阶段 2 处理）；
- 真机网络需能访问米哈游站点，扫码登录才能完成（云构建环境无法验证这一项）。

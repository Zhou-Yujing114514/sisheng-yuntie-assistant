# arm64 浏览器驱动踩坑记录

> 阶段 0 云验证过程中遇到并解决的环境问题。这些是 **Ubuntu 24.04 runner 特有**的坑，
> 真机 Termux/Debian proot 大多不会遇到，但记录备查。

## 问题链与解法

| # | 现象 | 根因 | 解法 |
|---|---|---|---|
| 1 | `E: Package 'libasound2' has no installation candidate` | Ubuntu 24.04 完成 t64 迁移，`libasound2` 变虚拟包 | 改用 `libasound2t64` |
| 2 | `ModuleNotFoundError: polib` | `uv sync --only-group docker` 未带入 include 的 i18n 组 | 显式 `uv run --only-group i18n`；且 i18n/OCR 非核心验证，改为尽力而为 |
| 3 | 验证脚本 `python` 找不到依赖 | 系统 python ≠ uv 的 `.venv` python | 把 `.venv/bin` 加进 PATH |
| 4 | `ImportError: cannot import cloud_game from module.game.cloud` | `cloud_game` 在 `module.game` 包导出，不在 `.cloud` 模块 | 改用 `CloudGameController._get_platform_dir()` |
| 5 | `no chrome binary at /usr/bin/chromium` | Ubuntu 24.04 的 chromium 是 snap 过渡包（`/snap/bin/chromium`），Selenium 驱动不了 | 弃用 snap chromium |
| 6 | Playwright chromium + apt chromedriver → `Chrome instance exited` | 浏览器与驱动版本不匹配 | 版本必须配套 |
| 7 | Selenium Manager → `Unsupported platform/architecture combination: linux/aarch64` | **Selenium Manager 不支持 arm64 自动下驱动** | 手动下载匹配的 arm64 chromedriver |
| 8 | 最终方案 | — | 用 **Chrome for Testing** 官方 `linux-arm64` 的 chrome + chromedriver（版本天然匹配） |

## 关键结论

1. **arm64 上助手本体完全可用**（平台识别、CLI、任务列表、云后端都通过）。
2. 浏览器驱动的唯一正解：**Chrome for Testing 官方 arm64 包，chrome + driver 一起下，版本一致**。
   ```bash
   curl -sL https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions-with-downloads.json
   # 取 channels.Stable.downloads.chrome / chromedriver 中 platform == linux-arm64 的 url
   ```
3. 这条路正好和项目 Dockerfile 在 x86 上的做法一致（下载 Chrome for Testing），只是换成 arm64 平台。
4. 真机 Termux/Debian 的 chromium 是普通 deb 包（非 snap），且 `chromium` + `chromium-driver` 同版本安装，问题更少。真机按 `STAGE0_DEVICE_CHECKLIST.md` 验证。

## 对 App 设计的启示

- App 内置环境时，应携带**配套的 chrome + chromedriver**（从 Chrome for Testing 下 arm64 版），
  而不是依赖系统 chromium——避免 snap/版本不匹配问题。
- 或参考官方 Dockerfile 的 `build.py --task browser` 思路，按架构下载对应平台浏览器。

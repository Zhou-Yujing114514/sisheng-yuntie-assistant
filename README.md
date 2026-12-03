# 四生云铁助手（Android 版）

![Stage0 · arm64 可行性验证](https://github.com/Zhou-Yujing114514/sisheng-yuntie-assistant/actions/workflows/stage0-arm64.yml/badge.svg)
![Stage1 · 容器脚本自检](https://github.com/Zhou-Yujing114514/sisheng-yuntie-assistant/actions/workflows/stage1-scripts.yml/badge.svg)
![Build · Android APK](https://github.com/Zhou-Yujing114514/sisheng-yuntie-assistant/actions/workflows/build-apk.yml/badge.svg)

> 帮助 Android 8/9/10 的"封闭"定制系统（如 Seewo 学生平板）上的开拓者，通过 Arm64 Linux 容器运行三月七小助手（星铁代肝工具）。

**状态：✅ 阶段 0 / 1 / 2 均已完成：**
- **阶段 0**：arm64 助手本体 + 浏览器链路云端实测通过（`STAGE0_PASS`）。
- **阶段 1**：容器部署脚本套件完成（6 步初始化 + 管理 CLI），自检通过（`STAGE1_PASS`）。
- **阶段 2**：Flutter App 骨架完成，`flutter analyze` 零问题、`flutter test` 通过；
  可安装的 release APK 由 [Build · Android APK](.github/workflows/build-apk.yml) 云构建产出。
- **待真机验证**：米游社扫码登录、Termux proot 实跑（云端无法替代，见真机清单）。

---

## 它能做什么

- 在 App 内启动一个 **免 root** 的 Arm64 Linux 容器（Ubuntu / Debian / Alpine 三选一）
- 容器内自动部署三月七小助手 + 桌面环境 + VNC
- 两种操作方式：
  - **VNC 直接操作**：1920×1080 强制横屏，直接操作容器内助手
  - **代理仪表盘**：App 侧控制面板 + 顶部 VNC 实时预览 + 终端页
- Linux 容器完全开放，可自由使用

## 为什么不直接用官方 App

三月七小助手 Android 版（截至 2026-11-30）只支持 **root 设备** 或 **Android 11+ 无线调试**。大量 Android 8/9/10 的定制系统设备被挡在门外。本项目从 Linux 容器层绕过这个限制。

---

## ⚠️ 重要安全须知

> - **容器内 root 密码与 VNC 密码在首次安装时随机生成**，不再是固定值（审计修复 P2-1）。
> - VNC 密码存于 Termux 私有目录 `~/.yuntie/vnc.info`（不写公共 Download），App 通过 RUN_COMMAND 临时读取、读后即删；可在向导页/VNC 页查看连接信息。
> - **请勿将 VNC 服务暴露到公网**（仅本机/局域网使用）。
> - 若忘记密码，可在管理 CLI 查看，或删除 App 重装以重新生成。

---

## 文档

| 文档 | 内容 |
|---|---|
| [需求规格书](docs/REQUIREMENTS.md) | 手写稿转录的完整需求（5 项已全部确认，需求冻结） |
| [技术方案](docs/TECH_DESIGN.md) | 架构、选型、实施路线、风险登记 |
| [阶段 0 真机验证清单](docs/STAGE0_DEVICE_CHECKLIST.md) | 在 XP31A / Termux proot 上验证 arm64 链路 |
| [阶段 0 云验证工作流](.github/workflows/stage0-arm64.yml) | GitHub 免费 arm64 runner 自动验证（✅ 已通过） |
| [arm64 浏览器踩坑记录](docs/ARM64_BROWSER_NOTES.md) | snap/Selenium Manager/驱动版本问题与解法 |
| [容器脚本套件](container/README.md) | 6 步初始化 + 管理 CLI（阶段 1 产物） |
| [阶段 1 自检工作流](.github/workflows/stage1-scripts.yml) | 容器脚本语法/逻辑自检（✅ 已通过） |
| [Flutter App 源码](app/) | 蓝白主题 / 向导 / VNC / 仪表盘（阶段 2 产物） |
| [APK 云构建工作流](.github/workflows/build-apk.yml) | 云端产出可安装的 release APK（正式签名 + SHA256SUMS） |
| [更新日志](CHANGELOG.md) | 每个版本改了什么 |
| [私钥保管与轮换](docs/PRIVATE_KEY.md) | 加密日志私钥的保管、解密与轮换 |
| [兼容性与最低系统版本](docs/COMPATIBILITY.md) | 最低 Android 7.0 / arm64 / 已知限制 |

**仓库原名** `yuntie-assistant`，已更名为 `sisheng-yuntie-assistant`（与项目名对齐）。

## 快速开始

0. **已构建 APK**：可直接从 [Release v0.1.0 直链](https://github.com/Zhou-Yujing114514/sisheng-yuntie-assistant/releases/download/v0.1.0/sisheng-yuntie-assistant-v0.1.0.apk) 下载安装（约 46.7MB，arm64/armeabi/x86_64 多架构，
   SHA256 `93c24c9f01b945dc64578321b1362261976096a94eb7f138d558c11b58765705`，2026-12-03 安装链路端到端修复版）。
   校验文件：[SHA256SUMS.txt](https://github.com/Zhou-Yujing114514/sisheng-yuntie-assistant/releases/download/v0.1.0/SHA256SUMS.txt)（含方向自适应/加密日志 v2/协议同意/实时滚动/换源升级/后台保活/原创图标 + 42 项审计修复 + 安装链路 4×P0 修复）。
   亦可在 Actions → `Build · Android APK` → 最新运行 → 下载 `apk-release` 制品。
1. **拿 APK**：点击上方 Release 直链，或进入 Actions → `Build · Android APK` → 最新运行 → 下载 `apk-release` 制品。
2. **安装前置**：设备上先装 Termux，并执行 `pkg update && pkg install -y proot-distro git curl` 与 `termux-setup-storage`。
3. **初始化**：打开 App，按 6 步向导操作；第②步「一键安装」会下发容器脚本，等待拉取完成。
4. **扫码登录**：进入 VNC 画面，启动助手图形界面，用米游社 APP 扫码（App 不接触账号密码）。
5. **日常使用**：主页选「VNC 直接处理」或「代理仪表盘」。

---

## 致谢与参考仓库

本项目站在以下开源项目的肩膀上，特此列出参考仓库（开拓者可前往了解原项目）：

| 项目 | 仓库 | 本项目参考点 |
|---|---|---|
| Termux | https://github.com/termux/termux-app | Android 上的终端环境与 proot-distro 容器基础 |
| termux-proot-distro | https://github.com/termux/proot-distro | 免 root 运行 Arm64 Linux 发行版 |
| ServerBox | https://github.com/lollipopkit/flutter_server_box | Flutter 服务端管理 App 的架构与仪表盘交互 |
| 三月七小助手 | https://github.com/moesnow/March7thAssistant | 容器内部 automations 核心（本项目不 fork，跟随官方更新） |
| bVNC / remote-desktop-clients | https://github.com/iiordanov/remote-desktop-clients | VNC 客户端原生实现参考 |

> **本仓库由 WorkBuddy AI 辅助完成**——需求整理、技术方案、容器脚本、Flutter App 与云构建工作流均在 WorkBuddy 协助下产出。
> [WorkBuddy](https://www.workbuddy.cn/) 是一款能写代码、查资料、做文档与自动化的 AI 助手，欢迎体验。

---

## 许可与声明

- 本项目为**非官方**、非商业的社区实验性项目，与米哈游、三月七小助手官方无关联。
- 用户协议见 [TERMS.md](TERMS.md)，隐私政策见 [PRIVACY.md](PRIVACY.md)。
- 使用第三方组件（Termux、proot-distro、三月七小助手、bVNC 等），各遵循其原始许可证。

---

## 开发路线

见 `docs/TECH_DESIGN.md` 第四节。阶段 0（可行性）/ 阶段 1（容器脚本）/ 阶段 2（App 骨架）已完成；
剩余为**真机验证**（扫码登录、proot 实跑）与按需打磨（VNC 引擎原生注入、终端页完善）。

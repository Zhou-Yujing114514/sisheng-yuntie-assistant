# 四生云铁助手（Android 版）

![Stage0 · arm64 可行性验证](https://github.com/Zhou-Yujing114514/sisheng-yuntie-assistant/actions/workflows/stage0-arm64.yml/badge.svg)

> 帮助 Android 8/9/10 的"封闭"定制系统（如 Seewo 学生平板）用户，通过 Arm64 Linux 容器运行三月七小助手（星铁代肝工具）。

**状态：✅ 阶段 0 云端验证通过** — arm64 上助手本体 + 浏览器链路已实测可用（run 46277786641，`STAGE0_PASS`）。
**下一步**：阶段 1 容器脚本；真机 Termux proot 验证并行进行。代码骨架待实现。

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

> **容器内 root 密码固定为：`sswwgzs123`**
>
> VNC 密码同样为：`sswwgzs123`
>
> - 请勿修改密码（改错可能导致无法恢复，必要时删掉 App 重装）
> - **请勿将 VNC 服务暴露到公网**（仅本机使用）
> - 这是为简化老设备使用而设的固定凭证，仅用于本地环境，不要在其他地方复用此密码

---

## 文档

| 文档 | 内容 |
|---|---|
| [需求规格书](docs/REQUIREMENTS.md) | 手写稿转录的完整需求（5 项已全部确认，需求冻结） |
| [技术方案](docs/TECH_DESIGN.md) | 架构、选型、实施路线、风险登记 |
| [阶段 0 真机验证清单](docs/STAGE0_DEVICE_CHECKLIST.md) | 在 XP31A / Termux proot 上验证 arm64 链路 |
| [阶段 0 云验证工作流](.github/workflows/stage0-arm64.yml) | GitHub 免费 arm64 runner 自动验证（✅ 已通过） |
| [arm64 浏览器踩坑记录](docs/ARM64_BROWSER_NOTES.md) | snap/Selenium Manager/驱动版本问题与解法 |

**仓库原名** `yuntie-assistant`，已更名为 `sisheng-yuntie-assistant`（与项目名对齐）。

---

## 许可与声明

- 本项目为**非官方**、非商业的社区实验性项目，与米哈游、三月七小助手官方无关联。
- 用户协议见 [TERMS.md](TERMS.md)，隐私政策见 [PRIVACY.md](PRIVACY.md)。
- 使用第三方组件（Termux、proot-distro、三月七小助手、bVNC 等），各遵循其原始许可证。

---

## 开发路线

见 `docs/TECH_DESIGN.md` 第四节。**阶段 0 可行性验证未通过前，不建议投入后续开发。**

# 四生云铁助手 · Android 版技术方案

> 基于需求规格书（需求已确认）+ 2026-11-29 技术调研，给出可落地的架构与实施路线。

---

## 一、调研结论（先说三个关键点）

### ✅ 好消息 1：不需要 root，也不需要 fork 助手

| 事项 | 调研结果 |
|---|---|
| **免 root 跑 Linux** | Termux 的 `proot-distro` 可在**无 root、无内核模块、无 Docker** 的情况下跑完整 Ubuntu/Debian/Alpine（Arm64），从 Docker Hub/清华源拉镜像。 |
| **安卓版本** | 你的 **Android 10 恰好是 Termux 最稳定的版本**。反而 Android 12+ 因系统限制后台进程（32 进程上限）容易杀容器。 |
| **不需要 fork 三月七助手** | 官方 Release **确实没有 Linux Arm64 预编译包**（只有 Windows .zip/.7z 和 Android .apk），但**源码本身跨平台**：Dockerfile 内置 arm64 分支——自动 `apt install chromium chromium-driver` 并跳过 x86 内置浏览器下载；`cloud.py` 也有 `linux-arm64` 平台识别。正确做法是**源码部署**，不是 fork。 |

> 这一条直接砍掉了需求笔记里"fork 一个 Arm 版助手"的整个工作量。

### ⚠️ 硬伤 1：arm64 支持是"未验证"状态

- `cloud.py` 里 `linux-arm64` 分支注释明确写着 `# 未验证`；
- 官方 arm64 Docker 构建路径是跳过内置浏览器的，走系统 `chromium`。
- **必须实测**：在 arm64 容器里，系统 chromium + chromedriver 能否驱动云游戏页面。这是整个方案的成败关键，建议**第一阶段就先验证这一条**。

### ✅ 硬伤 2：云游戏登录——已确认方案（用户去 VNC 扫码）

- 云游戏后端登录只有**米游社 APP 扫码**一条路（代码里无密码输入框）；
- **用户确认方案**：让用户进入 VNC 界面，看到助手显示的二维码后，用手机米游社 APP 扫码完成登录；
- App 侧**不收集、不中转任何账号密码**，仅提供 VNC 画面呈现；
- 沙箱环境无法访问 `passport.mihoyo.com`，但**用户真机网络通常可以**，需在真机验证。

---

## 二、总体架构

```
┌─────────────────────────────────────────────┐
│           Android App（Flutter 外壳）          │
│  ┌───────────────────────────────────────┐  │
│  │ UI：仿三月七助手，粉白 → 蓝白            │  │
│  │ 手机/平板自适应（横屏布局+侧边导航栏）    │  │
│  └───────────────────────────────────────┘  │
│  ┌──────────────┬────────────────────────┐  │
│  │ 模式A        │ 模式B                   │  │
│  │ VNC 全屏客户端 │ 代理仪表盘              │  │
│  │              │ ├ 顶部 VNC 实时预览窗    │  │
│  │              │ ├ 控制指令按钮           │  │
│  │              │ └ 终端页（SSH 风格）      │  │
│  └──────────────┴────────────────────────┘  │
│  ┌───────────────────────────────────────┐  │
│  │ 容器管理 / 前台服务 / 通知 / 权限申请     │  │
│  └───────────────────────────────────────┘  │
└───────────────────┬─────────────────────────┘
                    │ 调用 Termux 命令
┌───────────────────▼─────────────────────────┐
│   Termux（App 内集成或作为前置依赖）            │
│   └─ proot-distro ── 免 root 容器             │
│      ┌───────────────────────────────────┐   │
│      │ Linux Arm64 (Ubuntu/Debian/Alpine)│   │
│      │  ├ 三月七助手源码 (uv sync)         │   │
│      │  ├ chromium + chromium-driver      │   │
│      │  ├ RapidOCR (det/cls/rec)          │   │
│      │  └ XFCE + TigerVNC :1 (1920×1080)  │   │
│      └───────────────────────────────────┘   │
└──────────────────────────────────────────────┘
```

---

## 三、技术选型

| 模块 | 选型 | 理由 |
|---|---|---|
| App 外壳 | **Flutter** | 参考 `flutter_server_box`（ServerBox）架构成熟；一套代码适配手机/平板；UI 易仿三月七助手改蓝白 |
| Linux 容器 | **Termux + proot-distro** | 免 root；用户安卓 10 稳定支持；支持 Ubuntu/Debian/Alpine 三选一 |
| VNC 客户端 | **移植 bVNC**（`iiordanov/remote-desktop-clients`，GPL-3.0，2548★）或 Flutter 版 `dart_vnc` | bVNC 成熟、功能全、Android 原生；dart_vnc 纯 Dart 但星数少（6★）需大量打磨。**推荐 bVNC 移植** |
| 助手部署 | **源码 + uv sync + 系统 chromium** | 无需 fork；跟随官方更新 |
| 终端页 | 复用 ServerBox 的 SSH 页面思路 | 需求明确要求 |
| 中文环境 | 容器内装 `fonts-noto-cjk` + `locales`，设 `LANG=zh_CN.UTF-8` | 避免豆腐块 |

---

## 四、实施路线图（按依赖顺序）

> **阶段 0 执行方式**：采用 GitHub 云构建（免费 arm64 runner `ubuntu-24.04-arm`），
> 见 `.github/workflows/stage0-arm64.yml` + `scripts/stage0_verify.sh`。
> 真机 proot 环境另需按 `STAGE0_DEVICE_CHECKLIST.md` 验证。

### 阶段 0 · 可行性验证（最高优先级，先做）

**✅ 云端已全部通过（GitHub arm64 runner，run 46277786641，结论 `STAGE0_PASS`）：**

| 检查项 | 结果 |
|---|---|
| 架构 `aarch64` / 平台目录 `linux-arm64` | ✅ |
| 版本 v2026.11.30 | ✅ |
| 28 个任务列表（含货币战争） | ✅ |
| `control_backend: cloud`（云游戏后端） | ✅ |
| Selenium 驱动 arm64 Chrome 打开页面（`SMOKE_TEST_OK`） | ✅ |

> 关键结论：**arm64 链路完全可用**。浏览器用 Chrome for Testing 官方 `linux-arm64` 包
> （chrome + chromedriver 版本配套）即可驱动，详见 `ARM64_BROWSER_NOTES.md`。

- [x] 在 arm64 Linux 上跑通三月七助手源码
- [x] 验证 `python main.py --status` 识别 `control_backend: cloud`
- [x] 验证 arm64 Chrome 能被 Selenium 驱动
- [ ] 验证米游社扫码登录在真机网络下可完成（真机清单，云端无法验证）
- **云端阶段 0 通过 → 可进入阶段 1；真机验证并行进行**

### 阶段 1 · 容器与初始化脚本 ✅ 已完成
- [x] proot-distro 安装三发行版的脚本（国内源）— `container/lib/distro.sh`
- [x] 助手源码部署脚本（git clone + uv sync + OCR）— `container/lib/assistant.sh`
- [x] XFCE + TigerVNC 安装与自启配置（1920×1080）— `container/lib/desktop.sh`
- [x] 中文环境配置（字体 + locale）— `container/lib/distro.sh`
- [x] 清理逻辑：仅删安装缓存，**保留 XFCE + TigerVNC** — `container/lib/cleanup.sh`
- [x] 统一入口 `install.sh` + 管理 CLI `manage.sh`
- [x] 云自检 `STAGE1_PASS`（`scripts/stage1_verify.sh`）

### 阶段 2 · Flutter App 骨架 ✅ 已完成
- [x] 项目初始化、蓝白主题、响应式布局（手机/平板自适应）— `app/lib/theme.dart`、`home.dart`
- [x] 首次启动向导（6 步初始化流程）— `app/lib/pages/wizard.dart`
- [x] 权限申请（通知/后台/存储）— `app/lib/pages/wizard.dart` + `MainActivity.kt`
- [x] 前台服务保活桥接 — `app/lib/services/bridge.dart` + `MainActivity.kt`
- [x] `flutter analyze` 零问题、`flutter test` 通过
- [x] APK 云构建工作流 — `.github/workflows/build-apk.yml`

### 阶段 3 · VNC 与仪表盘 ✅ 主体完成（原生注入待真机）
- [x] 模式 A：全屏 VNC 页面骨架 + 内置电脑键盘 — `app/lib/pages/vnc.dart`、`virtual_keyboard.dart`
- [x] 模式 B：代理仪表盘（顶部预览窗 + 指令按钮 + 终端页）— `app/lib/pages/dashboard.dart`
- [x] 内置电脑键盘切换逻辑
- [ ] bVNC 原生视图注入 / 按键注入（需真机集成，当前为桥接占位）

### 阶段 4 · 文案与合规 ✅ 已完成
- [x] 用户协议、隐私政策 — `TERMS.md`、`PRIVACY.md` + App 内展示
- [x] 首次使用提示框 + "不再提示"逻辑 — `app/lib/widgets/notice_dialog.dart`
- [x] README（仅说明密码随机生成机制，不含具体值）

---

## 五、风险登记

| 风险 | 等级 | 应对 |
|---|---|---|
| arm64 云游戏浏览器未验证 | 🔴 高 | 阶段 0 优先验证；失败则改走 ADB 后端或换 arm64 浏览器方案 |
| proot 容器性能（XFCE+VNC+浏览器） | 🟠 中 | 用轻量 XFCE 配置；必要时砍掉桌面环境走无头模式 + 二维码推送 |
| Termux 后台被杀 | 🟠 中 | 前台服务 + 通知常驻 + 电池优化白名单引导 |
| bVNC 是 GPL-3.0 | 🟡 低 | 项目需开源（本就是开源项目，影响可控） |
| 扫码登录依赖真机网络 | 🟠 中 | 真机实测；提供二维码图片保存/推送兜底 |

---

## 六、下一步（需求已冻结）

1. ✅ 5 个待澄清问题已确认（见 REQUIREMENTS.md 第五节）；
2. 按**阶段 0** 开始实测——在 arm64 容器里跑通助手 + 系统 chromium，**这一关过了后面才有意义**；
3. 阶段 0 通过后，再依次推进容器脚本、Flutter App、VNC 集成。

# 更新日志（CHANGELOG）

本项目版本号以 `app/pubspec.yaml` 的 `version` 为唯一来源，
CI 构建时通过 `--dart-define=APP_VERSION` 注入 App「关于」页，避免双份维护。

## v0.1.2（2026-12-03，安装链路端到端修复）· 已发布

- 构建：GitHub Actions `Build · Android APK` 云端成功出包（`flutter analyze` 阻断 + `flutter test` + 签名构建 + `SHA256SUMS.txt` 全绿）。
- APK SHA256：`93c24c9f01b945dc64578321b1362261976096a94eb7f138d558c11b58765705`。

依据第二轮审查（4×P0 + 9×P1/P2）——上一版虽通过静态自检，但安装链路实际从未打通：

- **P0-1**：`install.sh` 只 source `common.sh`，四个 `setup_*` 函数未定义 → 补 4 行 source + 函数存在性断言。
- **P0-2**：Termux `RUN_COMMAND` 是 Service，却用 `startActivity` → 改 `startService` + `setClassName("com.termux","com.termux.app.RunCommandService")`。
- **P0-3**：Manifest 缺 `com.termux.permission.RUN_COMMAND` → 补声明 + 动态申请。
- **P0-4**：`exec/status` 恒返回假 `"OK"` → 命令 stdout/stderr 重定向到公共交换目录结果文件，App 轮询读真实输出；`install.done` 标志驱动向导完成校验。
- **P1-5**：容器脚本从未下发到 Termux → 打进 APK assets，首次运行 `deployScripts()` 写入 Termux home。
- **P1-6**：发行版选择无效 → `startInstall` 透传 `DISTRO`/`USE_MIRROR`。
- **P1-7**：Alpine 无 bash → 按发行版选 `sh`/`bash`；`sendCommand` 读 `distro.txt` 选 shell。
- **P1-8**：`--step` 名称不匹配 → 统一短 id map，空格/等号/中文别名兼容。
- **P1-9**：VNC 密码明文落公共 Download → 只写 Termux 私有 `vnc.info`，App 经临时交换文件读后即删。
- **P1-10**：Ubuntu 22.04 pip22 不支持 `--break-system-packages` → uv 改官方安装脚本。
- **P2-11/12/13**：CI 自检真正 source 并断言函数存在、加原生桥检查与 assets 一致性校验；修 3 处文档不符；助手指令固定 `--after-finish None`。

验证：`flutter analyze` 零问题、`flutter test` 3 项通过、`bash -n`/shellcheck 全过、`STAGE1_PASS`（含 P0 防回归断言）、`--step` 参数与分支实测正确。

## v0.1.1（2026-12-02，审计报告 42 项修复）· 已发布

- 构建：GitHub Actions `Build · Android APK` 云端成功出包（`flutter analyze` 阻断 + `flutter test` + 正式签名逻辑 + `SHA256SUMS.txt` 全部通过）。
- APK SHA256：`5c47ebb01264b8aa7a0b6459012767ac809b365e9f17f160322416b7662e42b7`。
- 说明：本轮未配置正式 keystore Secrets，CI 回退 debug 签名（日志有 `::warning`）；如需正式签名请按 `docs/PRIVATE_KEY.md` 之外的签名说明配置 `YUNTIE_KEYSTORE` 等 Secrets。

依据 `SishengYuntie-审计报告-20261202-3.html` 全量修复，四个阶段：

- **阶段 1（P0 断链）**：修复 `install.sh` 无参数 `unbound variable`；统一 MethodChannel 返回类型为 `String` 并取消吞异常；`sendCommand` 正确包裹 `proot-distro login ... uv run python main.py`；修复 Flutter 3.0 无 `BuildContext.mounted` 的兼容写法。
- **阶段 2（可观测性）**：安装日志多路径读取、向导按日志完成标志驱动、六步校验、权限回调落地、日志主存改私有目录。
- **阶段 3（安全）**：VNC 与 root 密码改为首次随机生成并持久化；命令白名单 + 危险命令二次确认；VNC `-localhost yes`；日志升级 AES-CBC+HMAC-SHA256 的 encrypt-then-MAC；正式签名支持（Secrets）；前台服务类型与兜底；浏览器流式下载、git 镜像回退。
- **阶段 4（工程化）**：shellcheck 与 `flutter analyze` 改为阻断；自有加解密往返测试；Prefs 原子初始化；版本号单一来源；Release 附 `SHA256SUMS.txt`；补齐私钥保管/轮换说明、最低系统版本说明。

## v0.1.0（2026-11-30，首个可安装版本）

- 阶段 0：arm64 助手本体 + Chrome for Testing 浏览器链路云端验证通过。
- 阶段 1：六步容器部署脚本 + 管理 CLI。
- 阶段 2：Flutter App 完整骨架（向导/主页/VNC/代理仪表盘/关于）。
- 贰次附加 11 条：方向自适应（VNC 强制横屏）、非对称加密日志、协议同意弹窗、换源与 apt/apk 升级、后台保活、上游跟踪、原创星轨图标、统一称呼「开拓者」、实时滚动安装日志。
- GitHub Actions 云构建 release APK，提供 Release 直链。

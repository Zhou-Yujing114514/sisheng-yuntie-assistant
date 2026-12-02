# 兼容性与最低系统版本

## 最低要求

| 项目 | 要求 | 说明 |
| --- | --- | --- |
| Android 版本 | **Android 7.0（API 24）起** | `minSdkVersion 24`；推荐 Android 8/9/10 |
| CPU 架构 | **arm64-v8a**（优先） | 容器与助手为 arm64；x86_64 可运行 App 但容器内助手需 arm64 转译，性能差 |
| 可用存储 | 建议 ≥ 4 GB 空闲 | 容器镜像、助手源码、Chrome for Testing、OCR 模型 |
| Termux | 需可安装 | 通过 `termux-setup-storage`  granting 存储权限 |

## 为什么是 7.0 起

- `minSdkVersion 24` 兼容到 Android 7.0；分区存储相关逻辑在私有目录与公共 Download 两处降级处理，
  Android 7/8 上公共目录可能不可写，但 App 私有目录始终可用（日志主存储）。
- 通知渠道、`POST_NOTIFICATIONS`（Android 13+）均以运行时判断处理，低版本不受影响。
- 前台保活服务在 Android 8+ 生效；Android 12+/14 的前台服务类型已按 `dataSync` 适配。

## 已知限制（非 bug，见 TECH_DESIGN.md）

- **VNC 实时画面内嵌**：当前 App 内不渲染 VNC 帧缓冲，仅提供连接信息与第三方 VNC 客户端入口；
  需在 VNC 页面用第三方 VNC 客户端（如 RealVNC / AVNC）连接。
- **真机专属验证**：米游社扫码登录、Termux proot 实跑、后台保活需在真实设备完成，
  云端 CI 只能验证脚本与编译，见 `STAGE0_DEVICE_CHECKLIST.md`。

## 构建版本约束

- Flutter 锁定 **3.0.5**（Dart 2.17），对应 `targetSdkVersion 31`。
  切勿升级到 Flutter ≥ 3.22（targetSdk 34 会触发 Android 14 前台服务类型崩溃）。
- 签名：release 支持正式 keystore（GitHub Secrets `YUNTIE_KEYSTORE` 等）；
  未配置时回退 debug 签名，仅供开发调试，不可上架或被同包名覆盖安装。

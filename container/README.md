# 四生云铁助手 · 容器脚本（Termux / proot-distro）

这套脚本在 **Termux 环境**中运行，用 `proot-distro` 免 root 拉起一个 Arm64 Linux 容器，
在容器内部署三月七助手 + XFCE + TigerVNC。对应需求文档「6 步初始化流程」。

## 目录结构

```
container/
├── config.sh              # 全局配置（密码、发行版、镜像源、路径）
├── install.sh             # 一键安装入口（编排 6 步）
├── manage.sh              # 日常管理 CLI（start/stop/status/vnc/shell...）
└── lib/
    ├── common.sh          # 公共函数：日志、容器内执行、发行版适配
    ├── distro.sh          # ① 安装容器 + root 账号 + 中文环境
    ├── assistant.sh       # ② 助手源码部署 + 浏览器 + OCR
    ├── desktop.sh         # ③ XFCE + TigerVNC（1920×1080）
    └── cleanup.sh         # ⑤ 清理缓存（保留 VNC/XFCE）
```

## 前置条件

在 Termux 中先执行：

```bash
pkg update && pkg install -y proot-distro git curl
termux-setup-storage        # 允许访问 /sdcard（写日志用）
```

## 一键安装

```bash
cd <脚本目录>
bash install.sh                        # 默认 Debian
DISTRO=ubuntu USE_MIRROR=aliyun bash install.sh
bash install.sh --step=② 部署助手      # 只跑某一步（调试）
```

发行版三选一：`debian` / `ubuntu` / `alpine`。三者的包管理器差异由 `common.sh` 的
`pkg_install()` 自动适配（apt / apk）。

## 日常管理

```bash
bash manage.sh status      # 容器 / VNC / 助手状态
bash manage.sh start       # 启动 VNC
bash manage.sh stop        # 停止 VNC
bash manage.sh vnc         # VNC 地址/端口/密码/分辨率
bash manage.sh assistant   # 容器内启动助手图形界面
bash manage.sh shell       # 进入容器 shell
bash manage.sh logs        # 查看日志
```

## 固定密码与安全（必读）

> 需求文档规定，以下密码固定，**切勿暴露到公网**：

| 项目 | 值 |
|---|---|
| 容器 root 密码 | `sswwgzs123` |
| VNC 密码 | `sswwgzs123` |

- 只用 root 单账号，不添加额外用户；
- 不要修改密码，也不要把 VNC 端口映射到公网；
- 若误操作导致不可恢复，卸载软件重装即可。

## 浏览器方案（阶段 0 已验证）

助手的云游戏后端依赖浏览器。arm64 上不能用 Ubuntu 的 snap chromium，
也不能靠 Selenium Manager 自动下驱动（不支持 linux/aarch64）。
本脚本采用 **Chrome for Testing 官方 `linux-arm64` 包**（chrome + chromedriver 版本天然配套），
这是阶段 0 云构建（run 46277786641）验证通过的方案，详见 `docs/ARM64_BROWSER_NOTES.md`。

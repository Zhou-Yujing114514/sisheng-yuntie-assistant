import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'pages/splash.dart';
import 'pages/wizard.dart';
import 'pages/home.dart';
import 'pages/vnc.dart';
import 'pages/dashboard.dart';
import 'pages/about.dart';

/// 用户协议 / 隐私政策正文（与仓库根目录 TERMS.md / PRIVACY.md 保持一致）。
const String kTerms = '''
四生云铁助手 · 用户协议（摘要）

1. 本软件为技术辅助工具，帮助用户在其自有安卓设备上通过 Linux 容器运行第三方开源项目
   「三月七小助手」。使用者须自行评估并遵守相关游戏的用户协议。
2. 本软件不收集、不存储、不中转任何游戏账号与密码。云游戏登录由用户在 VNC 画面内
   使用官方米游社 APP 扫码完成。
3. 容器 root 密码固定为 sswwgzs123，仅供本机使用，请勿暴露至公网。因用户自行暴露、
   修改或误操作导致的损失，本软件作者不承担责任。
4. 请勿删除容器内本软件所需文件；如需恢复，请卸载后重新安装。
5. 本软件按「现状」提供，不保证在特定设备上的可用性，且不用于任何商业或违法用途。
完整版本见仓库 TERMS.md。
''';

const String kPrivacy = '''
四生云铁助手 · 隐私政策（摘要）

1. 我们不收集个人信息：本软件在设备本地运行，不上传任何账号、密码、设备标识到我们的服务器。
2. 本地存储：初始化状态、提示偏好保存在应用本地（SharedPreferences）；运行日志保存在
   Termux 的 /sdcard 目录，用户可自行删除。
3. 第三方组件：容器内运行的三月七小助手为独立开源项目，其数据处理遵循该项目自身政策。
4. 网络访问：仅用于拉取 Linux 容器镜像、助手源码、浏览器与 OCR 模型（国内镜像源）。
5. 权限：仅申请通知、后台运行、文件存储权限，用于保活与日志，不用于其他目的。
完整版本见仓库 PRIVACY.md。
''';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 需求 4.3 / 模式 A：VNC 强制横屏
  SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const YuntieApp());
}

class YuntieApp extends StatelessWidget {
  const YuntieApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '四生云铁助手',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      initialRoute: '/',
      routes: <String, WidgetBuilder>{
        '/': (_) => const SplashPage(),
        '/wizard': (_) => const WizardPage(),
        '/home': (_) => const HomePage(),
        '/vnc': (_) => const VncPage(),
        '/dashboard': (_) => const DashboardPage(),
        '/about': (_) => const AboutPage(),
        '/terms': (_) => const DocPage(title: '用户协议', assetOrText: kTerms),
        '/privacy': (_) => const DocPage(title: '隐私政策', assetOrText: kPrivacy),
      },
    );
  }
}

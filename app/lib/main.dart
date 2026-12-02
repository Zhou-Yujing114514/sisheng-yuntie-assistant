import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'constants.dart';
import 'services/bridge.dart';
import 'pages/splash.dart';
import 'pages/agreement.dart';
import 'pages/wizard.dart';
import 'pages/home.dart';
import 'pages/vnc.dart';
import 'pages/dashboard.dart';
import 'pages/about.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 全局不锁方向：正常页面随系统陀螺仪自由旋转（横竖自适应）。
  // 仅 VNC 页面在 initState 临时锁横屏，退出时由 dispose 恢复自由旋转。
  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  // P2-11：await 保活服务启动并兜底异常，避免插件未就绪时静默失败。
  // 该调用失败不应阻断 App 启动，故单独 catch。
  try {
    await Bridge.startForegroundService();
  } catch (e) {
    debugPrint('[Main] 前台服务启动失败（不影响主流程）: $e');
  }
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
        '/agreement': (_) => const AgreementPage(),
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

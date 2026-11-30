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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 全局不锁方向：正常页面随系统陀螺仪自由旋转（横竖自适应）。
  // 仅 VNC 页面在 initState 临时锁横屏，退出时由 dispose 恢复自由旋转。
  SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  // 需求⑧⑨：启动前台保活服务，降低容器进程被系统回收的概率
  Bridge.startForegroundService();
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

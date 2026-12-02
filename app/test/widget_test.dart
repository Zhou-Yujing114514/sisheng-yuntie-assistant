// 冒烟测试（P2-9 修正）：
//  - shared_preferences mock 用当前 2.x 的 MethodChannel 名与返回值；
//  - 所有涉及命名路由的页面都包裹带 routes 的 MaterialApp，避免 pushNamed 找不到路由；
//  - 完整交互（MethodChannel 桥接 / 容器脚本）需在真机/模拟器验证。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisheng_yuntie/main.dart';
import 'package:sisheng_yuntie/pages/agreement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // shared_preferences 2.x 仍走该 MethodChannel；用稳定的 mock 返回值。
    const MethodChannel('plugins.flutter.io/shared_preferences')
        .setMockMethodCallHandler((MethodCall call) async {
      if (call.method == 'getAll') return <String, Object>{};
      if (call.method == 'setBool' || call.method == 'setString') return true;
      return null;
    });
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('App 启动显示四生云铁助手启动页', (WidgetTester tester) async {
    await tester.pumpWidget(const YuntieApp());
    // pumpt 首帧即渲染 splash 标题，不等待 900ms 定时跳转。
    expect(find.text('四生云铁助手'), findsWidgets);
    // 消费定时任务，避免 pending timer 报错（同意页也未同意，跳转后仍可见标题栏）。
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets('协议页需勾选同意才能继续', (WidgetTester tester) async {
    // 提供完整 routes，确保 _continue 里的 pushNamed 不会因缺路由抛错。
    await tester.pumpWidget(MaterialApp(
      home: const AgreementPage(),
      routes: <String, WidgetBuilder>{
        '/wizard': (_) => const Scaffold(body: Text('wizard')),
        '/home': (_) => const Scaffold(body: Text('home')),
      },
    ));
    expect(find.text('同意并继续'), findsOneWidget);
    const Key key = Key('agree_continue');
    final ElevatedButton before = tester.widget<ElevatedButton>(find.byKey(key));
    expect(before.onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    final ElevatedButton after = tester.widget<ElevatedButton>(find.byKey(key));
    expect(after.onPressed, isNotNull);
  });
}

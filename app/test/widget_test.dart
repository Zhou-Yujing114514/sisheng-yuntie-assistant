// 冒烟测试：验证 App 能启动并渲染启动页。
// 完整交互测试需在真机/模拟器上进行（涉及 MethodChannel 与容器脚本）。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisheng_yuntie/main.dart';
import 'package:sisheng_yuntie/pages/agreement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // mock SharedPreferences，避免测试环境缺少插件通道
    const MethodChannel('plugins.flutter.io/shared_preferences')
        .setMockMethodCallHandler((MethodCall call) async {
      if (call.method == 'getAll') return <String, Object>{};
      return null;
    });
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('App 启动显示四生云铁助手', (WidgetTester tester) async {
    await tester.pumpWidget(const YuntieApp());
    // 启动页渲染出标题
    expect(find.text('四生云铁助手'), findsWidgets);
    // 消费 900ms 定时跳转，避免 pending timer 导致测试失败
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets('协议页需勾选同意才能继续', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: AgreementPage()));
    // 未勾选时「同意并继续」不可用
    expect(find.text('同意并继续'), findsOneWidget);
    final key = find.byKey(const Key('agree_continue'));
    final enabled = tester.widget<ElevatedButton>(key).onPressed != null;
    expect(enabled, isFalse);
    // 勾选后可用
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    final enabledAfter = tester.widget<ElevatedButton>(key).onPressed != null;
    expect(enabledAfter, isTrue);
  });
}

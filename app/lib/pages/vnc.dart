import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bridge.dart';
import '../services/logger.dart';
import '../widgets/virtual_keyboard.dart';
import '../widgets/notice_dialog.dart';

/// 模式 A：VNC 全屏（1920×1080 强制横屏，鼠标式，内置电脑键盘）。
/// VNC 画面由原生 PlatformView（移植 bVNC）承载，这里做占位与桥接。
class VncPage extends StatefulWidget {
  const VncPage({Key? key}) : super(key: key);

  @override
  State<VncPage> createState() => _VncPageState();
}

class _VncPageState extends State<VncPage> {
  bool _keyboard = false;
  Map<String, dynamic> _info = <String, dynamic>{};

  @override
  void initState() {
    super.initState();
    // VNC 页面强制横屏
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _load();
  }

  @override
  void dispose() {
    // 离开 VNC 恢复自由旋转，正常页面随系统陀螺仪横竖自适应
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  Future<void> _load() async {
    final Map<String, dynamic> info = await Bridge.vncInfo();
    if (mounted) setState(() => _info = info);
    await Notice.showOnce(
      context: context,
      key: 'vnc_mode',
      title: 'VNC 操作提示',
      message: '画面固定 1920×1080 横屏，请勿自动适应。可用内置电脑键盘与输入法切换。云游戏登录请在画面内扫码。',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('VNC 直接处理'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.play_circle_outline),
            tooltip: '启动助手',
            onPressed: () async {
              await LogService.write('vnc', '用户点击启动助手');
              await Bridge.launchAssistant();
            },
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // 原生 VNC PlatformView 占位区（真机显示容器桌面）
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(Icons.desktop_windows, size: 80, color: Colors.white54),
                  const SizedBox(height: 12),
                  const Text('容器桌面（VNC）', style: TextStyle(color: Colors.white70, fontSize: 18)),
                  const SizedBox(height: 8),
                  Text(
                    '${_info['address'] ?? '127.0.0.1:5901'} · ${_info['geometry'] ?? '1920x1080'}',
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'VNC 引擎由原生层加载（AndroidView）',
                    style: TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          VirtualKeyboard(visible: _keyboard, onToggle: () => setState(() => _keyboard = !_keyboard)),
        ],
      ),
    );
  }
}

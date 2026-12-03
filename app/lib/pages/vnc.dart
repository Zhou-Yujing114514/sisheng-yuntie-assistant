import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/bridge.dart';
import '../services/logger.dart';
import '../widgets/virtual_keyboard.dart';
import '../widgets/notice_dialog.dart';

/// 模式 A：VNC 全屏（1920×1080 强制横屏，鼠标式，内置电脑键盘）。
/// VNC 画面由原生 PlatformView（移植 bVNC）承载，这里做占位与桥接。
/// 审计修复：P0-2 launchAssistant 返回 String；P1-15 提示时机；P2-10 不夸大「实时预览」；
///          P1-8 密码从原生读取（不再硬编码）；P2-19 恢复方向为具体值。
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
    // P2-19 修复：恢复为「跟随系统」用空列表更准确（values 含 portraitDown 会被强制成倒置竖屏）
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[]);
    super.dispose();
  }

  Future<void> _load() async {
    // P1-9：原生 vncInfo 通过 RUN_COMMAND 异步复制私有 vnc.info，
    // 首次可能为空，做有限次重试（最多 ~4 次）直到拿到密码。
    Map<String, dynamic> info = <String, dynamic>{};
    for (int i = 0; i < 4; i++) {
      info = await Bridge.vncInfo();
      if ((info['password'] ?? '').toString().isNotEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }
    if (mounted) setState(() => _info = info);
    // P1-15 修复：推迟到首帧之后
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Notice.showOnce(
        context: context,
        key: 'vnc_mode',
        title: 'VNC 操作提示',
        message: '画面固定 1920×1080 横屏，请勿自动适应。VNC 实时画面需在模式 A 用第三方 VNC 客户端'
            '（如 bVNC / RealVNC）连接 127.0.0.1:5901 查看；云游戏登录请在画面内扫码。',
        isMounted: () => mounted,
      );
    });
  }

  Future<void> _launchAssistant() async {
    await LogService.write('vnc', '用户点击启动助手');
    // P0-2 修复：返回 String
    final String r = await Bridge.launchAssistant();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(r.startsWith('OK') ? '助手启动指令已下发' : r)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String addr = _info['address'] ?? '127.0.0.1:5901';
    final String pwd = (_info['password'] ?? '').toString();
    final String geometry = _info['geometry'] ?? '1920x1080';
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('VNC 直接处理'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.play_circle_outline),
            tooltip: '启动助手',
            onPressed: _launchAssistant,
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
                  Text('$addr · $geometry', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  const SizedBox(height: 4),
                  // P2-10：明确告知未内置，不用「VNC 引擎由原生层加载」这种夸大文案
                  const Text('画面未内置：请用 VNC 客户端连接上方地址',
                      style: TextStyle(color: Colors.white38, fontSize: 11)),
                  const SizedBox(height: 12),
                  // P1-8：展示从原生读取的密码（不再硬编码），可一键复制
                  if (pwd.isNotEmpty)
                    TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: '$addr|$pwd'));
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('连接信息已复制：地址|密码')),
                        );
                      },
                      icon: const Icon(Icons.content_copy, size: 16, color: Colors.white54),
                      label: const Text('复制连接信息', style: TextStyle(color: Colors.white70)),
                    )
                  else
                    const Text('密码请在向导页「VNC 连接信息」中查看',
                        style: TextStyle(color: Colors.white38, fontSize: 11)),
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

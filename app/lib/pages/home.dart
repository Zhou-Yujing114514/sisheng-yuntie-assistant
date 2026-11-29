import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/bridge.dart';
import '../services/prefs.dart';
import '../widgets/notice_dialog.dart';

/// 主页：初始化后进模式选择。平板端自动切横屏布局 + 侧边导航栏。
class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _nav = 0;
  String _status = '检测中...';

  @override
  void initState() {
    super.initState();
    _refresh();
    _firstRunNotices();
  }

  Future<void> _refresh() async {
    final String s = await Bridge.status();
    if (mounted) setState(() => _status = s.trim().isEmpty ? '未知' : s);
  }

  Future<void> _firstRunNotices() async {
    await Notice.showOnce(
      context: context,
      key: 'container_safety',
      title: '容器安全须知',
      message: '容器 root 密码固定为 sswwgzs123，切勿暴露到公网；请勿删除容器内助手所需文件，否则需卸载重装。',
    );
  }

  void _openMode(String mode) {
    Prefs.setMode(mode);
    Navigator.of(context).pushNamed(mode == 'vnc' ? '/vnc' : '/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final bool tablet = MediaQuery.of(context).size.width >= 720;
    return Scaffold(
      appBar: AppBar(
        title: const Text('四生云铁助手'),
        actions: <Widget>[
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context).pushNamed('/about'),
          ),
        ],
      ),
      body: tablet ? _tabletLayout() : _phoneLayout(),
    );
  }

  Widget _phoneLayout() => ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _statusCard(),
          const SizedBox(height: 16),
          const Text('选择操作模式', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textMain)),
          const SizedBox(height: 8),
          _modeCard(
            icon: Icons.screen_share,
            title: '模式 A · VNC 直接处理',
            desc: '全屏进入容器桌面，直接操作小助手（1920×1080 强制横屏）',
            onTap: () => _openMode('vnc'),
          ),
          _modeCard(
            icon: Icons.dashboard_customize,
            title: '模式 B · 代理仪表盘',
            desc: '在 App 内用仪表盘发送指令，顶部含 VNC 实时预览窗',
            onTap: () => _openMode('dashboard'),
          ),
        ],
      );

  Widget _tabletLayout() => Row(
        children: <Widget>[
          NavigationRail(
            selectedIndex: _nav,
            onDestinationSelected: (int i) => setState(() => _nav = i),
            labelType: NavigationRailLabelType.all,
            destinations: const <NavigationRailDestination>[
              NavigationRailDestination(icon: Icon(Icons.home), label: Text('主页')),
              NavigationRailDestination(icon: Icon(Icons.terminal), label: Text('终端')),
              NavigationRailDestination(icon: Icon(Icons.info_outline), label: Text('关于')),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: _nav == 0
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: <Widget>[
                      _statusCard(),
                      const SizedBox(height: 20),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Expanded(child: _modeCard(
                            icon: Icons.screen_share,
                            title: '模式 A · VNC 直接处理',
                            desc: '全屏进入容器桌面，直接操作小助手',
                            onTap: () => _openMode('vnc'),
                          )),
                          Expanded(child: _modeCard(
                            icon: Icons.dashboard_customize,
                            title: '模式 B · 代理仪表盘',
                            desc: 'App 内仪表盘发送指令，含 VNC 预览窗',
                            onTap: () => _openMode('dashboard'),
                          )),
                        ],
                      ),
                    ],
                  )
                : _nav == 1
                    ? const Center(child: Text('终端页（见模式 B 仪表盘内终端）'))
                    : const Center(child: Text('关于：四生云铁助手 v0.1.0')),
          ),
        ],
      );

  Widget _statusCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.monitor, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  const Text('容器状态', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await Bridge.startContainer();
                      await Bridge.startForegroundService();
                      await _refresh();
                    },
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('启动'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(_status, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: AppTheme.textSub)),
            ],
          ),
        ),
      );

  Widget _modeCard({
    required IconData icon,
    required String title,
    required String desc,
    required VoidCallback onTap,
  }) =>
      Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: AppTheme.primary, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textMain)),
                      const SizedBox(height: 4),
                      Text(desc, style: const TextStyle(fontSize: 12, color: AppTheme.textSub)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppTheme.textSub),
              ],
            ),
          ),
        ),
      );
}

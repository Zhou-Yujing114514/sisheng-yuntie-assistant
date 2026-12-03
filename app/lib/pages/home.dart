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
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    // P1-15 修复：提示框推迟到首帧之后，不再依赖 await 的时序巧合
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _firstRunNotices();
    });
  }

  Future<void> _refresh() async {
    // P0-4：下发 status 命令后读真实结果文件（异步，首次可能为空则保留旧值）
    await Bridge.requestStatus();
    await Future<void>.delayed(const Duration(milliseconds: 800));
    final String s = await Bridge.readCommandResult('status');
    if (mounted) {
      setState(() {
        if (s.trim().isNotEmpty) {
          _status = s;
        } else if (_status.isEmpty) {
          _status = '未知';
        }
      });
    }
  }

  Future<void> _firstRunNotices() async {
    // P2-1 修复：用户协议不再写死密码，安全须知也不再出现具体值
    await Notice.showOnce(
      context: context,
      key: 'container_safety',
      title: '容器安全须知',
      message: '容器与 VNC 的访问密码在首次安装时随机生成，可在向导页「VNC 连接信息」中查看。'
          '请勿将本机服务暴露到公网；请勿删除容器内助手所需文件，否则需卸载重装。',
      isMounted: () => mounted,
    );
  }

  Future<void> _startContainer() async {
    setState(() => _starting = true);
    // P0-2 修复：startContainer 现在返回 String（"OK: ..." / "ERR: ..."），不再是 bool
    final String r = await Bridge.startContainer();
    await Bridge.startForegroundService();
    await _refresh();
    if (!mounted) return;
    setState(() => _starting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(r.startsWith('OK') ? '容器启动指令已下发' : r)),
    );
  }

  void _openMode(String mode) {
    Prefs.setMode(mode);
    Navigator.of(context).pushNamed(mode == 'vnc' ? '/vnc' : '/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    // P2-5 修复：同时判宽高，横屏手机（宽 800 高 400）不会被误判成平板
    final Size sz = MediaQuery.of(context).size;
    final bool tablet = sz.width >= 720 && sz.height >= 600;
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
            desc: '用第三方 VNC 客户端连接 1920×1080 横屏容器桌面操作助手（本 App 暂未内嵌画面）',
            onTap: () => _openMode('vnc'),
          ),
          _modeCard(
            icon: Icons.dashboard_customize,
            title: '模式 B · 代理仪表盘',
            desc: '在 App 内用仪表盘发送指令（VNC 画面需在模式 A 查看）',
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
              NavigationRailDestination(icon: Icon(Icons.dashboard), label: Text('仪表盘')),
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
                            desc: '第三方 VNC 客户端连接容器桌面（App 暂未内嵌画面）',
                            onTap: () => _openMode('vnc'),
                          )),
                          Expanded(child: _modeCard(
                            icon: Icons.dashboard_customize,
                            title: '模式 B · 代理仪表盘',
                            desc: 'App 内仪表盘发送指令',
                            onTap: () => _openMode('dashboard'),
                          )),
                        ],
                      ),
                    ],
                  )
                // P2-6 修复：第 2、3 个目的地不再是空文字，改为可跳转的真实内容入口
                : _nav == 1
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const Icon(Icons.dashboard, size: 56, color: AppTheme.primary),
                            const SizedBox(height: 12),
                            const Text('代理仪表盘', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).pushNamed('/dashboard'),
                              icon: const Icon(Icons.arrow_forward),
                              label: const Text('进入仪表盘'),
                            ),
                          ],
                        ),
                      )
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const Icon(Icons.info_outline, size: 56, color: AppTheme.primary),
                            const SizedBox(height: 12),
                            const Text('关于四生云铁助手', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).pushNamed('/about'),
                              icon: const Icon(Icons.arrow_forward),
                              label: const Text('打开关于页'),
                            ),
                          ],
                        ),
                      ),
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
                    onPressed: _starting ? null : _startContainer,
                    icon: _starting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white))
                        : const Icon(Icons.play_arrow, size: 18),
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

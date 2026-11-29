import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/bridge.dart';
import '../widgets/virtual_keyboard.dart';
import '../widgets/notice_dialog.dart';

/// 模式 B：代理仪表盘（需求 4.2）
/// - 主页上部：小型 VNC 实时预览窗，点击进入全屏 VNC
/// - 控制指令按钮：向容器内助手发送操作指令
/// - 终端按钮：SSH 风格终端页
class DashboardPage extends StatefulWidget {
  const DashboardPage({Key? key}) : super(key: key);

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final TextEditingController _terminal = TextEditingController();
  final List<String> _termLog = <String>['四生云铁 · 容器终端', '输入命令并回车执行：'];
  bool _keyboard = false;

  static const List<Map<String, String>> _tasks = <Map<String, String>>[
    <String, String>{'cmd': 'daily', 'label': '每日实训', 'icon': 'checklist'},
    <String, String>{'cmd': 'power', 'label': '清体力', 'icon': 'bolt'},
    <String, String>{'cmd': 'weekly', 'label': '每周任务', 'icon': 'calendar'},
    <String, String>{'cmd': 'currencywars', 'label': '货币战争', 'icon': 'payments'},
  ];

  @override
  void initState() {
    super.initState();
    Notice.showOnce(
      context: context,
      key: 'dashboard_mode',
      title: '代理仪表盘说明',
      message: '此处可像电脑版一样下发任务指令；顶部预览窗点击可进入全屏 VNC。货币战争需 1920×1080 界面。',
    );
  }

  Future<void> _runTask(String cmd) async {
    final bool ok = await Bridge.sendCommand(cmd);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '已下发指令：$cmd' : '指令下发失败，请检查容器状态')),
    );
  }

  Future<void> _runTerminal() async {
    final String cmd = _terminal.text.trim();
    if (cmd.isEmpty) return;
    final String out = await Bridge.exec(cmd);
    setState(() => _termLog.addAll(<String>['\$ $cmd', out.trim().isEmpty ? '(无输出)' : out.trim()]));
    _terminal.clear();
  }

  IconData _iconFor(String name) {
    switch (name) {
      case 'bolt': return Icons.bolt;
      case 'calendar': return Icons.calendar_month;
      case 'payments': return Icons.payments;
      default: return Icons.checklist;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('代理仪表盘'),
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(icon: Icon(Icons.dashboard), text: '控制'),
              Tab(icon: Icon(Icons.terminal), text: '终端'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[_controlTab(), _terminalTab()],
        ),
      ),
    );
  }

  Widget _controlTab() => ListView(
        padding: const EdgeInsets.all(12),
        children: <Widget>[
          // VNC 实时预览窗
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(context).pushNamed('/vnc'),
              child: Container(
                height: 180,
                color: const Color(0xFF0E1626),
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    const Icon(Icons.screen_share, size: 60, color: Colors.white24),
                    Positioned(
                      left: 12, top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        color: Colors.black45,
                        child: const Text('VNC 实时预览 · 点击全屏', style: TextStyle(color: Colors.white70, fontSize: 11)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text('任务指令', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.textMain)),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.2,
            children: _tasks.map((Map<String, String> t) {
              return Padding(
                padding: const EdgeInsets.all(6),
                child: ElevatedButton.icon(
                  onPressed: () => _runTask(t['cmd']!),
                  icon: Icon(_iconFor(t['icon']!)),
                  label: Text(t['label']!),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          VirtualKeyboard(visible: _keyboard, onToggle: () => setState(() => _keyboard = !_keyboard)),
        ],
      );

  Widget _terminalTab() => Column(
        children: <Widget>[
          Expanded(
            child: Container(
              color: const Color(0xFF0E1626),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              child: SingleChildScrollView(
                child: Text(
                  _termLog.join('\n'),
                  style: const TextStyle(color: Color(0xFF8FE3A0), fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _terminal,
                  style: const TextStyle(fontFamily: 'monospace'),
                  decoration: const InputDecoration(
                    hintText: '输入容器命令，如 bash manage.sh status',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onSubmitted: (_) => _runTerminal(),
                ),
              ),
              IconButton(icon: const Icon(Icons.send), color: AppTheme.primary, onPressed: _runTerminal),
            ],
          ),
        ],
      );
}

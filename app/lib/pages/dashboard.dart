import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/bridge.dart';
import '../widgets/virtual_keyboard.dart';
import '../widgets/notice_dialog.dart';

/// 模式 B：代理仪表盘（需求 4.2）
/// - 控制指令按钮：向容器内助手发送操作指令
/// - 终端按钮：SSH 风格终端页
/// 审计修复：P0-2 sendCommand 返回 String；P1-15 提示框时机；P2-2 日志上限；
///          P2-10 VNC 预览文案改为不夸大；P1-6 危险命令 UI 二次确认。
class DashboardPage extends StatefulWidget {
  const DashboardPage({Key? key}) : super(key: key);

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final TextEditingController _terminal = TextEditingController();
  final List<String> _termLog = <String>['四生云铁 · 容器终端', '输入命令并回车执行：'];
  bool _keyboard = false;
  static const int _maxLogLines = 500; // P2-2：终端日志上限，防止无限增长

  static const List<Map<String, String>> _tasks = <Map<String, String>>[
    <String, String>{'cmd': 'daily', 'label': '每日实训', 'icon': 'checklist'},
    <String, String>{'cmd': 'power', 'label': '清体力', 'icon': 'bolt'},
    <String, String>{'cmd': 'weekly', 'label': '每周任务', 'icon': 'calendar'},
    <String, String>{'cmd': 'currencywars', 'label': '货币战争', 'icon': 'payments'},
  ];

  // P1-6：UI 侧危险命令二次确认（原生层也会拦截最危险的）
  static final RegExp _dangerous = RegExp(
    r'(rm\s+-rf|mkfs|dd\s+if=|:\(\)\{|>\s*/dev/)',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    // P1-15 修复：推迟到首帧之后
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Notice.showOnce(
        context: context,
        key: 'dashboard_mode',
        title: '代理仪表盘说明',
        message: '此处可下发任务指令；VNC 实时画面请到模式 A 查看。货币战争需 1920×1080 界面。',
        isMounted: () => mounted,
      );
    });
  }

  Future<void> _runTask(String cmd) async {
    // P0-2 修复：sendCommand 现在返回 String
    final String r = await Bridge.sendCommand(cmd);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(r.startsWith('OK') ? '已下发指令：$cmd' : r)),
    );
  }

  Future<void> _runTerminal() async {
    final String cmd = _terminal.text.trim();
    if (cmd.isEmpty) return;
    // P1-6：危险命令二次确认
    if (_dangerous.hasMatch(cmd)) {
      final bool confirm = await showDialog<bool>(
            context: context,
            builder: (BuildContext ctx) => AlertDialog(
              title: const Text('危险命令确认'),
              content: Text('你即将执行：\n$cmd\n\n这可能损坏系统，确认继续？'),
              actions: <Widget>[
                TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
                TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('仍要执行')),
              ],
            ),
          ) ??
          false;
      if (!confirm) return;
    }
    // P0-4：下发命令后读真实结果文件（异步，短暂等待）
    final String dispatched = await Bridge.exec(cmd);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final String out = await Bridge.readCommandResult('cmd');
    if (!mounted) return;
    setState(() {
      _termLog.addAll(<String>[
        '\$ $cmd',
        out.trim().isEmpty ? dispatched : out.trim(),
      ]);
      // P2-2：超过上限就裁掉最早的
      if (_termLog.length > _maxLogLines) {
        _termLog.removeRange(0, _termLog.length - _maxLogLines);
      }
    });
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
          // P2-10：不再宣称「VNC 实时预览」——实际只是占位图标，明确告知去模式 A
          Card(
            child: InkWell(
              onTap: () => Navigator.of(context).pushNamed('/vnc'),
              child: Container(
                height: 140,
                color: const Color(0xFF0E1626),
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    const Icon(Icons.desktop_windows, size: 56, color: Colors.white24),
                    Positioned(
                      left: 12, top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        color: Colors.black45,
                        child: const Text('VNC 画面尚未内置 · 点此查看说明', style: TextStyle(color: Colors.white70, fontSize: 11)),
                      ),
                    ),
                    const Positioned(
                      bottom: 12,
                      child: Text('请用第三方 VNC 客户端连接 127.0.0.1:5901 查看画面',
                          style: TextStyle(color: Colors.white54, fontSize: 11)),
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
                    hintText: '高级功能：输入容器命令，危险命令需二次确认',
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

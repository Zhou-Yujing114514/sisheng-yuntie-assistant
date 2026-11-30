import 'dart:async';

import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/prefs.dart';
import '../services/bridge.dart';
import '../services/logger.dart';
import '../widgets/notice_dialog.dart';

/// 6 步初始化向导，对应需求文档第二节。
class WizardPage extends StatefulWidget {
  const WizardPage({Key? key}) : super(key: key);

  @override
  State<WizardPage> createState() => _WizardPageState();
}

class _WizardPageState extends State<WizardPage> {
  final PageController _page = PageController();
  int _step = 0;
  String _distro = 'debian';
  bool _installing = false;
  String _log = '';
  Timer? _logTimer;
  final ScrollController _logScroll = ScrollController();

  static const List<String> _titles = <String>[
    '安装 Linux 容器',
    '部署三月七助手',
    '安装桌面与 VNC',
    '扫码初始化',
    '清理冗余',
    '权限申请',
  ];

  void _next() {
    if (_step < 5) {
      _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.ease);
    } else {
      _finish();
    }
  }

  void _prev() {
    if (_step > 0) {
      _page.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.ease);
    }
  }

  Future<void> _finish() async {
    await Prefs.setDistro(_distro);
    await Prefs.setInitialized(true);
    if (!mounted) return;
    await Navigator.of(context).pushReplacementNamed('/home');
  }

  /// 一键安装：调用原生侧执行 container/install.sh。
  /// 需求⑥：下发后启动轮询，实时滚动显示 Termux 安装日志的进度与 Error。
  Future<void> _runInstall() async {
    setState(() {
      _installing = true;
      _log = '安装指令已下发，正在读取进度 ...\n';
    });
    await LogService.write('install', '下发安装指令: bash install.sh (distro=$_distro)');
    final String out = await Bridge.exec('bash install.sh');
    await LogService.write('install', '安装指令返回:\n$out');

    // 每 1.5 秒拉取一次日志尾部，自动滚到底部（实时滚动代码操作区）
    _logTimer?.cancel();
    _logTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) async {
      final String tail = await Bridge.readInstallLog(lines: 120);
      if (!mounted) return;
      setState(() => _log = tail.isEmpty ? '等待 Termux 写入日志 ...' : tail);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_logScroll.hasClients) {
          _logScroll.animateTo(
            _logScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    });

    setState(() {
      _installing = false;
      if (out.isNotEmpty) _log = out;
    });
  }

  @override
  void dispose() {
    _logTimer?.cancel();
    _logScroll.dispose();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('初始化向导'),
        leading: _step > 0
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _prev)
            : null,
      ),
      body: Column(
        children: <Widget>[
          LinearProgressIndicator(value: (_step + 1) / 6, color: AppTheme.primary),
          Expanded(
            child: PageView(
              controller: _page,
              onPageChanged: (int i) => setState(() => _step = i),
              physics: const NeverScrollableScrollPhysics(),
              children: <Widget>[
                _stepInstallDistro(),
                _stepAssistant(),
                _stepDesktop(),
                _stepLogin(),
                _stepCleanup(),
                _stepPermissions(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _step == 1
          ? FloatingActionButton.extended(
              onPressed: _installing ? null : _runInstall,
              icon: _installing
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white))
                  : const Icon(Icons.download),
              label: Text(_installing ? '安装中...' : '一键安装'),
            )
          : null,
    );
  }

  /// 卡片内容可滚动：矮屏/横屏下内容超出时不会把「下一步」按钮挤出屏幕。
  Widget _card({required Widget child}) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(child: Padding(padding: const EdgeInsets.all(20), child: child)),
      );

  Widget _stepInstallDistro() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('① ${_titles[0]}', style: AppTheme.title),
            const SizedBox(height: 12),
            const Text('选择要安装的 Linux 发行版（Arm64），镜像从清华源/阿里源加速拉取。只使用 root 单账号。'),
            const SizedBox(height: 16),
            for (final String d in <String>['debian', 'ubuntu', 'alpine'])
              RadioListTile<String>(
                title: Text(d[0].toUpperCase() + d.substring(1)),
                subtitle: Text(d == 'debian' ? '推荐：最稳定' : d == 'ubuntu' ? '生态全' : '轻量但兼容性略差'),
                value: d,
                groupValue: _distro,
                onChanged: (String? v) => setState(() => _distro = v ?? 'debian'),
              ),
            const SizedBox(height: 16),
            _nextButton(),
          ],
        ),
      );

  Widget _stepAssistant() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('② ${_titles[1]}', style: AppTheme.title),
            const SizedBox(height: 12),
            const Text('从源码部署三月七助手（跟随官方更新），内置 arm64 浏览器与 OCR 模型。点击下方按钮下发安装指令。'),
            const SizedBox(height: 12),
            if (_log.isNotEmpty)
              Container(
                height: 200,
                padding: const EdgeInsets.all(10),
                color: const Color(0xFF0E1626),
                child: SingleChildScrollView(
                  controller: _logScroll,
                  child: Text(_log, style: const TextStyle(color: Color(0xFF8FE3A0), fontSize: 11, fontFamily: 'monospace')),
                ),
              ),
            const SizedBox(height: 16),
            _nextButton(),
          ],
        ),
      );

  Widget _stepDesktop() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('③ ${_titles[2]}', style: AppTheme.title),
            const SizedBox(height: 12),
            const Text('安装 XFCE 桌面 + TigerVNC，固定分辨率 1920×1080 强制横屏。VNC 客户端已内置，无需额外下载。'),
            const SizedBox(height: 16),
            const ListTile(
              leading: Icon(Icons.aspect_ratio, color: AppTheme.primary),
              title: Text('1920×1080 强制横屏'),
              subtitle: Text('请勿自动适应——工具按固定分辨率读取屏幕'),
            ),
            const ListTile(
              leading: Icon(Icons.password, color: AppTheme.primary),
              title: Text('VNC 密码：sswwgzs123'),
              subtitle: Text('请勿暴露到公网'),
            ),
            const SizedBox(height: 16),
            _nextButton(),
          ],
        ),
      );

  Widget _stepLogin() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('④ ${_titles[3]}', style: AppTheme.title),
            const SizedBox(height: 12),
            const Text('进入 VNC 画面，启动助手图形界面，出现二维码后用手机米游社 APP 扫码登录。App 不收集任何账号密码。'),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => Notice.showOnce(
                context: context,
                key: 'qr_login',
                title: '扫码登录说明',
                message: '请在 VNC 画面内找到助手显示的二维码，用米游社 APP 扫码。本 App 不会接触你的账号和密码。',
              ),
              icon: const Icon(Icons.qr_code),
              label: const Text('查看扫码说明'),
            ),
            const SizedBox(height: 16),
            _nextButton(),
          ],
        ),
      );

  Widget _stepCleanup() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('⑤ ${_titles[4]}', style: AppTheme.title),
            const SizedBox(height: 12),
            const Text('初始化完成后清理安装缓存与临时镜像包。XFCE 与 TigerVNC 会保留，确保 VNC 模式可用。'),
            const SizedBox(height: 16),
            _nextButton(),
          ],
        ),
      );

  Widget _stepPermissions() => _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('⑥ ${_titles[5]}', style: AppTheme.title),
            const SizedBox(height: 12),
            const Text('为保证容器常驻，需要授权：通知权限、保持后台运行、文件存储权限。'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => Bridge.requestPermissions(),
              icon: const Icon(Icons.lock_open),
              label: const Text('申请权限'),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.check),
              label: const Text('完成初始化'),
            ),
          ],
        ),
      );

  Widget _nextButton() => Align(
        alignment: Alignment.centerRight,
        child: ElevatedButton.icon(
          onPressed: _next,
          icon: const Icon(Icons.arrow_forward),
          label: const Text('下一步'),
        ),
      );
}

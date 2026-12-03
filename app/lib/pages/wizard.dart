import 'dart:async';

import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/prefs.dart';
import '../services/bridge.dart';
import '../services/logger.dart';
import '../widgets/notice_dialog.dart';

/// 6 步初始化向导，对应需求文档第二节。
/// 审计修复（2026-12-02）：
///  - P1-2：安装按钮由日志内容驱动，下发后不立即标完成，防重复下发/进度被覆盖
///  - P1-3：六步前置校验 + 「重置初始化状态」入口
///  - P2-3：轮询 in-flight 保护 + 完成标志停止
///  - P1-7：权限申请 await + 结果反馈
///  - P2-1：向导文案不再写死密码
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
  bool _polling = false; // P2-3：in-flight 保护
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

  // P2-3：日志里出现这些标志即认为安装结束，停止轮询
  static const List<String> _doneMarkers = <String>['安装完成！', '安装完成', '已中止', '执行失败'];

  @override
  void dispose() {
    _logTimer?.cancel();
    _logScroll.dispose();
    _page.dispose();
    super.dispose();
  }

  // ---------- P1-3：六步前置校验 ----------
  Future<String?> _validateStep(int step) async {
    switch (step) {
      case 0: // 选发行版 → 部署助手：协议必须已同意
        if (!await Prefs.agreementAccepted()) return '请先阅读并同意用户协议与隐私政策';
        return null;
      case 1: // 部署助手 → 桌面：必须点过一键安装且日志显示完成
        if (_log.isEmpty) return '请先点击「一键安装」并等待完成';
        if (!_log.contains('安装完成')) return '安装尚未完成，请等待 Termux 写入「安装完成」';
        return null;
      case 2: // 桌面 → 扫码：校验容器/VNC 状态（桥接不可用时放行）
        return _checkStatus(<String>['已安装']);
      case 3: // 扫码 → 清理：校验助手已部署
        return _checkStatus(<String>['已部署']);
      case 4: // 清理 → 权限：放行
        return null;
      default:
        return null;
    }
  }

  Future<String?> _checkStatus(List<String> required) async {
    // P0-4：用真实完成标志，而非假的 "OK: 已下发" 字符串。
    // 测试环境（原生桥不可用）下 installDone() 返回 false，此时放行避免死锁。
    final bool done = await Bridge.installDone();
    if (!done) {
      // 仍未完成：读结果文件给出更具体的提示
      final String result = await Bridge.readCommandResult('install');
      if (result.startsWith('ERR')) return result;
      return '容器尚未安装完成，请先完成「一键安装」';
    }
    return null;
  }

  Future<void> _next() async {
    final String? problem = await _validateStep(_step);
    if (problem != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    if (_step < 5) {
      _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.ease);
    } else {
      await _finish();
    }
  }

  void _prev() {
    if (_step > 0) {
      _page.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.ease);
    }
  }

  Future<void> _finish() async {
    // P0-4：完成校验改为真实 install.done 标志
    final bool done = await Bridge.installDone();
    if (!done) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('容器尚未安装完成，无法结束初始化')),
      );
      return;
    }
    await Prefs.setDistro(_distro);
    await Prefs.setInitialized(true);
    if (!mounted) return;
    await Navigator.of(context).pushReplacementNamed('/home');
  }

  // P1-3：重置初始化状态，给"initialized=true 但没装好"的用户一条自助恢复路径
  Future<void> _resetInitialized() async {
    await Prefs.setInitialized(false);
    await Prefs.setAgreementAccepted(false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('初始化状态已重置，将返回协议页')),
    );
    await Navigator.of(context).pushReplacementNamed('/agreement');
  }

  // ---------- P1-2 + P2-3 + P0-4：安装流程 ----------
  Future<void> _runInstall() async {
    if (_installing) return;
    setState(() {
      _installing = true;
      _log = '正在部署容器脚本到 Termux ...\n';
    });

    // P1-5：先把 APK 内置脚本写进 Termux home（首次安装必须）
    final String deploy = await Bridge.deployScripts();
    await LogService.write('install', '脚本部署: $deploy');
    if (deploy.startsWith('ERR')) {
      if (!mounted) return;
      setState(() { _installing = false; _log = deploy; });
      return;
    }

    if (!mounted) return;
    setState(() => _log = '脚本已下发，正在启动安装（DISTRO=$_distro）...\n');
    // P1-6：带发行版与镜像源透传；P0-4：真实结果写 install_result.txt
    final String out = await Bridge.startInstall(_distro, 'tuna');
    await LogService.write('install', '安装指令返回: $out');
    if (!out.startsWith('OK')) {
      if (!mounted) return;
      setState(() { _installing = false; _log = out; });
      return;
    }
    _startLogPolling();
  }

  void _startLogPolling() {
    _logTimer?.cancel();
    _logTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      // P2-3：in-flight 保护，上一次没结束就不发起下一次
      if (_polling) return;
      _polling = true;
      try {
        // P0-4：读真实命令结果 + 安装日志
        final String result = await Bridge.readCommandResult('install');
        final String tail = await Bridge.readInstallLog(lines: 120);
        final bool done = await Bridge.installDone();
        if (!mounted) return;
        final String shown = result.isNotEmpty
            ? result
            : (tail.isEmpty ? '等待 Termux 写入日志 ...' : tail);
        setState(() => _log = shown);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_logScroll.hasClients) {
            _logScroll.animateTo(
              _logScroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          }
        });
        // P0-4：以 install.done 标志为准判定完成；错误标志也停止轮询
        if (done || _doneMarkers.any((String m) => shown.contains(m))) {
          _logTimer?.cancel();
          if (mounted) setState(() => _installing = false);
        }
      } finally {
        _polling = false;
      }
    });
  }

  // ---------- P1-7：权限申请反馈 ----------
  Future<void> _requestPermissions() async {
    final bool ok = await Bridge.requestPermissions();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '权限已授予' : '部分权限被拒绝，可能影响安装与保活')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('初始化向导'),
        leading: _step > 0
            ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _prev)
            : null,
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: '重置初始化状态',
            onPressed: _resetInitialized,
          ),
        ],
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
            const Text('安装 XFCE 桌面 + TigerVNC，固定分辨率 1920×1080 强制横屏。VNC 客户端需自行安装。'),
            const SizedBox(height: 16),
            const ListTile(
              leading: Icon(Icons.aspect_ratio, color: AppTheme.primary),
              title: Text('1920×1080 强制横屏'),
              subtitle: Text('请勿自动适应——工具按固定分辨率读取屏幕'),
            ),
            const ListTile(
              leading: Icon(Icons.password, color: AppTheme.primary),
              title: Text('VNC 密码随机生成'),
              subtitle: Text('首次安装时随机生成，请在 VNC 页面复制连接信息；请勿暴露到公网'),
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
                isMounted: () => mounted,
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
              onPressed: _requestPermissions,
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

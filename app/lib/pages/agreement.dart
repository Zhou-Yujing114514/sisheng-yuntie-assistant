import 'package:flutter/material.dart';
import '../constants.dart';
import '../theme.dart';
import '../services/prefs.dart';

/// 需求③：用户协议与隐私政策进软件，首次启动必须勾选同意后才能使用。
class AgreementPage extends StatefulWidget {
  const AgreementPage({Key? key}) : super(key: key);

  @override
  State<AgreementPage> createState() => _AgreementPageState();
}

class _AgreementPageState extends State<AgreementPage> {
  bool _agreed = false;

  Future<void> _continue() async {
    if (!_agreed) return;
    await Prefs.setAgreementAccepted(true);
    if (!mounted) return;
    // 同意后按初始化状态分流：未初始化进向导，已初始化进主页
    final bool done = await Prefs.isInitialized();
    if (!mounted) return;
    await Navigator.of(context).pushReplacementNamed(done ? '/home' : '/wizard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('用户协议与隐私政策')),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('欢迎使用四生云铁助手', style: AppTheme.title),
                    const SizedBox(height: 8),
                    const Text('使用前请阅读并同意以下协议与政策。', style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 16),
                    _section('用户协议（摘要）', kTerms),
                    const SizedBox(height: 12),
                    _section('隐私政策（摘要）', kPrivacy),
                    const SizedBox(height: 12),
                    const Text(
                      '完整版本见仓库 TERMS.md / PRIVACY.md。',
                      style: TextStyle(fontSize: 12, color: Colors.black45),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                children: <Widget>[
                  CheckboxListTile(
                    value: _agreed,
                    onChanged: (bool? v) => setState(() => _agreed = v ?? false),
                    title: const Text('我已阅读并同意用户协议与隐私政策'),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      key: const Key('agree_continue'),
                      onPressed: _agreed ? _continue : null,
                      icon: const Icon(Icons.check),
                      label: const Text('同意并继续'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, String body) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 8),
              Text(body, style: const TextStyle(fontSize: 13, height: 1.5)),
            ],
          ),
        ),
      );
}

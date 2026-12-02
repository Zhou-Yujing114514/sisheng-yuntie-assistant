import 'package:flutter/material.dart';
import '../theme.dart';
import '../constants.dart';

/// 关于页：版本信息 + 用户协议/隐私政策入口 + 安全须知。
class AboutPage extends StatelessWidget {
  const AboutPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: AppTheme.primaryLight, borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.rocket_launch, size: 48, color: AppTheme.primary),
                  ),
                  const SizedBox(height: 12),
                  const Text('四生云铁助手', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textMain)),
                  const Text('Android 版 v$kAppVersion', style: TextStyle(color: AppTheme.textSub)),
                ],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.description, color: AppTheme.primary),
            title: const Text('用户协议'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed('/terms'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip, color: AppTheme.primary),
            title: const Text('隐私政策'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).pushNamed('/privacy'),
          ),
          const SizedBox(height: 12),
          const Card(
            color: Color(0xFFFFF4E5),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '安全须知：容器与 VNC 访问密码在首次安装时随机生成，可在向导页「VNC 连接信息」'
                '中查看，请勿暴露到公网；请勿删除容器内助手所需文件，否则需卸载重装。'
                '本 App 不收集账号密码。',
                style: TextStyle(fontSize: 13, color: Color(0xFF8A5A00)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 通用文本页，用于展示用户协议 / 隐私政策正文。
class DocPage extends StatelessWidget {
  final String title;
  final String assetOrText;
  const DocPage({Key? key, required this.title, required this.assetOrText}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          assetOrText,
          style: const TextStyle(fontSize: 14, height: 1.6, color: AppTheme.textMain),
        ),
      ),
    );
  }
}

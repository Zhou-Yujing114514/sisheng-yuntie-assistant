import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/prefs.dart';

/// 启动页：判断初始化状态，决定进入向导还是主页。
class SplashPage extends StatefulWidget {
  const SplashPage({Key? key}) : super(key: key);

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    // 需求③：先看协议是否已同意，未同意先进同意页
    final bool agreed = await Prefs.agreementAccepted();
    if (!mounted) return;
    if (!agreed) {
      await Navigator.of(context).pushReplacementNamed('/agreement');
      return;
    }
    final bool done = await Prefs.isInitialized();
    if (!mounted) return;
    await Navigator.of(context).pushReplacementNamed(done ? '/home' : '/wizard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.rocket_launch, size: 56, color: AppTheme.primary),
            ),
            const SizedBox(height: 24),
            const Text(
              '四生云铁助手',
              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              '让旧设备也能畅玩星穹铁道',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 40),
            const CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}
